(function () {
  "use strict";

  // Injects lazy-loading "Run" / "Open in Playground" actions onto eligible Zynx code blocks.
  // Never downloads zynxc.wasm until the user clicks "Run".
  var enc = typeof TextEncoder === "function" ? new TextEncoder() : null;

  var NATIVE_IMPORT_RE = /import\s+"std\/(net\/net|sync\/thread|sys\/ffi|sys\/process|sync\/poll|io\/fs|io\/dir|math\/entropy)"/;
  var NATIVE_CALL_RE = /\b(TcpListener|UdpSocket|tcpConnectFd|tcpConnectTimeout|L2Socket|dl_open|openLib|openLibResult|ffi_call6|ffi_call_abi|ffi_call_abi_f64|run_cmd|run_capture|run_capture_clean|runProcessInto|write_file|append_file|remove_file|rename_file|mkdir|mkdir_all|rmdir|remove_dir_all|read_dir|chdir|linux_syscall6|spawnThread|thread_spawn)\s*\(/;

  function detectLang() {
    var p = window.location.pathname || "/";
    return p.indexOf("/en/") !== -1 || p.indexOf("/index.en") !== -1 ? "en" : "zh";
  }

  function resolvePlaygroundBase() {
    if (typeof window.ZYNX_PLAYGROUND_URL === "string" && window.ZYNX_PLAYGROUND_URL) {
      return window.ZYNX_PLAYGROUND_URL.replace(/\/?$/, "/");
    }
    var scripts = document.querySelectorAll('script[src*="zynx101-playground"]');
    if (scripts.length > 0) {
      try {
        var src = scripts[scripts.length - 1].getAttribute("src");
        var u = new URL(src, window.location.href);
        return u.href.replace(/\/assets\/zynx101-playground\.js(?:\?.*)?$/, "/playground/");
      } catch (e) {
        // Fallback to site-root /playground/
      }
    }
    return "/playground/";
  }

  function toBase64Url(bytes) {
    var bin = "";
    var chunk = 0x8000;
    for (var i = 0; i < bytes.length; i += chunk) {
      bin += String.fromCharCode.apply(null, bytes.subarray(i, i + chunk));
    }
    return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  }

  function encodeCode(source) {
    var raw = enc ? enc.encode(source) : new Uint8Array(0);
    var plain = toBase64Url(raw);
    if (typeof CompressionStream === "function" && raw.length >= 96) {
      try {
        var cs = new CompressionStream("deflate-raw");
        var writer = cs.writable.getWriter();
        writer.write(raw);
        writer.close();
        return new Response(cs.readable).arrayBuffer().then(function (buf) {
          var z = "z:" + toBase64Url(new Uint8Array(buf));
          return z.length < plain.length ? z : plain;
        }).catch(function () {
          return plain;
        });
      } catch (e) {
        return Promise.resolve(plain);
      }
    }
    return Promise.resolve(plain);
  }

  function classifyBlock(code, lang) {
    var zh = lang !== "en";
    if (code.indexOf("// no-compile") !== -1 || code.indexOf('import "./') !== -1) {
      return { runnable: false, reason: zh ? "仅本地 / 多文件" : "Local / multi-file" };
    }
    if (/^\s*\/\/\s*requires-pkg:/m.test(code)) {
      return { runnable: false, reason: zh ? "需离线 .zp 包" : "Requires .zp package" };
    }
    var expectErr = /^\s*\/\/\s*expect-error:\s*(\S+)/m.exec(code);
    if (code.indexOf("@asm") !== -1 && !(expectErr && expectErr[1] === "E0251")) {
      return { runnable: false, reason: zh ? "仅原生（@asm）" : "Native only (@asm)" };
    }
    if (code.indexOf("// native-only") !== -1) {
      return { runnable: false, reason: zh ? "仅原生目标" : "Native only" };
    }
    if (!expectErr && /\bgoto\b/.test(code)) {
      return { runnable: false, reason: zh ? "仅原生（goto）" : "Native only (goto)" };
    }
    if (!expectErr) {
      if (NATIVE_IMPORT_RE.test(code) || NATIVE_CALL_RE.test(code)) {
        return { runnable: false, reason: zh ? "需原生系统能力" : "Native runtime required" };
      }
      if (code.indexOf("fn main(") === -1) {
        return { runnable: false, skipBadge: true, reason: "" };
      }
    }
    return { runnable: true, isDiag: !!expectErr };
  }

  function findZynxBlocks() {
    var out = [];
    var seen = new Set();

    // MkDocs Material / pygments highlight containers (handles linenums_style: table cleanly)
    document.querySelectorAll(".highlight.language-zynx, div.language-zynx.highlight").forEach(function (box) {
      var codeEl = box.querySelector("td.code pre > code") || box.querySelector("pre > code");
      if (!codeEl || seen.has(box)) return;
      seen.add(box);
      out.push({ host: box, codeEl: codeEl });
    });

    // Plain Markdown / Highlight.js renderers
    document.querySelectorAll("pre > code.language-zynx").forEach(function (codeEl) {
      var pre = codeEl.parentElement;
      if (!pre) return;
      var wrap = pre.closest(".highlight.language-zynx, div.language-zynx.highlight");
      if (wrap && seen.has(wrap)) return;
      if (seen.has(pre)) return;
      seen.add(pre);
      out.push({ host: pre, codeEl: codeEl });
    });

    return out;
  }

  function decorateAll() {
    var lang = detectLang();
    var zh = lang !== "en";
    var base = resolvePlaygroundBase();

    findZynxBlocks().forEach(function (item) {
      var host = item.host;
      if (host.getAttribute("data-zynx-pg") === "1") return;
      host.setAttribute("data-zynx-pg", "1");

      var code = (item.codeEl.textContent || "").replace(/\r\n/g, "\n");
      var info = classifyBlock(code, lang);
      if (!info.runnable && info.skipBadge) return;

      var bar = document.createElement("div");
      bar.className = "zynx-pg-bar";

      if (!info.runnable) {
        var badge = document.createElement("span");
        badge.className = "zynx-pg-badge";
        badge.textContent = info.reason;
        bar.appendChild(badge);
        host.insertAdjacentElement("afterend", bar);
        return;
      }

      if (info.isDiag) {
        var dBadge = document.createElement("span");
        dBadge.className = "zynx-pg-badge is-diag";
        dBadge.textContent = zh ? "报错演示" : "Diagnostic demo";
        bar.appendChild(dBadge);
      }

      var runBtn = document.createElement("button");
      runBtn.type = "button";
      runBtn.className = "zynx-pg-btn is-primary";
      runBtn.textContent = zh ? "在线运行" : "Run";

      var openLink = document.createElement("a");
      openLink.className = "zynx-pg-btn";
      openLink.target = "_blank";
      openLink.rel = "noopener";
      openLink.href = base;
      openLink.textContent = zh ? "在游乐场打开" : "Open in Playground";

      // Precompute #code= asynchronously only when user interacts or hovers.
      var urlPromise = null;
      function getHash() {
        if (!urlPromise) {
          urlPromise = encodeCode(code).then(function (val) {
            return "#code=" + encodeURIComponent(val);
          });
        }
        return urlPromise;
      }

      openLink.addEventListener("pointerenter", function () {
        getHash().then(function (h) { openLink.href = base + h; });
      });
      openLink.addEventListener("click", function (ev) {
        if (openLink.href.indexOf("#code=") !== -1) return;
        ev.preventDefault();
        getHash().then(function (h) {
          openLink.href = base + h;
          window.open(openLink.href, "_blank", "noopener");
        });
      });

      var frameWrap = null;
      runBtn.addEventListener("click", function () {
        if (frameWrap) {
          frameWrap.remove();
          frameWrap = null;
          runBtn.textContent = zh ? "在线运行" : "Run";
          return;
        }
        runBtn.textContent = zh ? "收起运行" : "Close";
        frameWrap = document.createElement("div");
        frameWrap.className = "zynx-pg-frame-wrap";
        var iframe = document.createElement("iframe");
        iframe.className = "zynx-pg-frame";
        iframe.title = zh ? "Zynx 在线运行" : "Zynx Playground";
        iframe.setAttribute("loading", "lazy");
        iframe.setAttribute("sandbox", "allow-scripts allow-same-origin allow-forms");
        frameWrap.appendChild(iframe);
        bar.insertAdjacentElement("afterend", frameWrap);
        getHash().then(function (h) {
          iframe.src = base + "?embed=1&autorun=1" + h;
        });
      });

      bar.appendChild(runBtn);
      bar.appendChild(openLink);
      host.insertAdjacentElement("afterend", bar);
    });
  }

  function boot() {
    decorateAll();
    if (window.document$ && typeof window.document$.subscribe === "function") {
      window.document$.subscribe(decorateAll);
    }
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", boot);
  } else {
    boot();
  }
})();
