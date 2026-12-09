use std::f32::consts::PI;

/// 16-float acoustic embedding extracted from mono PCM samples:
/// - `[0]`: `tempo_bpm_norm` (`[60..180 BPM] -> [0..1]`)
/// - `[1]`: `rms_energy`
/// - `[2]`: `dynamic_crest` (normalized peak-to-RMS)
/// - `[3]`: `spectral_centroid` (normalized `0..1`)
/// - `[4]`: `spectral_rolloff` (85% energy frequency, normalized)
/// - `[5]`: `spectral_flux` (frame-to-frame spectral change)
/// - `[6]`: `zero_crossing_rate`
/// - `[7..10]`: sub-bass (`20-150Hz`), mid (`150Hz-2.5kHz`), air (`2.5-16kHz`) ratios
/// - `[10]`: `onset_density` (transients/sec, normalized)
/// - `[11]`: `vocal_prominence` (`300Hz-3kHz` ratio)
/// - `[12..16]`: reserved metadata priors (set to `0.0` by pure-PCM pass)
pub fn extract_acoustic_features(samples: &[f32], sample_rate: u32) -> [f32; 16] {
    let mut out = [0.0_f32; 16];
    if samples.is_empty() || sample_rate == 0 {
        return out;
    }

    let sr = sample_rate as f32;
    let mut sum_sq = 0.0_f32;
    let mut peak = 0.0_f32;
    let mut zcr_count = 0usize;

    for (i, &s) in samples.iter().enumerate() {
        let abs_s = s.abs();
        sum_sq += s * s;
        if abs_s > peak {
            peak = abs_s;
        }
        if i > 0 && (samples[i - 1] >= 0.0) != (s >= 0.0) {
            zcr_count += 1;
        }
    }

    let n = samples.len() as f32;
    let rms = (sum_sq / n).sqrt().clamp(0.0, 1.0);
    let crest = if rms > 1e-5 {
        ((peak / rms) / 12.0).clamp(0.0, 1.0)
    } else {
        0.0
    };
    let zcr = if samples.len() > 1 {
        (zcr_count as f32 / (samples.len() - 1) as f32).clamp(0.0, 1.0)
    } else {
        0.0
    };

    out[1] = rms;
    out[2] = crest;
    out[6] = zcr;

    // Frame-level spectral & onset analysis (1024-sample frames, 32 bins covering 80Hz..Nyquist)
    const FRAME_SIZE: usize = 1024;
    const BINS: usize = 32;
    let nyquist = (sr * 0.5).max(1.0);
    let frame_count = (samples.len() / FRAME_SIZE).clamp(1, 24);
    let mut prev_mag = [0.0_f32; BINS];
    let mut centroid_acc = 0.0_f32;
    let mut rolloff_acc = 0.0_f32;
    let mut flux_acc = 0.0_f32;
    let mut sub_bass_acc = 0.0_f32;
    let mut mid_acc = 0.0_f32;
    let mut air_acc = 0.0_f32;
    let mut vocal_acc = 0.0_f32;
    let mut frame_energies = Vec::with_capacity(frame_count);

    for f_idx in 0..frame_count {
        let start = (f_idx * samples.len()) / frame_count;
        let end = (start + FRAME_SIZE).min(samples.len());
        let frame = &samples[start..end];
        let flen = frame.len() as f32;

        let mut frame_sq = 0.0_f32;
        for &s in frame {
            frame_sq += s * s;
        }
        frame_energies.push((frame_sq / flen.max(1.0)).sqrt());

        let mut mag = [0.0_f32; BINS];
        let mut total_mag = 0.0_f32;
        let mut weighted_freq = 0.0_f32;
        let mut sub = 0.0_f32;
        let mut mid = 0.0_f32;
        let mut air = 0.0_f32;
        let mut vocal = 0.0_f32;

        for (b, slot) in mag.iter_mut().enumerate() {
            let freq = if b == 0 {
                80.0
            } else {
                (b as f32 * nyquist) / BINS as f32
            };
            let omega = 2.0 * PI * freq / sr;
            let mut re = 0.0_f32;
            let mut im = 0.0_f32;
            for (j, &s) in frame.iter().enumerate() {
                let angle = omega * j as f32;
                re += s * angle.cos();
                im -= s * angle.sin();
            }
            let m = (re * re + im * im).sqrt() / flen.max(1.0);
            *slot = m;
            total_mag += m;
            weighted_freq += freq * m;

            if freq <= 150.0 {
                sub += m;
            } else if freq <= 2500.0 {
                mid += m;
            } else {
                air += m;
            }
            if (300.0..=3000.0).contains(&freq) {
                vocal += m;
            }
        }

        if total_mag > 1e-6 {
            centroid_acc += (weighted_freq / total_mag) / nyquist;
            let target = total_mag * 0.85;
            let mut cum = 0.0_f32;
            let mut rolloff_freq = nyquist;
            for (b, &m) in mag.iter().enumerate() {
                cum += m;
                if cum >= target {
                    rolloff_freq = ((b + 1) as f32 * nyquist) / BINS as f32;
                    break;
                }
            }
            rolloff_acc += rolloff_freq / nyquist;
            sub_bass_acc += sub / total_mag;
            mid_acc += mid / total_mag;
            air_acc += air / total_mag;
            vocal_acc += vocal / total_mag;
        }

        if f_idx > 0 {
            let mut diff = 0.0_f32;
            for b in 0..BINS {
                let d = mag[b] - prev_mag[b];
                if d > 0.0 {
                    diff += d;
                }
            }
            flux_acc += diff;
        }
        prev_mag = mag;
    }

    let fc = frame_count as f32;
    out[3] = (centroid_acc / fc).clamp(0.0, 1.0);
    out[4] = (rolloff_acc / fc).clamp(0.0, 1.0);
    out[5] = ((flux_acc / fc.max(1.0)) * 4.0).clamp(0.0, 1.0);
    out[7] = (sub_bass_acc / fc).clamp(0.0, 1.0);
    out[8] = (mid_acc / fc).clamp(0.0, 1.0);
    out[9] = (air_acc / fc).clamp(0.0, 1.0);
    out[11] = (vocal_acc / fc).clamp(0.0, 1.0);

    // Onset density & simple tempo estimate from frame energy envelope.
    let duration_sec = (n / sr).max(0.1);
    let mean_e = frame_energies.iter().sum::<f32>() / frame_energies.len() as f32;
    let mut onsets = 0usize;
    for i in 1..frame_energies.len() {
        if frame_energies[i] > mean_e * 1.25 && frame_energies[i] > frame_energies[i - 1] * 1.15 {
            onsets += 1;
        }
    }
    let onsets_per_sec = onsets as f32 / duration_sec;
    out[10] = (onsets_per_sec / 8.0).clamp(0.0, 1.0);
    let estimated_bpm = (onsets_per_sec * 60.0).clamp(60.0, 180.0);
    out[0] = ((estimated_bpm - 60.0) / 120.0).clamp(0.0, 1.0);

    out
}
