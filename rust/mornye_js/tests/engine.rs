use std::env;
use std::fs;

use mornye_js::{HostTransport, MornyeJsEngine, UnavailableTransport};
use serde_json::{Value, json};

const SAMPLE_EXTENSION: &str = include_str!("fixtures/sample_extension.js");

struct MockTransport;

impl HostTransport for MockTransport {
    fn fetch(&mut self, request: Value) -> Value {
        let url = request.get("url").and_then(Value::as_str).unwrap_or_default();
        if url.contains("config.json") {
            json!({
                "status": 200,
                "headers": { "content-type": "application/json" },
                "body": "{\"deviceId\":\"dev-1\",\"version\":\"9.9\"}",
            })
        } else {
            json!({ "status": 404, "headers": {}, "body": "" })
        }
    }

    fn http(&mut self, request: Value) -> Value {
        let method = request
            .get("method")
            .and_then(Value::as_str)
            .unwrap_or_default();
        json!({
            "statusCode": 200,
            "headers": {},
            "body": json!({ "method": method, "ok": true }).to_string(),
        })
    }
}

fn sample_engine() -> MornyeJsEngine {
    let engine = MornyeJsEngine::new(Box::new(MockTransport)).unwrap();
    engine.load(SAMPLE_EXTENSION).unwrap();
    engine
}

#[test]
fn registers_and_invokes_a_hook() {
    let engine = MornyeJsEngine::new(Box::new(UnavailableTransport)).unwrap();
    engine
        .load("registerExtension({ ping: function (value) { return { ok: true, got: value }; } });")
        .unwrap();

    assert!(engine.has_extension());
    let pong: Value = serde_json::from_str(&engine.invoke("ping", "[42]").unwrap()).unwrap();
    assert_eq!(pong, json!({ "ok": true, "got": 42 }));
}

#[test]
fn reports_load_and_missing_hook_errors() {
    let engine = MornyeJsEngine::new(Box::new(UnavailableTransport)).unwrap();

    let load_error = engine.load("throw new Error('boom at load');").unwrap_err();
    assert!(load_error.message().contains("boom at load"));

    assert!(!engine.has_extension());
    let missing = engine.invoke("anything", "[]").unwrap_err();
    assert!(missing.message().contains("no extension registered"));

    engine.load("registerExtension({ known: function () { return 1; } });").unwrap();
    let hook_error = engine.invoke("unknown", "[]").unwrap_err();
    assert!(hook_error.message().contains("has no hook: unknown"));
}

#[test]
fn sample_extension_uses_host_api() {
    let engine = sample_engine();

    assert_eq!(engine.invoke("initialize", "[{\"settings\":{}}]").unwrap(), "true");

    assert_eq!(
        engine.invoke("hash", "[\"abc\"]").unwrap(),
        "\"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\""
    );

    let parsed: Value = serde_json::from_str(
        &engine
            .invoke(
                "parseUrl",
                "[\"https://music.amazon.com/tracks/B012345678?asin=B012345678\"]",
            )
            .unwrap(),
    )
    .unwrap();
    assert_eq!(
        parsed,
        json!({
            "host": "music.amazon.com",
            "path": "/tracks/B012345678",
            "asin": "B012345678",
            "protocol": "https:",
        })
    );

    let fetched: Value =
        serde_json::from_str(&engine.invoke("fetchJson", "[\"https://x/config.json\"]").unwrap())
            .unwrap();
    assert_eq!(fetched["ok"], json!(true));
    assert_eq!(fetched["status"], json!(200));
    assert_eq!(fetched["data"]["deviceId"], json!("dev-1"));

    let via_http: Value =
        serde_json::from_str(&engine.invoke("httpLookup", "[\"https://x/api\"]").unwrap()).unwrap();
    assert_eq!(via_http["statusCode"], json!(200));
    assert_eq!(via_http["body"], json!("{\"method\":\"GET\",\"ok\":true}"));

    assert!(engine.logs().iter().any(|entry| entry.message.contains("init")));
}

#[test]
fn signed_session_is_an_explicit_failure() {
    let engine = sample_engine();
    let result: Value = serde_json::from_str(&engine.invoke("stream", "[\"track-1\"]").unwrap())
        .expect("signed session result is JSON");
    assert_eq!(
        result["error"],
        json!("signed session runtime is not available")
    );
}

#[test]
fn cancellation_flag_is_observable() {
    let engine = MornyeJsEngine::new(Box::new(UnavailableTransport)).unwrap();
    engine
        .load("registerExtension({ cancelled: function () { return utils.isDownloadCancelled(); } });")
        .unwrap();

    assert_eq!(engine.invoke("cancelled", "[]").unwrap(), "false");
    engine.set_cancelled(true);
    assert_eq!(engine.invoke("cancelled", "[]").unwrap(), "true");
}

/// Runs a real Mornye extension when `MORNYE_EXT_JS` points at its `index.js`.
/// No third-party plugin code is vendored into the repository.
#[test]
fn real_extension_if_configured() {
    let Ok(path) = env::var("MORNYE_EXT_JS") else {
        return;
    };
    let script = fs::read_to_string(&path).expect("read MORNYE_EXT_JS");

    let engine = MornyeJsEngine::new(Box::new(MockTransport)).unwrap();
    engine.load(&script).expect("load real extension");
    assert!(engine.has_extension(), "extension registered");
    assert_eq!(
        engine.invoke("initialize", "[{\"settings\":{}}]").unwrap(),
        "true"
    );
    assert_eq!(
        engine
            .invoke("validateTrackForDownload", "[\"B012345678\"]")
            .unwrap(),
        "true"
    );
    assert_eq!(engine.invoke("getDownloadUrl", "[]").unwrap(), "null");
}
