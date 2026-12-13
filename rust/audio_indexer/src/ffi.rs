use std::ffi::CString;
use std::os::raw::c_char;
use std::path::Path;
use std::slice;

use serde::Serialize;

use crate::{
    compute_cover_hash, generate_thumbnail, index_file,
    IndexedTrack, IndexerError, SUPPORTED_EXTENSIONS,
};

/// Allocate a NUL-terminated C string from a Rust `String`.
///
/// The caller must call [`audio_indexer_free_string`] to release the memory.
///
/// # Safety
///
/// This function takes ownership of `s` and leaks it if the caller does not
/// call [`audio_indexer_free_string`] on the returned pointer.
#[unsafe(no_mangle)]
#[allow(improper_ctypes_definitions)]
pub extern "C" fn audio_indexer_into_c_string(s: String) -> *mut c_char {
    match CString::new(s) {
        Ok(c_str) => c_str.into_raw(),
        Err(_) => std::ptr::null_mut(),
    }
}

/// Free a C string previously allocated by [`audio_indexer_into_c_string`].
///
/// # Safety
///
/// `ptr` must be a valid pointer previously returned by
/// [`audio_indexer_into_c_string`], and must not have been freed already.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn audio_indexer_free_string(ptr: *mut c_char) {
    if ptr.is_null() {
        return;
    }
    unsafe {
        drop(CString::from_raw(ptr));
    }
}

/// Serialize an [IndexedTrack] to JSON for FFI transfer.
#[derive(Serialize)]
struct IndexedTrackJson {
    path: String,
    title: String,
    artist: String,
    album: Option<String>,
    composer: Option<String>,
    genre: Option<String>,
    year: Option<u32>,
    track_number: Option<u32>,
    disc_number: Option<u32>,
    duration_ms: u64,
    sample_rate: Option<u32>,
    bitrate_kbps: Option<u32>,
    bit_depth: Option<u8>,
    channels: Option<u8>,
    format: Option<String>,
    embedded_lyrics: Option<String>,
    cover_art_hash: Option<String>,
    thumbnail_path: Option<String>,
    dominant_color: Option<u32>,
    byte_size: u64,
    mtime_ms: i64,
    dedup_hash: u64,
    waveform_peaks: Vec<u8>,
}

impl From<&IndexedTrack> for IndexedTrackJson {
    fn from(track: &IndexedTrack) -> Self {
        IndexedTrackJson {
            path: track.path.clone(),
            title: track.title.clone(),
            artist: track.artist.clone(),
            album: track.album.clone(),
            composer: track.composer.clone(),
            genre: track.genre.clone(),
            year: track.year,
            track_number: track.track_number,
            disc_number: track.disc_number,
            duration_ms: track.duration_ms,
            sample_rate: track.sample_rate,
            bitrate_kbps: track.bitrate_kbps,
            bit_depth: track.bit_depth,
            channels: track.channels,
            format: track.format.clone(),
            embedded_lyrics: track.embedded_lyrics.clone(),
            cover_art_hash: track.cover_art_hash.clone(),
            thumbnail_path: track.thumbnail_path.clone(),
            dominant_color: track.dominant_color,
            byte_size: track.byte_size,
            mtime_ms: track.mtime_ms,
            dedup_hash: track.dedup_hash,
            waveform_peaks: track.waveform_peaks.clone(),
        }
    }
}

/// Serialize an [IndexerError] to JSON for FFI transfer.
#[derive(Serialize)]
struct IndexerErrorJson {
    code: &'static str,
    message: String,
}

impl From<&IndexerError> for IndexerErrorJson {
    fn from(err: &IndexerError) -> Self {
        let (code, message) = match err {
            IndexerError::Io(msg) => ("io", msg.clone()),
            IndexerError::EmptyFile => ("empty_file", "audio file is empty".to_string()),
            IndexerError::UnsupportedOrCorrupt(msg) => {
                ("unsupported_or_corrupt", msg.clone())
            }
        };
        IndexerErrorJson { code, message }
    }
}

/// Result wrapper for FFI functions that return either a track or an error.
#[derive(Serialize)]
#[serde(untagged)]
enum IndexFileResult {
    Ok(Box<IndexedTrackJson>),
    Err(IndexerErrorJson),
}

/// Helper: serialize any `T: Serialize` to JSON and return as a C string.
///
/// Returns null on serialization failure.
fn to_c_string<T: Serialize>(value: &T) -> *mut c_char {
    match serde_json::to_string(value) {
        Ok(json) => audio_indexer_into_c_string(json),
        Err(_) => std::ptr::null_mut(),
    }
}

/// Helper: serialize an error to JSON and return as a C string.
fn error_to_c_string(code: &'static str, message: String) -> *mut c_char {
    let err = IndexerErrorJson { code, message };
    to_c_string(&err)
}

