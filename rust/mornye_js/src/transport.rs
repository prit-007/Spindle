//! Blocking, domain-allowlisted HTTP transport for Mornye extensions.
//!
//! Mornye extensions call `fetch`, `http.get/post` and `file.download`
//! synchronously, so the transport performs blocking I/O on the engine's
//! background thread. The allowlist mirrors [`SandboxHttpBridge`] on the Dart
//! side: a host must either equal an allowed domain or be a subdomain of one.
//!
//! [`SandboxHttpBridge`]: ../../plugin_host/sandbox_http_bridge/struct.SandboxHttpBridge.html

use std::collections::{BTreeMap, HashMap, HashSet};
use std::fs;
use std::path::{Component, Path, PathBuf};
use std::time::Duration;

use serde_json::{Value, json};

use crate::host::{HostTransport, error};

/// Minimal host-side cookie jar: host -> (name -> value).
///
/// Session cookies captured from `Set-Cookie` responses are replayed as a
/// `Cookie` header on subsequent requests to the same host. `clear()` resets
/// all session state so plugin logout (via the `clear_cookies` host op)
/// starts a fresh session.
#[derive(Default)]
pub(crate) struct CookieJar {
    entries: HashMap<String, BTreeMap<String, String>>,
}

impl CookieJar {
    /// Capture `name=value` pairs from a JSON response-header map.
    ///
    /// Each `Set-Cookie` value is parsed up to the first `;` attribute
    /// separator; malformed pairs are ignored.
    pub(crate) fn store_from_headers(&mut self, host: &str, headers: &Value) {
        let Some(map) = headers.as_object() else {
            return;
        };
        for (name, value) in map {
            if !name.eq_ignore_ascii_case("set-cookie") {
                continue;
            }
            let Some(raw) = value.as_str() else {
                continue;
            };
            let Some(pair) = raw.split(';').next() else {
                continue;
            };
            let pair = pair.trim();
            let Some((cookie_name, cookie_value)) = pair.split_once('=') else {
                continue;
            };
            let cookie_name = cookie_name.trim();
            if cookie_name.is_empty() {
                continue;
            }
            self.entries
                .entry(host.to_ascii_lowercase())
                .or_default()
                .insert(cookie_name.to_owned(), cookie_value.trim().to_owned());
        }
    }

    /// Render the `Cookie` header value for [host], if any cookies are held.
    pub(crate) fn cookie_header(&self, host: &str) -> Option<String> {
        let cookies = self.entries.get(&host.to_ascii_lowercase())?;
        if cookies.is_empty() {
            return None;
        }
        let rendered = cookies
            .iter()
            .map(|(name, value)| format!("{name}={value}"))
            .collect::<Vec<_>>()
            .join("; ");
        if rendered.is_empty() {
            None
        } else {
            Some(rendered)
        }
    }

    /// Drop every stored cookie (plugin logout).
    pub(crate) fn clear(&mut self) {
        self.entries.clear();
    }
}

/// Blocking HTTP transport with a per-manifest domain allowlist.
pub struct HttpTransport {
    agent: ureq::Agent,
    allowed: HashSet<String>,
    user_agent: String,
    jar: CookieJar,
}

impl HttpTransport {
    /// Creates a transport restricted to `allowed_domains`.
    pub fn new(
        allowed_domains: impl IntoIterator<Item = String>,
        user_agent: impl Into<String>,
    ) -> Self {
        let config = ureq::Agent::config_builder()
            .timeout_global(Some(Duration::from_secs(30)))
            .http_status_as_error(false)
            .build();
        Self {
            agent: ureq::Agent::new_with_config(config),
            allowed: allowed_domains
                .into_iter()
                .map(|domain| domain.trim().to_ascii_lowercase())
                .filter(|domain| !domain.is_empty())
                .collect(),
            user_agent: user_agent.into(),
            jar: CookieJar::default(),
        }
    }

    fn ensure_allowed(&self, url: &str) -> Result<(), Value> {
        let host = host_of(url)
            .ok_or_else(|| error(&format!("invalid URL: {url}")))?
            .to_ascii_lowercase();
        let allowed = self.allowed.iter().any(|domain| {
            host == *domain || host.ends_with(&format!(".{domain}"))
        });
        if allowed {
            Ok(())
        } else {
            Err(error(&format!("blocked undeclared host: {host}")))
        }
    }

