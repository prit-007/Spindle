//! Stable C ABI for embedding the QuickJS engine through `dart:ffi`.
//!
//! The engine is `!Send` (QuickJS runtimes are thread-bound), so the embedder
//! must create, use, and destroy a handle on a single thread. The Dart side
//! owns one long-lived background isolate for exactly this reason.

use std::ffi::{CStr, CString, c_char};
use std::ptr;

use serde_json::{Value, json};

use crate::transport::HttpTransport;
use crate::MornyeJsEngine;

/// Opaque engine handle owned by the embedder.
pub struct MornyeHandle {
    engine: MornyeJsEngine,
}

/// ABI version understood by the Dart bindings.
#[unsafe(no_mangle)]
pub extern "C" fn mornye_js_abi_version() -> u32 {
    1
}

/// Creates an engine restricted to `allowed_domains_json` (a JSON string array).
///
/// Returns `null` when the engine cannot be created.
///
/// # Safety
/// `allowed_domains_json` must be null or a valid NUL-terminated UTF-8 string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn mornye_js_create(
    allowed_domains_json: *const c_char,
) -> *mut MornyeHandle {
    let domains = unsafe { parse_domains(allowed_domains_json) };
    let transport = HttpTransport::new(domains, "SpotiFLAC-Mobile");
    match MornyeJsEngine::new(Box::new(transport)) {
        Ok(engine) => Box::into_raw(Box::new(MornyeHandle { engine })),
        Err(_) => ptr::null_mut(),
    }
}

/// Loads an extension script.
///
/// Returns `null` on success or an owned error string on failure. Free a
/// non-null result with [`mornye_js_free_string`].
///
/// # Safety
/// `handle` must come from [`mornye_js_create`] and `script` must be null or a
/// valid NUL-terminated UTF-8 string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn mornye_js_load(
    handle: *mut MornyeHandle,
    script: *const c_char,
) -> *mut c_char {
    let Some(handle) = (unsafe { handle.as_ref() }) else {
        return into_c("null engine handle".to_owned());
    };
    let Some(script) = (unsafe { cstr(script) }) else {
        return into_c("missing script".to_owned());
    };
    match handle.engine.load(&script) {
        Ok(()) => ptr::null_mut(),
        Err(error) => into_c(error.message().to_owned()),
    }
}

/// Invokes `hook` with a JSON array of arguments.
///
/// Always returns an owned string: either the JSON result or an error envelope
/// `{"__ffi_error": "..."}`. Free it with [`mornye_js_free_string`].
///
/// # Safety
/// `handle` must come from [`mornye_js_create`]; `hook` and `args_json` must be
/// null or valid NUL-terminated UTF-8 strings.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn mornye_js_invoke(
    handle: *mut MornyeHandle,
    hook: *const c_char,
    args_json: *const c_char,
) -> *mut c_char {
    let Some(handle) = (unsafe { handle.as_ref() }) else {
        return into_c(error_envelope("null engine handle"));
    };
    let hook = unsafe { cstr(hook) }.unwrap_or_default();
    let args_json = unsafe { cstr(args_json) }.unwrap_or_else(|| "[]".to_owned());
    match handle.engine.invoke(&hook, &args_json) {
        Ok(result) => into_c(result),
        Err(error) => into_c(error_envelope(error.message())),
    }
}

/// Whether the loaded script registered an extension object.
///
/// # Safety
/// `handle` must come from [`mornye_js_create`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn mornye_js_has_extension(handle: *mut MornyeHandle) -> bool {
    unsafe { handle.as_ref() }.is_some_and(|handle| handle.engine.has_extension())
}

/// Signals cancellation to `utils.isDownloadCancelled()`.
///
/// # Safety
/// `handle` must come from [`mornye_js_create`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn mornye_js_set_cancelled(handle: *mut MornyeHandle, cancelled: bool) {
    if let Some(handle) = unsafe { handle.as_ref() } {
        handle.engine.set_cancelled(cancelled);
    }
}

