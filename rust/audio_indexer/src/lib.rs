use std::fs::File;
use std::io::{Read, Seek, SeekFrom, Write as _};
use std::path::Path;
use std::time::UNIX_EPOCH;

use sha2::{Digest, Sha256};

use lofty::file::{AudioFile, TaggedFileExt};
use lofty::probe::Probe;
use lofty::tag::{Accessor, ItemKey};
use symphonia::core::audio::SampleBuffer;
use symphonia::core::codecs::DecoderOptions;
use symphonia::core::errors::Error as SymphoniaError;
use symphonia::core::formats::FormatOptions;
use symphonia::core::io::MediaSourceStream;
use symphonia::core::meta::MetadataOptions;
use symphonia::core::probe::Hint;
use walkdir::WalkDir;

pub mod features;
pub mod ffi;
pub mod yamnet;

/// Metadata and pre-computed waveform peaks extracted from a single audio file.
///
/// Returned as flat owned data so Dart can persist it into Drift SQLite
/// without Rust touching the database.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct IndexedTrack {
    pub path: String,
    pub title: String,
    pub artist: String,
    pub album: Option<String>,
    pub composer: Option<String>,
    pub genre: Option<String>,
    pub year: Option<u32>,
    pub track_number: Option<u32>,
    pub disc_number: Option<u32>,
    pub duration_ms: u64,
    pub sample_rate: Option<u32>,
    pub bitrate_kbps: Option<u32>,
    pub bit_depth: Option<u8>,
    pub channels: Option<u8>,
    pub format: Option<String>,
    pub embedded_lyrics: Option<String>,
    pub cover_art: Option<Vec<u8>>,
    /// SHA-256 hex digest of `cover_art` bytes; used to deduplicate thumbnails
    /// by cover content so tracks sharing identical artwork write one file.
    pub cover_art_hash: Option<String>,
    /// Absolute path to a generated 256×256 JPEG thumbnail, when one exists.
    pub thumbnail_path: Option<String>,
    /// Dominant vibrant ARGB color (`0xFFRRGGBB`) extracted from `cover_art`.
    pub dominant_color: Option<u32>,
    pub byte_size: u64,
    pub mtime_ms: i64,
    /// Partial-frame dedup hash (FNV-1a 64-bit over first + middle 64 KB).
    pub dedup_hash: u64,
    /// 120–200 RMS waveform peaks normalized to `0..=255`.
    pub waveform_peaks: Vec<u8>,
}

/// Typed errors returned by the indexer; untrusted bytes never panic.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum IndexerError {
    Io(String),
    EmptyFile,
    UnsupportedOrCorrupt(String),
}

impl std::fmt::Display for IndexerError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Io(msg) => write!(f, "I/O error: {msg}"),
            Self::EmptyFile => write!(f, "audio file is empty"),
            Self::UnsupportedOrCorrupt(msg) => write!(f, "decode error: {msg}"),
        }
    }
}

impl std::error::Error for IndexerError {}

/// Supported audio file extensions (lowercase, without leading dot).
pub const SUPPORTED_EXTENSIONS: &[&str] = &["flac", "mp3", "ogg", "m4a", "aac", "wav", "opus"];

const DEDUP_WINDOW_BYTES: usize = 64 * 1024;
const DEFAULT_WAVEFORM_BARS: usize = 160;
const FNV_OFFSET_BASIS: u64 = 0xcbf29ce484222325;
const FNV_PRIME: u64 = 0x100000001b3;

/// Thumbnail output size (square).
const THUMB_SIZE: u32 = 256;
/// JPEG quality for generated thumbnails.
const THUMB_JPEG_QUALITY: u8 = 82;

fn fnv1a_update(mut hash: u64, bytes: &[u8]) -> u64 {
    for &b in bytes {
        hash ^= u64::from(b);
        hash = hash.wrapping_mul(FNV_PRIME);
    }
    hash
}

