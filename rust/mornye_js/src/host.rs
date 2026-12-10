use serde_json::{Value, json};
use sha2::{Digest, Sha256};

/// Synchronous host callbacks exposed to a Mornye extension.
///
/// Every method is intentionally synchronous: Mornye extensions call `fetch`,
/// `http.get`, `file.download` and `session.signedFetch` without `await`, so a
/// method-channel/async bridge cannot be used here. The transport returns the
/// exact JSON shapes the extension expects.
pub trait HostTransport {
    fn fetch(&mut self, _request: Value) -> Value {
        error("fetch is not available")
    }

    fn http(&mut self, _request: Value) -> Value {
        error("http is not available")
    }

    fn download(&mut self, _request: Value) -> Value {
        error("file.download is not available")
    }

    fn clear_cookies(&mut self) {}

    /// Mornye's signed session HMAC secret lives in its hosted backend, so the
    /// default is a hard, explicit failure instead of silently unsigned calls.
    fn signed_fetch(&mut self, _request: Value) -> Value {
        error("signed session runtime is not available")
    }

    fn complete_grant(&mut self) -> Value {
        error("signed session runtime is not available")
    }
}

/// Transport used when the embedder has not wired real I/O yet.
#[derive(Default)]
pub struct UnavailableTransport;

impl HostTransport for UnavailableTransport {}

pub(crate) fn error(message: &str) -> Value {
    json!({ "error": message })
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LogEntry {
    pub level: String,
    pub message: String,
}

const DEFAULT_USER_AGENTS: &[&str] = &[
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/152.0.0.0 Safari/537.36",
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/152.0.0.0 Safari/537.36",
    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/152.0.0.0 Safari/537.36",
];

pub(crate) struct HostState {
    transport: Box<dyn HostTransport>,
    logs: Vec<LogEntry>,
    resolution_remaining_ms: i64,
    cancelled: bool,
    app_user_agent: String,
    user_agent_index: usize,
}

impl HostState {
    pub(crate) fn new(transport: Box<dyn HostTransport>) -> Self {
        Self {
            transport,
            logs: Vec::new(),
            resolution_remaining_ms: 600_000,
            cancelled: false,
            app_user_agent: "SpotiFLAC-Mobile".to_owned(),
            user_agent_index: 0,
        }
    }

    pub(crate) fn logs(&self) -> &[LogEntry] {
        &self.logs
    }

    pub(crate) fn set_cancelled(&mut self, cancelled: bool) {
        self.cancelled = cancelled;
    }

    pub(crate) fn dispatch(&mut self, op: &str, payload: &str) -> String {
        let request: Value = serde_json::from_str(payload).unwrap_or(Value::Null);
        let value = match op {
            "log" => {
                self.push_log(&request);
                Value::Null
            }
            "sha256" => Value::String(sha256_hex(&string_field(&request, "text"))),
            "sleep" => {
                let ms = request.get("ms").and_then(Value::as_i64).unwrap_or(0);
                if ms > 0 {
                    std::thread::sleep(std::time::Duration::from_millis(ms as u64));
                }
                Value::Bool(true)
            }
            "random_user_agent" => Value::String(self.next_user_agent()),
            "app_user_agent" => Value::String(self.app_user_agent.clone()),
            "resolution_remaining_ms" => json!(self.resolution_remaining_ms),
            "is_cancelled" => Value::Bool(self.cancelled),
            "clear_cookies" => {
                self.transport.clear_cookies();
                Value::Bool(true)
            }
            "fetch" => self.transport.fetch(request),
            "http_get" => self.transport.http(with_method(request, "GET")),
            "http_post" => self.transport.http(with_method(request, "POST")),
            "file_download" => self.transport.download(request),
            "signed_fetch" => self.transport.signed_fetch(request),
            "complete_grant" => self.transport.complete_grant(),
            other => error(&format!("unknown host op: {other}")),
        };
        serde_json::to_string(&value).unwrap_or_else(|_| "null".to_owned())
    }

    fn push_log(&mut self, request: &Value) {
        let level = string_field(request, "level");
        let message = request
            .get("args")
            .and_then(Value::as_array)
            .map(|args| {
                args.iter()
                    .map(|arg| match arg {
                        Value::String(text) => text.clone(),
                        other => other.to_string(),
                    })
                    .collect::<Vec<_>>()
                    .join(" ")
            })
            .unwrap_or_default();
        self.logs.push(LogEntry { level, message });
    }

    fn next_user_agent(&mut self) -> String {
        let agent = DEFAULT_USER_AGENTS[self.user_agent_index % DEFAULT_USER_AGENTS.len()];
        self.user_agent_index = self.user_agent_index.wrapping_add(1);
        agent.to_owned()
    }
}

fn with_method(mut request: Value, method: &str) -> Value {
    if let Value::Object(map) = &mut request {
        map.insert("method".to_owned(), Value::String(method.to_owned()));
    }
    request
}

fn string_field(request: &Value, key: &str) -> String {
    request
        .get(key)
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_owned()
}

fn sha256_hex(text: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(text.as_bytes());
    format!("{:x}", hasher.finalize())
}