/// Returns captured host logs as a JSON array of `{level, message}` objects.
///
/// The returned string is owned by the caller and must be freed with
/// [`mornye_js_free_string`].
///
/// # Safety
/// `handle` must come from [`mornye_js_create`].
#[unsafe(no_mangle)]
pub unsafe extern "C" fn mornye_js_logs(handle: *mut MornyeHandle) -> *mut c_char {
    let Some(handle) = (unsafe { handle.as_ref() }) else {
        return into_c("[]".to_owned());
    };
    let logs = handle
        .engine
        .logs()
        .into_iter()
        .map(|entry| json!({ "level": entry.level, "message": entry.message }))
        .collect::<Vec<Value>>();
    into_c(Value::Array(logs).to_string())
}

/// Frees a string returned by this library.
///
/// # Safety
/// `value` must be null or a pointer previously returned by this library.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn mornye_js_free_string(value: *mut c_char) {
    if value.is_null() {
        return;
    }
    drop(unsafe { CString::from_raw(value) });
}

/// Destroys an engine handle.
///
/// # Safety
/// `handle` must come from [`mornye_js_create`] and must not be used afterwards.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn mornye_js_destroy(handle: *mut MornyeHandle) {
    if handle.is_null() {
        return;
    }
    drop(unsafe { Box::from_raw(handle) });
}

unsafe fn parse_domains(ptr: *const c_char) -> Vec<String> {
    unsafe { cstr(ptr) }
        .and_then(|raw| serde_json::from_str::<Vec<String>>(&raw).ok())
        .unwrap_or_default()
}

unsafe fn cstr(ptr: *const c_char) -> Option<String> {
    if ptr.is_null() {
        return None;
    }
    unsafe { CStr::from_ptr(ptr) }
        .to_str()
        .ok()
        .map(str::to_owned)
}

fn into_c(value: String) -> *mut c_char {
    let sanitized = value.replace('\0', "");
    CString::new(sanitized)
        .map(CString::into_raw)
        .unwrap_or(ptr::null_mut())
}

fn error_envelope(message: &str) -> String {
    json!({ "__ffi_error": message }).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::ffi::CStr;

    fn cstr_to_string(ptr: *mut c_char) -> String {
        unsafe { CStr::from_ptr(ptr).to_string_lossy().into_owned() }
    }

    #[test]
    fn abi_version_is_one() {
        assert_eq!(mornye_js_abi_version(), 1);
    }

    #[test]
    fn create_load_invoke_destroy_round_trip() {
        let domains = CString::new(r#"["example.com","localhost"]"#).unwrap();
        let handle = unsafe {
            mornye_js_create(domains.as_ptr())
        };
        assert!(!handle.is_null());

        let script = CString::new("1 + 1;").unwrap();
        let error = unsafe {
            mornye_js_load(handle, script.as_ptr())
        };
        if !error.is_null() {
            let msg = cstr_to_string(error);
            unsafe { mornye_js_free_string(error); }
            panic!("load failed: {msg}");
        }
        assert!(error.is_null(), "load should succeed");

        assert!(!unsafe { mornye_js_has_extension(handle) });

        // Missing hook returns an error envelope.
        let missing = unsafe {
            mornye_js_invoke(
                handle,
                c"nope".as_ptr(),
                c"[]".as_ptr(),
            )
        };
        assert!(!missing.is_null());
        let missing_json = cstr_to_string(missing);
        let missing_value: serde_json::Value =
            serde_json::from_str(&missing_json).unwrap();
        assert!(missing_value.get("__ffi_error").is_some());
        unsafe { mornye_js_free_string(missing); }

        unsafe { mornye_js_destroy(handle); }
    }

    #[test]
    fn create_with_null_domains_succeeds() {
        let handle = unsafe { mornye_js_create(ptr::null()) };
        assert!(!handle.is_null());
        unsafe { mornye_js_destroy(handle); }
    }

    #[test]
    fn load_with_null_script_returns_error() {
        let handle = unsafe {
            mornye_js_create(c"[]".as_ptr())
        };
        assert!(!handle.is_null());
        let error = unsafe { mornye_js_load(handle, ptr::null()) };
        assert!(!error.is_null());
        let msg = cstr_to_string(error);
        assert!(msg.contains("missing script"));
        unsafe { mornye_js_free_string(error); }
        unsafe { mornye_js_destroy(handle); }
    }
}