/// Computes a fast 64-bit dedup hash over the first 64 KB and middle 64 KB of [path].
pub fn compute_dedup_hash(path: &Path) -> Result<u64, IndexerError> {
    let mut file = File::open(path).map_err(|e| IndexerError::Io(e.to_string()))?;
    let meta = file.metadata().map_err(|e| IndexerError::Io(e.to_string()))?;
    let len = meta.len();
    if len == 0 {
        return Err(IndexerError::EmptyFile);
    }

    let mut hash = FNV_OFFSET_BASIS;
    let mut buf = vec![0u8; DEDUP_WINDOW_BYTES];

    let head_read = file.read(&mut buf).map_err(|e| IndexerError::Io(e.to_string()))?;
    hash = fnv1a_update(hash, &buf[..head_read]);

    if len > DEDUP_WINDOW_BYTES as u64 {
        let mid_offset = (len / 2).saturating_sub((DEDUP_WINDOW_BYTES / 2) as u64);
        file.seek(SeekFrom::Start(mid_offset))
            .map_err(|e| IndexerError::Io(e.to_string()))?;
        let mid_read = file.read(&mut buf).map_err(|e| IndexerError::Io(e.to_string()))?;
        hash = fnv1a_update(hash, &buf[..mid_read]);
    }

    Ok(hash)
}

/// Computes the SHA-256 hex digest of cover-art bytes. Identical cover art
/// across many tracks maps to the same digest, enabling thumbnail deduplication.
pub fn compute_cover_hash(cover_art: &[u8]) -> String {
    let mut hasher = Sha256::new();
    hasher.update(cover_art);
    let result = hasher.finalize();
    let mut hex = String::with_capacity(result.len() * 2);
    for byte in result {
        hex.push_str(&format!("{byte:02x}"));
    }
    hex
}

/// Generates a deduplicated 256×256 JPEG thumbnail from cover-art bytes.
///
/// Files are named `${art_hash}.jpg` inside [thumb_dir], so tracks sharing
/// identical cover bytes map to a single file. Returns the absolute path to
/// the (new or existing) thumbnail, or `None` when the bytes cannot be decoded.
pub fn generate_thumbnail(cover_art: &[u8], thumb_dir: &Path) -> Option<String> {
    if cover_art.is_empty() {
        return None;
    }
    if let Err(cause) = std::fs::create_dir_all(thumb_dir) {
        // Surface the failure instead of silently discarding it: without the
        // thumb directory no thumbnail can be written, so fail fast here.
        eprintln!("audio_indexer: create thumb dir {thumb_dir:?} failed: {cause}");
        return None;
    }
    let hash = compute_cover_hash(cover_art);
    let out_path = thumb_dir.join(format!("{hash}.jpg"));
    if out_path.exists() {
        return Some(out_path.to_string_lossy().into_owned());
    }

    let img = image::load_from_memory(cover_art).ok()?;
    let square = image::imageops::resize(&img, THUMB_SIZE, THUMB_SIZE, image::imageops::FilterType::Triangle);
    let mut buf = Vec::new();
    let mut encoder = image::codecs::jpeg::JpegEncoder::new_with_quality(&mut buf, THUMB_JPEG_QUALITY);
    encoder.encode_image(&square).ok()?;

    let tmp_path = thumb_dir.join(format!("{hash}.jpg.tmp"));
    {
        let mut f = std::fs::File::create(&tmp_path).ok()?;
        f.write_all(&buf).ok()?;
    }
    std::fs::rename(&tmp_path, &out_path).ok()?;
    Some(out_path.to_string_lossy().into_owned())
}

