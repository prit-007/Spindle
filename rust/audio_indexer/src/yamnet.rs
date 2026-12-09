//! Industry-standard YAMNet ONNX runtime (`tract-onnx`) + AudioSet log-mel
//! spectrogram frontend with graceful 16D DSP fallback when no `.onnx` file is
//! installed on disk.

use std::f32::consts::PI;
use std::path::Path;
use std::sync::Arc;

use tract_onnx::prelude::*;

use crate::features::extract_acoustic_features;

/// Target sample rate expected by YAMNet.
pub const YAMNET_SAMPLE_RATE: u32 = 16_000;

/// Number of frames per YAMNet log-mel patch (0.96s at 10ms hop).
pub const YAMNET_PATCH_FRAMES: usize = 96;

/// Number of mel bands per frame.
pub const YAMNET_MEL_BINS: usize = 64;

/// Output of hybrid neural + DSP audio analysis.
#[derive(Debug, Clone, PartialEq)]
pub struct HybridAudioAnalysis {
    pub embedding_16d: [f32; 16],
    pub tags: Vec<String>,
    pub used_yamnet: bool,
}

type RunnableOnnx = Arc<TypedRunnableModel>;

/// Loaded, optimized YAMNet ONNX model runnable on CPU via pure-Rust `tract-onnx`.
pub struct YamnetModel {
    runnable: RunnableOnnx,
}

impl YamnetModel {
    /// Loads and optimizes a `yamnet.onnx` model from [path].
    ///
    /// Returns an error if the file does not exist or cannot be parsed as ONNX.
    pub fn from_onnx_path(path: &Path) -> TractResult<Self> {
        let model = tract_onnx::onnx()
            .model_for_path(path)?
            .with_input_fact(
                0,
                InferenceFact::dt_shape(
                    f32::datum_type(),
                    tvec!(1, 1, YAMNET_PATCH_FRAMES, YAMNET_MEL_BINS),
                ),
            )?
            .into_optimized()?
            .into_runnable()?;
        Ok(Self { runnable: model })
    }

    /// Runs inference on a single `[96, 64]` log-mel patch and returns raw class
    /// probabilities/logits from the first output tensor.
    pub fn infer_patch(&self, patch: &[f32]) -> TractResult<Vec<f32>> {
        if patch.len() != YAMNET_PATCH_FRAMES * YAMNET_MEL_BINS {
            return Err(TractError::msg(format!(
                "Expected {} log-mel elements, got {}",
                YAMNET_PATCH_FRAMES * YAMNET_MEL_BINS,
                patch.len()
            )));
        }
        let tensor = tract_ndarray::Array4::from_shape_vec(
            (1, 1, YAMNET_PATCH_FRAMES, YAMNET_MEL_BINS),
            patch.to_vec(),
        )?
        .into_tensor();
        let outputs = self.runnable.run(tvec!(tensor.into()))?;
        let first = outputs
            .first()
            .ok_or_else(|| TractError::msg("YAMNet ONNX produced no output"))?;
        let view = first.to_plain_array_view::<f32>()?;
        Ok(view.iter().copied().collect())
    }
}

/// Resamples mono PCM samples from [src_rate] Hz to 16,000 Hz using linear
/// interpolation.
pub fn resample_to_16khz(samples: &[f32], src_rate: u32) -> Vec<f32> {
    if samples.is_empty() || src_rate == 0 {
        return Vec::new();
    }
    if src_rate == YAMNET_SAMPLE_RATE {
        return samples.to_vec();
    }
    let ratio = YAMNET_SAMPLE_RATE as f64 / src_rate as f64;
    let out_len = ((samples.len() as f64) * ratio).round().max(1.0) as usize;
    let mut out = Vec::with_capacity(out_len);
    for i in 0..out_len {
        let src_pos = (i as f64) / ratio;
        let idx = (src_pos.floor() as usize).min(samples.len() - 1);
        let next = (idx + 1).min(samples.len() - 1);
        let frac = (src_pos - idx as f64) as f32;
        out.push(samples[idx] * (1.0 - frac) + samples[next] * frac);
    }
    out
}

fn hz_to_mel(hz: f32) -> f32 {
    2595.0 * (1.0 + hz / 700.0).log10()
}

fn mel_to_hz(mel: f32) -> f32 {
    700.0 * (10.0_f32.powf(mel / 2595.0) - 1.0)
}