    fn request(
        &mut self,
        request: &Value,
    ) -> Result<(u16, String, Value, String), Value> {
        let url = request
            .get("url")
            .and_then(Value::as_str)
            .ok_or_else(|| error("missing url"))?;
        self.ensure_allowed(url)?;
        let host = host_of(url).unwrap_or_default().to_ascii_lowercase();

        let method = request
            .get("method")
            .and_then(Value::as_str)
            .unwrap_or("GET")
            .to_ascii_uppercase();
        let headers = request.get("headers").cloned().unwrap_or(Value::Null);
        let body = request.get("body").and_then(Value::as_str).unwrap_or("");

        let response = match method.as_str() {
            "POST" => {
                with_session_cookies(self, &headers, &host, self.agent.post(url)).send(body)
            }
            "PUT" => {
                with_session_cookies(self, &headers, &host, self.agent.put(url)).send(body)
            }
            "PATCH" => {
                with_session_cookies(self, &headers, &host, self.agent.patch(url))
                    .send(body)
            }
            "DELETE" => {
                with_session_cookies(self, &headers, &host, self.agent.delete(url)).call()
            }
            "HEAD" => {
                with_session_cookies(self, &headers, &host, self.agent.head(url)).call()
            }
            _ => with_session_cookies(self, &headers, &host, self.agent.get(url)).call(),
        };

        let response = match response {
            Ok(response) => response,
            Err(cause) => return Err(error(&format!("request failed: {cause}"))),
        };

        let status = response.status().as_u16();
        let status_text = response
            .status()
            .canonical_reason()
            .unwrap_or_default()
            .to_owned();
        self.jar
            .store_from_headers(&host, &header_json(response.headers()));
        let headers = header_json(response.headers());
        let body = match response.into_body().read_to_string() {
            Ok(body) => body,
            Err(cause) => return Err(error(&format!("read body failed: {cause}"))),
        };
        Ok((status, status_text, headers, body))
    }

    fn with_headers<T>(
        &self,
        mut builder: ureq::RequestBuilder<T>,
        headers: &Value,
    ) -> ureq::RequestBuilder<T> {
        builder = builder.header("User-Agent", &self.user_agent);
        if let Some(map) = headers.as_object() {
            for (name, value) in map {
                if let Some(value) = value.as_str() {
                    builder = builder.header(name, value);
                }
            }
        }
        builder
    }
}

/// Applies plugin headers plus the transport's stored session cookies.
///
/// Generic over the ureq builder state (`WithBody` vs `WithoutBody`) so every
/// HTTP method shares one cookie-replay path. Plugin-supplied `Cookie`
/// headers always win over the jar.
fn with_session_cookies<T>(
    transport: &HttpTransport,
    headers: &Value,
    host: &str,
    builder: ureq::RequestBuilder<T>,
) -> ureq::RequestBuilder<T> {
    let builder = transport.with_headers(builder, headers);
    if headers.get("cookie").is_none()
        && headers.get("Cookie").is_none()
        && let Some(cookie) = transport.jar.cookie_header(host)
    {
        return builder.header("Cookie", cookie);
    }
    builder
}

impl HostTransport for HttpTransport {
    fn fetch(&mut self, request: Value) -> Value {
        match self.request(&request) {
            Ok((status, status_text, headers, body)) => json!({
                "status": status,
                "statusText": status_text,
                "headers": headers,
                "body": body,
            }),
            Err(error) => error,
        }
    }

    fn http(&mut self, request: Value) -> Value {
        match self.request(&request) {
            Ok((status, _status_text, headers, body)) => json!({
                "statusCode": status,
                "headers": headers,
                "body": body,
            }),
            Err(error) => error,
        }
    }