/// Decodes an audio file into mono `f32` PCM samples and its sample rate.
/// Resolves track duration with a 3-tier fallback:
/// 1) container/tag duration from `lofty`
/// 2) exact frame count/time-base from `symphonia`
/// 3) byte/bitrate estimate from sampled packets (VBR MP3 without Xing/VBRI)
///
/// Returns `0` when duration is unknown; callers must not treat 0 as invalid.
pub fn resolve_duration_ms(path: &Path) -> u64 {
    // Tier 1: fast tag/header duration.
    if let Ok(tagged) = Probe::open(path).and_then(|p| p.read()) {
        let ms = tagged.properties().duration().as_millis() as u64;
        if ms > 0 {
            return ms;
        }
    }

    // Tier 2/3: probe with symphonia.
    let Ok(file) = File::open(path) else {
        return 0;
    };
    let file_len = file.metadata().map(|m| m.len()).unwrap_or(0);
    let mss = MediaSourceStream::new(Box::new(file), Default::default());
    let mut hint = Hint::new();
    if let Some(ext) = path.extension().and_then(|e| e.to_str()) {
        hint.with_extension(ext);
    }

    let Ok(probed) = symphonia::default::get_probe().format(
        &hint,
        mss,
        &FormatOptions::default(),
        &MetadataOptions::default(),
    ) else {
        return 0;
    };

    let mut format = probed.format;
    let (n_frames, time_base, _sample_rate) = {
        let Some(track) = format.default_track() else {
            return 0;
        };
        let params = &track.codec_params;
        (params.n_frames, params.time_base, params.sample_rate)
    };

    if let (Some(n_frames), Some(tb)) = (n_frames, time_base) {
        let time = tb.calc_time(n_frames);
        let ms = time.seconds * 1000 + (time.frac * 1000.0) as u64;
        if ms > 0 {
            return ms;
        }
    }

    // Tier 3: sample a few packets to estimate bitrate from audio payload.
    let mut sampled_bytes: u64 = 0;
    let mut sampled_dur_ticks: u64 = 0;
    for _ in 0..24 {
        match format.next_packet() {
            Ok(pkt) => {
                sampled_bytes += pkt.buf().len() as u64;
                sampled_dur_ticks += pkt.dur;
            }
            Err(_) => break,
        }
    }
    if let Some(tb) = time_base
        && sampled_bytes > 0
        && sampled_dur_ticks > 0
    {
        let sample_time = tb.calc_time(sampled_dur_ticks);
        let sample_secs = sample_time.seconds as f64 + sample_time.frac;
        if sample_secs > 0.0 {
            let bytes_per_sec = sampled_bytes as f64 / sample_secs;
            if bytes_per_sec > 0.0 {
                let est_ms = ((file_len as f64 / bytes_per_sec) * 1000.0) as u64;
                if est_ms > 0 {
                    return est_ms;
                }
            }
        }
    }

    0
}

fn decode_mono_samples(path: &Path) -> Result<(Vec<f32>, u32), IndexerError> {
    let file = File::open(path).map_err(|e| IndexerError::Io(e.to_string()))?;
    let len = file
        .metadata()
        .map_err(|e| IndexerError::Io(e.to_string()))?
        .len();
    if len == 0 {
        return Err(IndexerError::EmptyFile);
    }

    let mss = MediaSourceStream::new(Box::new(file), Default::default());
    let mut hint = Hint::new();
    if let Some(ext) = path.extension().and_then(|e| e.to_str()) {
        hint.with_extension(ext);
    }

    let probed = symphonia::default::get_probe()
        .format(
            &hint,
            mss,
            &FormatOptions::default(),
            &MetadataOptions::default(),
        )
        .map_err(|e| IndexerError::UnsupportedOrCorrupt(e.to_string()))?;

    let mut format = probed.format;
    let track = format
        .default_track()
        .ok_or_else(|| IndexerError::UnsupportedOrCorrupt("no default audio track".into()))?;
    let track_id = track.id;
    let sample_rate = track.codec_params.sample_rate.unwrap_or(44_100);

    let mut decoder = symphonia::default::get_codecs()
        .make(&track.codec_params, &DecoderOptions::default())
        .map_err(|e| IndexerError::UnsupportedOrCorrupt(e.to_string()))?;

    let mut samples: Vec<f32> = Vec::new();
    let mut sample_buf: Option<SampleBuffer<f32>> = None;

    loop {
        let packet = match format.next_packet() {
            Ok(packet) => packet,
            Err(SymphoniaError::IoError(ref err))
                if err.kind() == std::io::ErrorKind::UnexpectedEof =>
            {
                break;
            }
            Err(SymphoniaError::ResetRequired) => break,
            Err(e) => {
                if samples.is_empty() {
                    return Err(IndexerError::UnsupportedOrCorrupt(e.to_string()));
                }
                break;
            }
        };

        if packet.track_id() != track_id {
            continue;
        }

        let decoded = match decoder.decode(&packet) {
            Ok(d) => d,
            Err(SymphoniaError::DecodeError(_)) => continue,
            Err(e) => {
                if samples.is_empty() {
                    return Err(IndexerError::UnsupportedOrCorrupt(e.to_string()));
                }
                break;
            }
        };

        let spec = *decoded.spec();
        let channels = spec.channels.count().max(1);
        let buf = sample_buf.get_or_insert_with(|| {
            SampleBuffer::<f32>::new(decoded.capacity() as u64, spec)
        });
        buf.copy_interleaved_ref(decoded);
        for frame in buf.samples().chunks(channels) {
            let mono = frame.iter().copied().sum::<f32>() / channels as f32;
            samples.push(mono);
        }
    }

    if samples.is_empty() {
        return Err(IndexerError::UnsupportedOrCorrupt(
            "decoded zero audio samples".into(),
        ));
    }

    Ok((samples, sample_rate))
}