/// Computes `[96, 64]` AudioSet log-mel spectrogram patches from 16 kHz mono PCM.
///
/// Uses a 400-sample (25 ms) Hann window, 160-sample (10 ms) hop, 512-point DFT
/// magnitude spectrum, and 64 mel triangular filters spanning 125–7500 Hz.
pub fn compute_log_mel_patches(samples_16khz: &[f32], max_patches: usize) -> Vec<Vec<f32>> {
    const WIN_LEN: usize = 400;
    const HOP_LEN: usize = 160;
    const FFT_SIZE: usize = 512;
    const NUM_BINS: usize = FFT_SIZE / 2 + 1;

    if samples_16khz.len() < WIN_LEN || max_patches == 0 {
        return Vec::new();
    }

    let hann: Vec<f32> = (0..WIN_LEN)
        .map(|n| 0.5 - 0.5 * ((2.0 * PI * n as f32) / (WIN_LEN - 1) as f32).cos())
        .collect();

    // Build 64 triangular mel filterbank weights over [125 Hz, 7500 Hz].
    let mel_low = hz_to_mel(125.0);
    let mel_high = hz_to_mel(7500.0);
    let mel_points: Vec<f32> = (0..=(YAMNET_MEL_BINS + 1))
        .map(|i| {
            let m = mel_low + (mel_high - mel_low) * (i as f32 / (YAMNET_MEL_BINS + 1) as f32);
            mel_to_hz(m)
        })
        .collect();
    let bin_freqs: Vec<f32> = (0..NUM_BINS)
        .map(|k| k as f32 * (YAMNET_SAMPLE_RATE as f32 / FFT_SIZE as f32))
        .collect();

    let mut mel_filters = vec![vec![0.0_f32; NUM_BINS]; YAMNET_MEL_BINS];
    for m in 0..YAMNET_MEL_BINS {
        let f_left = mel_points[m];
        let f_center = mel_points[m + 1];
        let f_right = mel_points[m + 2];
        for (k, &freq) in bin_freqs.iter().enumerate() {
            if freq >= f_left && freq <= f_center && f_center > f_left {
                mel_filters[m][k] = (freq - f_left) / (f_center - f_left);
            } else if freq > f_center && freq <= f_right && f_right > f_center {
                mel_filters[m][k] = (f_right - freq) / (f_right - f_center);
            }
        }
    }

    let total_frames = (samples_16khz.len() - WIN_LEN) / HOP_LEN + 1;
    let mut all_frames = Vec::with_capacity(total_frames);
    let mut mag = vec![0.0_f32; NUM_BINS];

    for frame_idx in 0..total_frames {
        let start = frame_idx * HOP_LEN;
        let window = &samples_16khz[start..start + WIN_LEN];
        for (k, mag_out) in mag.iter_mut().enumerate() {
            let mut re = 0.0_f32;
            let mut im = 0.0_f32;
            let step = (2.0 * PI * k as f32) / FFT_SIZE as f32;
            for (n, (&s, &w)) in window.iter().zip(hann.iter()).enumerate() {
                let x = s * w;
                let angle = step * n as f32;
                re += x * angle.cos();
                im -= x * angle.sin();
            }
            *mag_out = (re * re + im * im).sqrt();
        }

        let mut mel_frame = Vec::with_capacity(YAMNET_MEL_BINS);
        for filter in &mel_filters {
            let energy: f32 = filter.iter().zip(mag.iter()).map(|(&w, &m)| w * m).sum();
            mel_frame.push((energy + 0.001).ln());
        }
        all_frames.push(mel_frame);
    }

    let mut patches = Vec::new();
    let patch_hop = YAMNET_PATCH_FRAMES / 2;
    if all_frames.len() < YAMNET_PATCH_FRAMES {
        // Zero/edge-pad short clips into 1 patch so short previews still classify.
        let mut flat = Vec::with_capacity(YAMNET_PATCH_FRAMES * YAMNET_MEL_BINS);
        for f in 0..YAMNET_PATCH_FRAMES {
            let src = &all_frames[f.min(all_frames.len() - 1)];
            flat.extend_from_slice(src);
        }
        patches.push(flat);
        return patches;
    }

    let mut start = 0;
    while start + YAMNET_PATCH_FRAMES <= all_frames.len() && patches.len() < max_patches {
        let mut flat = Vec::with_capacity(YAMNET_PATCH_FRAMES * YAMNET_MEL_BINS);
        for frame in all_frames.iter().skip(start).take(YAMNET_PATCH_FRAMES) {
            flat.extend_from_slice(frame);
        }
        patches.push(flat);
        start += patch_hop;
    }
    patches
}