    fn download(&mut self, request: Value) -> Value {
        let raw_path = match request.get("path").and_then(Value::as_str) {
            Some(path) => path,
            None => return error("missing download path"),
        };
        let path = match safe_download_path(raw_path) {
            Ok(path) => path,
            Err(error) => return error,
        };
        let url = request
            .get("url")
            .and_then(Value::as_str)
            .unwrap_or_default();
        if let Err(error) = self.ensure_allowed(url) {
            return error;
        }
        let headers = request.get("headers").cloned().unwrap_or(Value::Null);
        let host = host_of(url).unwrap_or_default().to_ascii_lowercase();
        let mut builder = self.with_headers(self.agent.get(url), &headers);
        if headers.get("cookie").is_none()
            && headers.get("Cookie").is_none()
            && let Some(cookie) = self.jar.cookie_header(&host)
        {
            builder = builder.header("Cookie", cookie);
        }
        let response = match builder.call() {
            Ok(response) => response,
            Err(cause) => return error(&format!("download failed: {cause}")),
        };
        let status = response.status().as_u16();
        self.jar
            .store_from_headers(&host, &header_json(response.headers()));
        if status >= 400 {
            return error(&format!("HTTP {status} while downloading"));
        }
        let bytes = match response.into_body().read_to_vec() {
            Ok(bytes) => bytes,
            Err(cause) => return error(&format!("read download failed: {cause}")),
        };
        if let Some(parent) = path.parent()
            && let Err(cause) = fs::create_dir_all(parent)
        {
            return error(&format!("create download directory failed: {cause}"));
        }
        if let Err(cause) = fs::write(&path, &bytes) {
            return error(&format!("write download failed: {cause}"));
        }
        json!({
            "totalBytes": bytes.len(),
            "path": path.to_string_lossy(),
        })
    }

    fn clear_cookies(&mut self) {
        // Plugin logout: drop every stored session cookie so subsequent
        // requests start a fresh session.
        self.jar.clear();
    }
}

fn header_json(headers: &ureq::http::HeaderMap) -> Value {
    let mut map = serde_json::Map::new();
    for (name, value) in headers {
        let rendered = value.to_str().unwrap_or_default().to_owned();
        map.insert(name.as_str().to_owned(), Value::String(rendered));
    }
    Value::Object(map)
}

/// Extracts the host component without pulling in a URL parser.
fn host_of(raw: &str) -> Option<&str> {
    let rest = raw.split_once("://")?.1;
    let end = rest.find(['/', '?', '#']).unwrap_or(rest.len());
    let authority = &rest[..end];
    if authority.is_empty() {
        return None;
    }
    let host_port = authority.rsplit_once('@').map_or(authority, |(_, host)| host);
    if host_port.starts_with('[') {
        return host_port.find(']').map(|index| &host_port[..=index]);
    }
    Some(host_port.split(':').next().unwrap_or(host_port))
}

fn safe_download_path(raw: &str) -> Result<PathBuf, Value> {
    let path = Path::new(raw);
    if !path.is_absolute() {
        return Err(error("download path must be absolute"));
    }
    if path
        .components()
        .any(|component| matches!(component, Component::ParentDir))
    {
        return Err(error("download path may not contain '..'"));
    }
    Ok(path.to_path_buf())
}

#[cfg(test)]
mod tests {
    use super::{CookieJar, host_of, safe_download_path};
    use serde_json::json;

    #[test]
    fn extracts_hosts() {
        assert_eq!(host_of("https://music.amazon.com/x?y=1"), Some("music.amazon.com"));
        assert_eq!(host_of("https://user:pass@example.com:443/a"), Some("example.com"));
        assert_eq!(host_of("http://[::1]:8080/a"), Some("[::1]"));
        assert_eq!(host_of("not-a-url"), None);
    }

    #[test]
    fn rejects_traversal_paths() {
        assert!(safe_download_path("relative.mp3").is_err());
        assert!(safe_download_path("/tmp/../etc/passwd").is_err());
        assert!(safe_download_path("/tmp/song.mp3").is_ok());
    }

    #[test]
    fn cookie_jar_stores_host_scoped_cookies_from_set_cookie_headers() {
        let mut jar = CookieJar::default();
        jar.store_from_headers(
            "example.com",
            &json!({"Set-Cookie": "sid=abc; Path=/; HttpOnly"}),
        );
        assert_eq!(jar.cookie_header("example.com").as_deref(), Some("sid=abc"));
        assert_eq!(jar.cookie_header("other.com"), None);
    }

    #[test]
    fn cookie_jar_merges_cookies_per_host() {
        let mut jar = CookieJar::default();
        jar.store_from_headers("example.com", &json!({"Set-Cookie": "a=1"}));
        jar.store_from_headers("example.com", &json!({"Set-Cookie": "b=2"}));
        assert_eq!(jar.cookie_header("example.com").as_deref(), Some("a=1; b=2"));
    }

    #[test]
    fn cookie_jar_clear_resets_session_state() {
        let mut jar = CookieJar::default();
        jar.store_from_headers("example.com", &json!({"Set-Cookie": "sid=abc"}));
        jar.clear();
        assert_eq!(jar.cookie_header("example.com"), None);
    }
}