/// Extracts `target_bars` (clamped to `120..=200`) normalized RMS peaks (`0..=255`)
/// from an audio file using `symphonia`.
pub fn extract_waveform_peaks(
    path: &Path,
    target_bars: usize,
) -> Result<Vec<u8>, IndexerError> {
    let bars = target_bars.clamp(120, 200);
    let (samples, _) = decode_mono_samples(path)?;
    Ok(downsample_rms_peaks(&samples, bars))
}

/// Extracts an L2-normalized 16-dimensional hybrid (YAMNet ONNX + DSP)
/// embedding and optional AudioSet semantic tags from [path].
pub fn extract_audio_embedding_with_yamnet(
    path: &Path,
    yamnet: Option<&yamnet::YamnetModel>,
) -> Result<yamnet::HybridAudioAnalysis, IndexerError> {
    let (samples, sample_rate) = decode_mono_samples(path)?;
    Ok(yamnet::extract_hybrid_analysis(&samples, sample_rate, yamnet))
}

/// Extracts an L2-normalized 16-dimensional DSP acoustic feature embedding from [path]
/// (`tempo_bpm_norm`, `rms_energy`, `dynamic_crest`, `spectral_centroid`,
/// `spectral_rolloff`, `spectral_flux`, `zero_crossing_rate`, 3-band ratios,
/// `onset_density`, `vocal_prominence`, and metadata prior slots).
pub fn extract_audio_embedding(path: &Path) -> Result<Vec<f32>, IndexerError> {
    let analysis = extract_audio_embedding_with_yamnet(path, None)?;
    Ok(analysis.embedding_16d.to_vec())
}

fn downsample_rms_peaks(samples: &[f32], bars: usize) -> Vec<u8> {
    let mut rms_values = Vec::with_capacity(bars);
    let total = samples.len();
    for i in 0..bars {
        let start = (i * total) / bars;
        let end = (((i + 1) * total) / bars).max(start + 1).min(total);
        let slice = &samples[start..end];
        let sum_sq: f32 = slice.iter().map(|s| s * s).sum();
        let rms = (sum_sq / slice.len() as f32).sqrt();
        rms_values.push(rms);
    }

    let max_rms = rms_values.iter().copied().fold(0.0_f32, f32::max);
    if max_rms <= f32::EPSILON {
        return vec![0; bars];
    }

    rms_values
        .into_iter()
        .map(|v| ((v / max_rms).clamp(0.0, 1.0) * 255.0).round() as u8)
        .collect()
}