/// Curated subset of AudioSet music class indices -> user-facing semantic tags.
fn map_audioset_music_tags(scores: &[f32]) -> Vec<String> {
    const MUSIC_CLASSES: &[(usize, &str)] = &[
        (137, "Music"),
        (138, "Musical Instrument"),
        (139, "Plucked String"),
        (140, "Guitar"),
        (141, "Electric Guitar"),
        (145, "Bass Guitar"),
        (146, "Acoustic Guitar"),
        (153, "Piano"),
        (157, "Synthesizer"),
        (162, "Percussion"),
        (163, "Drum Kit"),
        (216, "Pop"),
        (217, "Hip Hop"),
        (219, "Rock"),
        (225, "Jazz"),
        (226, "Classical"),
        (227, "Electronic"),
        (237, "Ambient"),
        (261, "Vocal"),
    ];

    let mut ranked: Vec<(&str, f32)> = MUSIC_CLASSES
        .iter()
        .filter_map(|&(idx, name)| scores.get(idx).map(|&s| (name, s)))
        .filter(|&(_, s)| s > 0.15)
        .collect();
    ranked.sort_by(|a, b| b.1.total_cmp(&a.1));
    ranked.into_iter().take(4).map(|(n, _)| n.to_string()).collect()
}

/// Fuses 16D DSP acoustic features with optional YAMNet ONNX inference.
///
/// When [yamnet] is `None` (no `.onnx` file installed), returns the 16D DSP
/// embedding directly with `used_yamnet = false`.
pub fn extract_hybrid_analysis(
    samples: &[f32],
    sample_rate: u32,
    yamnet: Option<&YamnetModel>,
) -> HybridAudioAnalysis {
    let mut dsp = extract_acoustic_features(samples, sample_rate);
    let normalize = |vec: &mut [f32; 16]| {
        let norm = vec.iter().map(|v| v * v).sum::<f32>().sqrt();
        if norm > 1e-6 {
            for v in vec.iter_mut() {
                *v /= norm;
            }
        }
    };
    let Some(model) = yamnet else {
        normalize(&mut dsp);
        return HybridAudioAnalysis {
            embedding_16d: dsp,
            tags: Vec::new(),
            used_yamnet: false,
        };
    };

    let resampled = resample_to_16khz(samples, sample_rate);
    let patches = compute_log_mel_patches(&resampled, 6);
    if patches.is_empty() {
        normalize(&mut dsp);
        return HybridAudioAnalysis {
            embedding_16d: dsp,
            tags: Vec::new(),
            used_yamnet: false,
        };
    }

    let mut avg_scores: Vec<f32> = Vec::new();
    let mut ran_patches = 0usize;
    for patch in &patches {
        if let Ok(out) = model.infer_patch(patch) {
            if avg_scores.is_empty() {
                avg_scores = vec![0.0; out.len()];
            }
            if avg_scores.len() == out.len() {
                for (acc, &v) in avg_scores.iter_mut().zip(out.iter()) {
                    *acc += v;
                }
                ran_patches += 1;
            }
        }
    }

    if ran_patches == 0 || avg_scores.is_empty() {
        return HybridAudioAnalysis {
            embedding_16d: dsp,
            tags: Vec::new(),
            used_yamnet: false,
        };
    }
    for v in &mut avg_scores {
        *v /= ran_patches as f32;
    }

    // Fold neural logits into 4 compact semantic dimensions blended into dims 12..16
    // while preserving the core 0..12 physical DSP dimensions.
    for slot in 0..4 {
        let mut sum = 0.0_f32;
        let mut count = 0usize;
        for (i, &val) in avg_scores.iter().enumerate() {
            if i % 4 == slot {
                sum += val;
                count += 1;
            }
        }
        if count > 0 {
            let neural = (sum / count as f32).clamp(-1.0, 1.0);
            dsp[12 + slot] = (0.5 * dsp[12 + slot] + 0.5 * neural).clamp(0.0, 1.0);
        }
    }

    let norm = dsp.iter().map(|v| v * v).sum::<f32>().sqrt();
    if norm > 1e-6 {
        for v in &mut dsp {
            *v /= norm;
        }
    }

    HybridAudioAnalysis {
        embedding_16d: dsp,
        tags: map_audioset_music_tags(&avg_scores),
        used_yamnet: true,
    }
}
