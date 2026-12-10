// Host surface for Mornye-compatible extensions, installed before the plugin
// script runs. Every call funnels through the single synchronous native bridge
// `__mornye_native` so the Rust boundary only marshals JSON strings.
(function () {
  function call(op, payload) {
    var raw = __mornye_native(op, JSON.stringify(payload || {}));
    try {
      return JSON.parse(raw);
    } catch (error) {
      throw new Error("host bridge error: " + raw);
    }
  }

  globalThis.registerExtension = function (extension) {
    globalThis.__mornye_extension = extension;
  };

  globalThis.utils = {
    isDownloadCancelled: function () {
      return !!call("is_cancelled", {});
    },
    getResolutionRemainingMs: function () {
      return Number(call("resolution_remaining_ms", {}));
    },
    sleep: function (ms) {
      call("sleep", { ms: Number(ms) || 0 });
      return true;
    },
    randomUserAgent: function () {
      return String(call("random_user_agent", {}));
    },
    appUserAgent: function () {
      return String(call("app_user_agent", {}));
    },
    sha256: function (text) {
      return String(call("sha256", { text: text == null ? "" : text }));
    },
  };

  function logger(level) {
    return function () {
      var args = Array.prototype.slice.call(arguments).map(function (value) {
        if (typeof value === "string") return value;
        try {
          return JSON.stringify(value);
        } catch (error) {
          return String(value);
        }
      });
      call("log", { level: level, args: args });
    };
  }

  globalThis.log = {
    info: logger("info"),
    warn: logger("warn"),
    error: logger("error"),
    debug: logger("debug"),
  };

  globalThis.http = {
    get: function (url, headers) {
      return call("http_get", { url: String(url), headers: headers || {} });
    },
    post: function (url, body, headers) {
      return call("http_post", {
        url: String(url),
        body: body == null ? null : String(body),
        headers: headers || {},
      });
    },
    clearCookies: function () {
      call("clear_cookies", {});
      return true;
    },
  };

  globalThis.file = {
    download: function (url, path, options) {
      options = options || {};
      var onProgress =
        typeof options.onProgress === "function" ? options.onProgress : null;
      if (onProgress) {
        try {
          onProgress(0, 0);
        } catch (error) {}
      }
      var result = call("file_download", {
        url: String(url),
        path: String(path),
        headers: options.headers || {},
      });
      if (onProgress) {
        var total = Number((result && result.totalBytes) || 0);
        try {
          onProgress(total, total);
        } catch (error) {}
      }
      return result;
    },
  };

  globalThis.session = {
    signedFetch: function (method, path, body, headers) {
      return call("signed_fetch", {
        method: String(method),
        path: String(path),
        body: body == null ? null : body,
        headers: headers || {},
      });
    },
    completeGrant: function () {
      return call("complete_grant", {});
    },
  };

  globalThis.fetch = function (url, options) {
    options = options || {};
    var response = call("fetch", {
      url: String(url),
      method: String(options.method || "GET").toUpperCase(),
      headers: options.headers || {},
      body: options.body == null ? null : String(options.body),
    });
    if (response && response.error) {
      throw new Error("fetch failed: " + response.error);
    }
    var status = Number((response && response.status) || 0);
    var body = response && response.body != null ? String(response.body) : "";
    return {
      ok: status >= 200 && status < 300,
      status: status,
      statusText: (response && response.statusText) || "",
      headers: (response && response.headers) || {},
      url: String(url),
      text: function () {
        return body;
      },
      json: function () {
        return JSON.parse(body || "null");
      },
    };
  };

  function MornyeURL(input) {
    if (!(this instanceof MornyeURL)) return new MornyeURL(input);
    var raw = String(input == null ? "" : input);
    var match = raw.match(
      /^([a-zA-Z][a-zA-Z0-9+.\-]*:)\/\/([^\/?#]*)([^?#]*)(\?[^#]*)?(#.*)?$/,
    );
    if (!match) {
      throw new Error("Invalid URL: " + raw);
    }
    this.protocol = match[1];
    this.host = match[2];
    this.hostname = String(match[2]).replace(/:\d+$/, "");
    this.pathname = match[3] || "/";
    this.search = match[4] || "";
    this.hash = match[5] || "";
    this.origin = this.protocol + "//" + this.host;
    this.href = raw;
    var self = this;
    this.searchParams = {
      get: function (key) {
        var pairs = self.search.replace(/^\?/, "").split("&");
        for (var i = 0; i < pairs.length; i++) {
          if (!pairs[i]) continue;
          var pair = pairs[i].split("=");
          if (decodeURIComponent(pair[0] || "") === key) {
            return decodeURIComponent((pair[1] || "").replace(/\+/g, " "));
          }
        }
        return null;
      },
      has: function (key) {
        return self.searchParams.get(key) !== null;
      },
    };
  }
  MornyeURL.prototype.toString = function () {
    return this.href;
  };
  globalThis.URL = MornyeURL;

  if (typeof globalThis.global === "undefined") {
    globalThis.global = globalThis;
  }
})();