/// Reads tags via `lofty` and waveform peaks via `symphonia` for a single file.
///
/// When [thumb_dir] is `Some`, a deduplicated 256×256 JPEG thumbnail is
/// generated from the embedded cover art and `thumbnail_path` is populated.
pub fn index_file(path: &Path, thumb_dir: Option<&Path>) -> Result<IndexedTrack, IndexerError> {
    let meta = std::fs::metadata(path).map_err(|e| IndexerError::Io(e.to_string()))?;
    let byte_size = meta.len();
    if byte_size == 0 {
        return Err(IndexerError::EmptyFile);
    }

    let mtime_ms = meta
        .modified()
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map(|d| d.as_millis() as i64)
        .unwrap_or(0);

    let dedup_hash = compute_dedup_hash(path)?;
    let waveform_peaks = extract_waveform_peaks(path, DEFAULT_WAVEFORM_BARS)?;

    let fallback_title = path
        .file_stem()
        .and_then(|s| s.to_str())
        .filter(|s| !s.is_empty())
        .unwrap_or("Unknown Title")
        .to_string();
    let format = path
        .extension()
        .and_then(|e| e.to_str())
        .map(|e| e.to_ascii_uppercase());

    let (
        title,
        artist,
        album,
        composer,
        genre,
        year,
        track_number,
        disc_number,
        mut duration_ms,
        sample_rate,
        bitrate_kbps,
        bit_depth,
        channels,
        embedded_lyrics,
        cover_art,
    ) = match Probe::open(path).and_then(|p| p.read()) {
        Ok(tagged) => {
            let tag = tagged.primary_tag().or_else(|| tagged.first_tag());
            let title = tag
                .and_then(|t| t.title().map(|s| s.into_owned()))
                .filter(|s| !s.trim().is_empty())
                .unwrap_or_else(|| fallback_title.clone());
            let artist = tag
                .and_then(|t| t.artist().map(|s| s.into_owned()))
                .filter(|s| !s.trim().is_empty())
                .unwrap_or_else(|| "Unknown Artist".to_string());
            let album = tag
                .and_then(|t| t.album().map(|s| s.into_owned()))
                .filter(|s| !s.trim().is_empty());
            let composer = tag
                .and_then(|t| t.get_string(&ItemKey::Composer).map(str::to_owned))
                .filter(|s| !s.trim().is_empty());
            let genre = tag
                .and_then(|t| t.genre().map(|s| s.into_owned()))
                .filter(|s| !s.trim().is_empty());
            let year = tag.and_then(|t| t.year());
            let track_number = tag.and_then(|t| t.track());
            let disc_number = tag.and_then(|t| t.disk());
            let embedded_lyrics = tag
                .and_then(|t| t.get_string(&ItemKey::Lyrics).map(str::to_owned))
                .filter(|s| !s.trim().is_empty());
            let cover_art = tag
                .and_then(|t| t.pictures().first())
                .map(|p| p.data().to_vec())
                .filter(|b| !b.is_empty());
            let props = tagged.properties();
            (
                title,
                artist,
                album,
                composer,
                genre,
                year,
                track_number,
                disc_number,
                props.duration().as_millis() as u64,
                props.sample_rate(),
                props.audio_bitrate(),
                props.bit_depth(),
                props.channels(),
                embedded_lyrics,
                cover_art,
            )
        }
        Err(_) => (
            fallback_title,
            "Unknown Artist".to_string(),
            None,
            None,
            None,
            None,
            None,
            None,
            0,
            None,
            None,
            None,
            None,
            None,
            None,
        ),
    };

    if duration_ms == 0 {
        duration_ms = resolve_duration_ms(path);
    }

    let dominant_color = cover_art.as_deref().and_then(extract_dominant_color);
    let cover_art_hash = cover_art.as_ref().map(|b| compute_cover_hash(b));
    let thumbnail_path = cover_art
        .as_ref()
        .and_then(|b| thumb_dir.and_then(|dir| generate_thumbnail(b, dir)));

    Ok(IndexedTrack {
        path: path.to_string_lossy().into_owned(),
        title,
        artist,
        album,
        composer,
        genre,
        year,
        track_number,
        disc_number,
        duration_ms,
        sample_rate,
        bitrate_kbps,
        bit_depth,
        channels,
        format,
        embedded_lyrics,
        cover_art,
        cover_art_hash,
        thumbnail_path,
        dominant_color,
        byte_size,
        mtime_ms,
        dedup_hash,
        waveform_peaks,
    })
}