/// Index a single audio file at [path], generating a 256×256 JPEG thumbnail
/// in [thumb_dir] when cover art is present.
///
/// Returns a JSON string. On success: `{"ok": {...track fields...}}`.
/// On error: `{"err": {"code": "...", "message": "..."}}`.
///
/// # Safety
///
/// `path_ptr` must be valid for `path_len` bytes of UTF-8 data.
/// `thumb_dir_ptr` must be valid for `thumb_dir_len` bytes of UTF-8 data,
/// or be null when `thumb_dir_len` is 0 (no thumbnail generated).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn audio_indexer_index_file(
    path_ptr: *const u8,
    path_len: usize,
    thumb_dir_ptr: *const u8,
    thumb_dir_len: usize,
) -> *mut c_char {
    if path_ptr.is_null() || path_len == 0 {
        return error_to_c_string("invalid_argument", "path is null or empty".to_string());
    }

    let path_bytes = unsafe { slice::from_raw_parts(path_ptr, path_len) };
    let path_str = match std::str::from_utf8(path_bytes) {
        Ok(s) => s,
        Err(_) => return error_to_c_string("invalid_utf8", "path is not valid UTF-8".to_string()),
    };
    let path = Path::new(path_str);

    let thumb_dir = if thumb_dir_ptr.is_null() || thumb_dir_len == 0 {
        None
    } else {
        let thumb_bytes = unsafe { slice::from_raw_parts(thumb_dir_ptr, thumb_dir_len) };
        match std::str::from_utf8(thumb_bytes) {
            Ok(s) => Some(Path::new(s)),
            Err(_) => {
                return error_to_c_string("invalid_utf8", "thumb_dir is not valid UTF-8".to_string())
            }
        }
    };

    match index_file(path, thumb_dir) {
        Ok(track) => {
            to_c_string(&IndexFileResult::Ok(Box::new(IndexedTrackJson::from(&track))))
        }
        Err(err) => to_c_string(&IndexFileResult::Err(IndexerErrorJson::from(&err))),
    }
}

/// Compute the SHA-256 hex digest of cover-art bytes.
///
/// Returns a JSON string: `{"ok": {"hash": "..."}}` or `{"err": {...}}`.
///
/// # Safety
///
/// `bytes_ptr` must be valid for `bytes_len` bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn audio_indexer_compute_cover_hash(
    bytes_ptr: *const u8,
    bytes_len: usize,
) -> *mut c_char {
    if bytes_ptr.is_null() || bytes_len == 0 {
        return error_to_c_string(
            "empty_bytes",
            "no cover art bytes provided".to_string(),
        );
    }

    let bytes = unsafe { slice::from_raw_parts(bytes_ptr, bytes_len) };
    let hash = compute_cover_hash(bytes);
    to_c_string(&serde_json::json!({"ok": {"hash": hash}}))
}

/// Generate a 256×256 JPEG thumbnail from cover-art bytes in [thumb_dir].
///
/// Returns a JSON string: `{"ok": {"thumbnail_path": "..."}}` or `{"err": {...}}`.
///
/// # Safety
///
/// `bytes_ptr` must be valid for `bytes_len` bytes.
/// `thumb_dir_ptr` must be valid for `thumb_dir_len` bytes of UTF-8 data,
/// or null when `thumb_dir_len` is 0.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn audio_indexer_generate_thumbnail(
    bytes_ptr: *const u8,
    bytes_len: usize,
    thumb_dir_ptr: *const u8,
    thumb_dir_len: usize,
) -> *mut c_char {
    if bytes_ptr.is_null() || bytes_len == 0 {
        return error_to_c_string(
            "empty_bytes",
            "no cover art bytes provided".to_string(),
        );
    }

    let bytes = unsafe { slice::from_raw_parts(bytes_ptr, bytes_len) };
    let thumb_dir = if thumb_dir_ptr.is_null() || thumb_dir_len == 0 {
        None
    } else {
        let thumb_bytes = unsafe { slice::from_raw_parts(thumb_dir_ptr, thumb_dir_len) };
        match std::str::from_utf8(thumb_bytes) {
            Ok(s) => Some(Path::new(s)),
            Err(_) => {
                return error_to_c_string("invalid_utf8", "thumb_dir is not valid UTF-8".to_string())
            }
        }
    };

    let dir = thumb_dir.unwrap_or_else(|| Path::new(""));
    match generate_thumbnail(bytes, dir) {
        Some(thumbnail_path) => {
            to_c_string(&serde_json::json!({"ok": {"thumbnail_path": thumbnail_path}}))
        }
        None => error_to_c_string(
            "decode_error",
            "could not decode cover art".to_string(),
        ),
    }
}

/// Return the list of supported audio file extensions as a JSON array.
///
/// Returns a JSON string: `{"ok": {"extensions": ["flac", "mp3", ...]}}`.
#[unsafe(no_mangle)]
pub extern "C" fn audio_indexer_supported_extensions() -> *mut c_char {
    let exts: Vec<&str> = SUPPORTED_EXTENSIONS.to_vec();
    to_c_string(&serde_json::json!({"ok": {"extensions": exts}}))
}

/// Return the thumbnail output size in pixels.
///
/// Returns a JSON string: `{"ok": {"size": 256}}`.
#[unsafe(no_mangle)]
pub extern "C" fn audio_indexer_thumbnail_size() -> *mut c_char {
    to_c_string(&serde_json::json!({"ok": {"size": 256u32}}))
}

/// Return the JPEG quality used for thumbnails.
///
/// Returns a JSON string: `{"ok": {"quality": 82}}`.
#[unsafe(no_mangle)]
pub extern "C" fn audio_indexer_thumbnail_quality() -> *mut c_char {
    to_c_string(&serde_json::json!({"ok": {"quality": 82u8}}))
}
