// Synthetic Mornye-style extension used by engine tests. It exercises the same
// host surface real extensions use (registerExtension, log, utils, URL, fetch,
// http, session) without vendoring any third-party plugin code.
registerExtension({
  initialize: function (config) {
    this.settings = (config && config.settings) || {};
    log.info("init", "sample");
    return true;
  },
  hash: function (text) {
    return utils.sha256(text);
  },
  parseUrl: function (raw) {
    var url = new URL(raw);
    return {
      host: url.hostname,
      path: url.pathname,
      asin: url.searchParams.get("asin"),
      protocol: url.protocol,
    };
  },
  fetchJson: function (url) {
    var response = fetch(url, {
      method: "GET",
      headers: { Accept: "application/json" },
    });
    return { ok: response.ok, status: response.status, data: response.json() };
  },
  httpLookup: function (url) {
    var response = http.get(url, { Accept: "application/json" });
    return { statusCode: response.statusCode, body: response.body };
  },
  stream: function (id) {
    return session.signedFetch("POST", "/dl", { id: id }, {});
  },
});