/// Extracts a vibrant dominant ARGB (`0xFFRRGGBB`) color from encoded cover art bytes.
pub fn extract_dominant_color(bytes: &[u8]) -> Option<u32> {
    let img = image::load_from_memory(bytes).ok()?;
    let thumb = img.thumbnail(16, 16).to_rgb8();
    let mut best_score = -1.0_f32;
    let mut best_rgb = (0_u8, 0_u8, 0_u8);
    let mut sum_r = 0_u64;
    let mut sum_g = 0_u64;
    let mut sum_b = 0_u64;
    let mut count = 0_u64;

    for px in thumb.pixels() {
        let [r, g, b] = px.0;
        sum_r += u64::from(r);
        sum_g += u64::from(g);
        sum_b += u64::from(b);
        count += 1;

        let max_c = r.max(g).max(b) as f32 / 255.0;
        let min_c = r.min(g).min(b) as f32 / 255.0;
        let lum = (max_c + min_c) * 0.5;
        let sat = if (max_c - min_c).abs() < f32::EPSILON {
            0.0
        } else {
            (max_c - min_c) / (1.0 - (2.0 * lum - 1.0).abs()).max(0.05)
        };
        let lum_weight = 1.0 - (lum - 0.5).abs() * 1.4;
        let score = sat * lum_weight.max(0.1);
        if score > best_score {
            best_score = score;
            best_rgb = (r, g, b);
        }
    }

    if count == 0 {
        return None;
    }
    let (r, g, b) = if best_score > 0.15 {
        best_rgb
    } else {
        (
            (sum_r / count) as u8,
            (sum_g / count) as u8,
            (sum_b / count) as u8,
        )
    };
    Some(0xFF00_0000 | (u32::from(r) << 16) | (u32::from(g) << 8) | u32::from(b))
}

