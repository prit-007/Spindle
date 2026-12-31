//! Sandboxed QuickJS runtime for Mornye-compatible source-plugin extensions.
//!
//! The engine installs the synchronous host surface Mornye extensions expect
//! (`registerExtension`, `utils`, `log`, `http`, `file`, `session`, `fetch`,
//! `URL`) before evaluating a plugin script, then lets the embedder invoke
//! extension hooks with JSON arguments/results.
//!
//! Network/file/session access flows through [`HostTransport`], which keeps the
//! runtime free of platform assumptions and lets the Flutter/FFI layer supply
//! the real, policy-checked implementation.

use std::cell::{Cell, RefCell};
use std::collections::hash_map::DefaultHasher;
use std::fmt;
use std::hash::{Hash, Hasher};
use std::rc::Rc;

pub mod capi;
mod host;
mod transport;

pub use capi::MornyeHandle;
pub use host::{HostTransport, LogEntry, UnavailableTransport};
pub use transport::HttpTransport;

use host::HostState;
use rquickjs::{Context, Function, Runtime};

const PRELUDE_JS: &str = include_str!("prelude.js");

const INVOKE_JS: &str = r#"
(function () {
  try {
    var extension = globalThis.__mornye_extension;
    if (!extension) {
      return JSON.stringify({ __engine_error: "no extension registered" });
    }
    var hook = globalThis.__mornye_hook;
    var fn = extension[hook];
    if (typeof fn !== "function") {
      return JSON.stringify({ __engine_error: "extension has no hook: " + hook });
    }
    var args;
    try {
      args = JSON.parse(globalThis.__mornye_args || "[]");
    } catch (error) {
      args = [];
    }
    var result = fn.apply(extension, args);
    return JSON.stringify({ __engine_result: result === undefined ? null : result });
  } catch (error) {
    return JSON.stringify({
      __engine_error: (error && error.message) ? String(error.message) : String(error),
    });
  }
})()
"#;

/// Error raised while creating the engine, evaluating a script, or invoking a
/// hook. `message` carries the JavaScript exception message when available.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EngineError {
    message: String,
}

impl EngineError {
    fn new(message: impl Into<String>) -> Self {
        Self {
            message: message.into(),
        }
    }

    pub fn message(&self) -> &str {
        &self.message
    }
}

impl fmt::Display for EngineError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.message)
    }
}

impl std::error::Error for EngineError {}

/// A QuickJS runtime with the Mornye host surface pre-installed.
pub struct MornyeJsEngine {
    _runtime: Runtime,
    context: Context,
    host: Rc<RefCell<HostState>>,
    loaded_script_hash: Cell<Option<u64>>,
}

impl MornyeJsEngine {
    /// Creates an engine whose host calls are served by `transport`.
    pub fn new(transport: Box<dyn HostTransport>) -> Result<Self, EngineError> {
        let runtime = Runtime::new().map_err(js_err)?;
        runtime.set_memory_limit(64 * 1024 * 1024);
        // Dart isolates may migrate across OS worker threads between FFI calls,
        // so QuickJS's thread-local stack-top pointer check must be disabled.
        runtime.set_max_stack_size(0);
        let context = Context::full(&runtime).map_err(js_err)?;
        let host = Rc::new(RefCell::new(HostState::new(transport)));

        {
            let host = host.clone();
            context
                .with(|ctx| -> rquickjs::Result<()> {
                    let native = Function::new(
                        ctx.clone(),
                        move |op: String, payload: String| -> String {
                            match host.try_borrow_mut() {
                                Ok(mut state) => state.dispatch(&op, &payload),
                                Err(_) => {
                                    "{\"error\":\"host bridge re-entered\"}".to_owned()
                                }
                            }
                        },
                    )?;
                    ctx.globals().set("__mornye_native", native)?;
                    ctx.eval::<(), _>(PRELUDE_JS)?;
                    Ok(())
                })
                .map_err(js_err)?;
        }

        Ok(Self {
            _runtime: runtime,
            context,
            host,
            loaded_script_hash: Cell::new(None),
        })
    }

    /// Evaluates an extension script. The script is expected to call the global
    /// `registerExtension({...})` exactly once.
    ///
    /// Identical scripts are cached by content hash so repeated `load` calls
    /// skip re-parsing/evaluating the script.
    pub fn load(&self, script: &str) -> Result<(), EngineError> {
        let mut hasher = DefaultHasher::new();
        script.hash(&mut hasher);
        let script_hash = hasher.finish();
        if self.loaded_script_hash.get() == Some(script_hash) && self.has_extension() {
            return Ok(());
        }

        let wrapped = format!(
            "(function () {{\n  try {{\n{script}\n  }} catch (error) {{\n    globalThis.__mornye_load_error = String((error && error.message) || error);\n    return;\n  }}\n  globalThis.__mornye_load_error = null;\n}})()"
        );

        self.context
            .with(|ctx| -> rquickjs::Result<()> {
                ctx.eval::<(), _>(wrapped.as_str())?;
                Ok(())
            })
            .map_err(js_err)?;

        let load_error = self
            .context
            .with(|ctx| ctx.globals().get::<_, Option<String>>("__mornye_load_error").ok())
            .flatten();

        match load_error {
            Some(message) => Err(EngineError::new(message)),
            None => {
                self.loaded_script_hash.set(Some(script_hash));
                Ok(())
            }
        }
    }

    /// Calls `extension[hook](...args)` where `args_json` is a JSON array, and
    /// returns the JSON-serialized result.
    pub fn invoke(&self, hook: &str, args_json: &str) -> Result<String, EngineError> {
        let output: String = self
            .context
            .with(|ctx| -> rquickjs::Result<String> {
                ctx.globals().set("__mornye_hook", hook.to_owned())?;
                ctx.globals().set("__mornye_args", args_json.to_owned())?;
                ctx.eval(INVOKE_JS)
            })
            .map_err(js_err)?;

        let envelope: serde_json::Value = serde_json::from_str(&output)
            .map_err(|error| EngineError::new(format!("invalid invoke envelope: {error}")))?;

        if let Some(message) = envelope.get("__engine_error").and_then(|value| value.as_str()) {
            return Err(EngineError::new(message));
        }

        let result = envelope
            .get("__engine_result")
            .cloned()
            .unwrap_or(serde_json::Value::Null);
        serde_json::to_string(&result).map_err(|error| EngineError::new(error.to_string()))
    }

    /// Whether the currently loaded script registered an extension object.
    pub fn has_extension(&self) -> bool {
        self.context.with(|ctx| {
            matches!(
                ctx.globals()
                    .get::<_, Option<rquickjs::Object>>("__mornye_extension"),
                Ok(Some(_))
            )
        })
    }

    /// Host log records captured so far, in call order.
    pub fn logs(&self) -> Vec<LogEntry> {
        self.host
            .try_borrow()
            .map(|state| state.logs().to_vec())
            .unwrap_or_default()
    }

    /// Signals cancellation to `utils.isDownloadCancelled()`.
    pub fn set_cancelled(&self, cancelled: bool) {
        if let Ok(mut state) = self.host.try_borrow_mut() {
            state.set_cancelled(cancelled);
        }
    }
}

fn js_err(error: rquickjs::Error) -> EngineError {
    EngineError::new(format!("quickjs: {error}"))
}