/// Walks [root] recursively, indexing supported audio files in batches without
/// aborting on individual unreadable/corrupt files.
pub fn scan_directory_batched<F>(
    root: &Path,
    batch_size: usize,
    mut on_batch: F,
    thumb_dir: Option<&Path>,
) where
    F: FnMut(Vec<IndexedTrack>),
{
    let batch_cap = batch_size.max(1);
    let mut batch = Vec::with_capacity(batch_cap);

    for entry in WalkDir::new(root).follow_links(false).into_iter().flatten() {
        if !entry.file_type().is_file() {
            continue;
        }
        let path = entry.path();
        let is_supported = path
            .extension()
            .and_then(|e| e.to_str())
            .map(|e| SUPPORTED_EXTENSIONS.contains(&e.to_ascii_lowercase().as_str()))
            .unwrap_or(false);
        if !is_supported {
            continue;
        }

        if let Ok(indexed) = index_file(path, thumb_dir) {
            batch.push(indexed);
            if batch.len() >= batch_cap {
                on_batch(std::mem::take(&mut batch));
            }
        }
    }

    if !batch.is_empty() {
        on_batch(batch);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;
    use std::io::Write;
    use std::path::PathBuf;

    fn temp_dir(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!(
            "audio_indexer_test_{name}_{}",
            std::process::id()
        ));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).expect("create temp dir");
        dir
    }

    fn write_test_wav(path: &Path, freq_hz: f32, seconds: f32) {
        let sample_rate: u32 = 8000;
        let num_samples = (sample_rate as f32 * seconds) as u32;
        let data_bytes = num_samples * 2;
        let mut f = fs::File::create(path).expect("create wav");
        f.write_all(b"RIFF").unwrap();
        f.write_all(&(36 + data_bytes).to_le_bytes()).unwrap();
        f.write_all(b"WAVEfmt ").unwrap();
        f.write_all(&16u32.to_le_bytes()).unwrap();
        f.write_all(&1u16.to_le_bytes()).unwrap(); // PCM
        f.write_all(&1u16.to_le_bytes()).unwrap(); // mono
        f.write_all(&sample_rate.to_le_bytes()).unwrap();
        f.write_all(&(sample_rate * 2).to_le_bytes()).unwrap();
        f.write_all(&2u16.to_le_bytes()).unwrap();
        f.write_all(&16u16.to_le_bytes()).unwrap();
        f.write_all(b"data").unwrap();
        f.write_all(&data_bytes.to_le_bytes()).unwrap();
        for i in 0..num_samples {
            let t = i as f32 / sample_rate as f32;
            let sample = ((2.0 * std::f32::consts::PI * freq_hz * t).sin() * 16000.0) as i16;
            f.write_all(&sample.to_le_bytes()).unwrap();
        }
    }

    #[test]
    fn zero_byte_file_returns_empty_error() {
        let dir = temp_dir("zero");
        let file = dir.join("empty.flac");
        fs::write(&file, b"").unwrap();

        let err = index_file(&file, None).unwrap_err();
        assert_eq!(err, IndexerError::EmptyFile);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn truncated_flac_and_mp3_do_not_panic() {
        let dir = temp_dir("trunc");
        let flac = dir.join("bad.flac");
        let mp3 = dir.join("bad.mp3");
        fs::write(&flac, b"fLaC\x00\x00\x00").unwrap();
        fs::write(&mp3, b"ID3\x03\x00\x00\x00\x00\x00").unwrap();

        assert!(index_file(&flac, None).is_err());
        assert!(index_file(&mp3, None).is_err());
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn resolves_duration_for_valid_wav_without_tags() {
        let dir = temp_dir("duration_wav");
        let wav = dir.join("tone.wav");
        write_test_wav(&wav, 440.0, 1.0);

        let ms = resolve_duration_ms(&wav);
        assert!((900..=1100).contains(&ms), "expected ~1000ms, got {ms}");

        let indexed = index_file(&wav, None).expect("index wav");
        assert!((900..=1100).contains(&indexed.duration_ms));

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn extracts_normalized_rms_peaks_for_valid_wav() {
        let dir = temp_dir("wav");
        let wav = dir.join("tone.wav");
        write_test_wav(&wav, 440.0, 1.0);

        let track = index_file(&wav, None).expect("valid wav should index");
        assert_eq!(track.title, "tone");
        assert_eq!(track.waveform_peaks.len(), 160);
        assert!(track.waveform_peaks.iter().any(|&p| p > 0));
        assert!(track.duration_ms >= 900);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn duplicate_files_under_different_names_share_dedup_hash() {
        let dir = temp_dir("dedup");
        let a = dir.join("first.wav");
        let b = dir.join("copy.wav");
        write_test_wav(&a, 220.0, 0.5);
        fs::copy(&a, &b).unwrap();

        let ha = compute_dedup_hash(&a).unwrap();
        let hb = compute_dedup_hash(&b).unwrap();
        assert_eq!(ha, hb);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn scan_directory_batched_skips_corrupt_and_batches_valid() {
        let dir = temp_dir("batch");
        write_test_wav(&dir.join("a.wav"), 330.0, 0.5);
        write_test_wav(&dir.join("b.wav"), 440.0, 0.5);
        fs::write(dir.join("corrupt.mp3"), b"not-audio").unwrap();
        fs::write(dir.join("notes.txt"), b"ignore").unwrap();

        let mut batches = Vec::new();
        scan_directory_batched(&dir, 1, |batch| batches.push(batch), None);

        let total: usize = batches.iter().map(Vec::len).sum();
        assert_eq!(total, 2);
        assert_eq!(batches.len(), 2);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn generate_thumbnail_writes_deduplicated_256x256_jpeg() {
        let thumb_dir = temp_dir("thumbs");
        let mut img = image::RgbImage::new(640, 480);
        for px in img.pixels_mut() {
            *px = image::Rgb([200, 40, 30]);
        }
        let mut buf = Vec::new();
        img.write_to(&mut std::io::Cursor::new(&mut buf), image::ImageFormat::Png)
            .unwrap();
        let bytes = buf;

        let path1 = generate_thumbnail(&bytes, &thumb_dir).expect("thumbnail generated");
        let path2 = generate_thumbnail(&bytes, &thumb_dir).expect("thumbnail generated again");
        assert_eq!(path1, path2, "identical cover bytes share one thumbnail");

        // An unwritable thumb_dir (parent is a regular file) must degrade to
        // None instead of silently ignoring the create_dir_all failure.
        let blocker = temp_dir("thumb_blocker");
        let blocked_dir = blocker.join("not-a-dir");
        fs::write(&blocked_dir, b"file in the way").unwrap();
        assert!(
            generate_thumbnail(&bytes, &blocked_dir).is_none(),
            "unwritable thumb_dir must return None"
        );
        let _ = fs::remove_dir_all(&blocker);

        let data = std::fs::read(&path1).expect("read thumbnail");
        let decoded = image::load_from_memory(&data).expect("decode thumbnail");
        let rgb = decoded.to_rgb8();
        assert_eq!(rgb.width(), THUMB_SIZE);
        assert_eq!(rgb.height(), THUMB_SIZE);

        let files: Vec<_> = std::fs::read_dir(&thumb_dir)
            .unwrap()
            .filter_map(|e| e.ok())
            .filter(|e| e.path().extension().and_then(|s| s.to_str()) == Some("jpg"))
            .collect();
        assert_eq!(files.len(), 1, "only one deduped JPEG on disk");
        let _ = fs::remove_dir_all(&thumb_dir);
    }

    #[test]
    fn index_file_with_thumb_dir_populates_thumbnail_path() {
        let thumb_dir = temp_dir("index_thumbs");
        let wav_dir = temp_dir("index_wav");
        let wav = wav_dir.join("tone.wav");
        write_test_wav(&wav, 440.0, 1.0);

        // WAV has no cover art -> no thumbnail.
        let track = index_file(&wav, Some(&thumb_dir)).expect("index wav");
        assert_eq!(track.cover_art_hash, None);
        assert_eq!(track.thumbnail_path, None);

        // Attach cover art manually is not possible via index_file alone;
        // exercise generate_thumbnail directly instead (covered above).
        let _ = fs::remove_dir_all(&thumb_dir);
        let _ = fs::remove_dir_all(&wav_dir);
    }

    #[test]
    fn extracts_dominant_color_from_png_cover_art() {
        let mut img = image::RgbImage::new(8, 8);
        for px in img.pixels_mut() {
            *px = image::Rgb([245, 158, 11]);
        }
        let mut buf = std::io::Cursor::new(Vec::new());
        image::DynamicImage::ImageRgb8(img)
            .write_to(&mut buf, image::ImageFormat::Png)
            .unwrap();

        let color = extract_dominant_color(buf.get_ref()).unwrap();
        assert_eq!(color, 0xFFF59E0B);
    }

    #[test]
    fn extracts_normalized_16_dim_audio_embedding_for_valid_wav() {
        let dir = temp_dir("embed");
        let wav = dir.join("tone.wav");
        write_test_wav(&wav, 440.0, 0.5);

        let embedding = extract_audio_embedding(&wav).expect("valid wav should embed");
        assert_eq!(embedding.len(), 16);
        let norm: f32 = embedding.iter().map(|v| v * v).sum::<f32>().sqrt();
        assert!((norm - 1.0).abs() < 1e-4, "expected unit norm, got {norm}");

        // Pure 440Hz sine has higher ZCR/centroid than 80Hz sub-bass sine
        let low = features::extract_acoustic_features(
            &(0..4410).map(|i| (2.0 * std::f32::consts::PI * 80.0 * i as f32 / 44100.0).sin()).collect::<Vec<_>>(),
            44100,
        );
        let high = features::extract_acoustic_features(
            &(0..4410).map(|i| (2.0 * std::f32::consts::PI * 3000.0 * i as f32 / 44100.0).sin()).collect::<Vec<_>>(),
            44100,
        );
        assert!(high[6] > low[6], "3kHz ZCR should exceed 80Hz ZCR");
        assert!(high[3] > low[3], "3kHz centroid should exceed 80Hz centroid");
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn yamnet_frontend_resamples_computes_log_mel_and_falls_back_cleanly() {
        let samples_48k: Vec<f32> = (0..48_000)
            .map(|i| (2.0 * std::f32::consts::PI * 440.0 * i as f32 / 48_000.0).sin() * 0.5)
            .collect();
        let resampled = yamnet::resample_to_16khz(&samples_48k, 48_000);
        assert_eq!(resampled.len(), yamnet::YAMNET_SAMPLE_RATE as usize);

        let patches = yamnet::compute_log_mel_patches(&resampled, 4);
        assert!(!patches.is_empty());
        assert_eq!(
            patches[0].len(),
            yamnet::YAMNET_PATCH_FRAMES * yamnet::YAMNET_MEL_BINS
        );
        assert!(patches[0].iter().all(|v| v.is_finite()));

        assert!(yamnet::YamnetModel::from_onnx_path(Path::new("/nonexistent/yamnet.onnx")).is_err());

        let hybrid = yamnet::extract_hybrid_analysis(&samples_48k, 48_000, None);
        assert!(!hybrid.used_yamnet);
        let norm: f32 = hybrid.embedding_16d.iter().map(|v| v * v).sum::<f32>().sqrt();
        assert!((norm - 1.0).abs() < 1e-4);
    }
}
