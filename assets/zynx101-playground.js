(function () {
  "use strict";

  // Runs eligible Zynx doc code blocks directly via a lazy-loaded shared Web Worker
  // and renders stdout/stderr/metrics inline below the code block (no duplicate editor/iframe).
  var enc = typeof TextEncoder === "function" ? new TextEncoder() : null;
  var TIMEOUT_MS = 10000;
  var LOAD_TIMEOUT_MS = 90000;

  var NATIVE_IMPORT_RE = /import\s+"std\/(net\/net|sync\/thread|sys\/ffi|sys\/process|sync\/poll|io\/fs|io\/dir|math\/entropy)"/;
  var NATIVE_CALL_RE = /\b(TcpListener|UdpSocket|tcpConnectFd|tcpConnectTimeout|L2Socket|dl_open|openLib|openLibResult|ffi_call6|ffi_call_abi|ffi_call_abi_f64|run_cmd|run_capture|run_capture_clean|runProcessInto|write_file|append_file|remove_file|rename_file|mkdir|mkdir_all|rmdir|remove_dir_all|read_dir|chdir|linux_syscall6|spawnThread|thread_spawn)\s*\(/;

  // Shared worker & module cache across all code blocks on the page.
  var worker = null;
  var workerBase = "";
  var cachedSeed = null;
  var nextRunId = 1;
  var activeRun = null;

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

    document.querySelectorAll(".highlight.language-zynx, div.language-zynx.highlight").forEach(function (box) {
      var codeEl = box.querySelector("td.code pre > code") || box.querySelector("pre > code");
      if (!codeEl || seen.has(box)) return;
      seen.add(box);
      out.push({ host: box, codeEl: codeEl });
    });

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

  function formatMs(ms) {
    return Number(ms || 0).toFixed(1) + " ms";
  }

  function ensureWorker(base) {
    if (worker && workerBase === base) return worker;
    if (worker) {
      try { worker.terminate(); } catch (e) {}
    }
    workerBase = base;
    worker = new Worker(base + "worker.mjs", { type: "module" });
    worker.onmessage = handleWorkerMessage;
    worker.onerror = function (ev) {
      if (!activeRun) return;
      var msg = (ev && ev.message) ? ev.message : "Web Worker error";
      finishActive("error", msg, false);
    };
    return worker;
  }

  function terminateWorker() {
    if (worker) {
      try { worker.terminate(); } catch (e) {}
      worker = null;
      workerBase = "";
    }
  }

  function finishActive(kind, errText, keepOutput) {
    if (!activeRun) return;
    var r = activeRun;
    activeRun = null;
    if (r.timer) {
      clearTimeout(r.timer);
      r.timer = null;
    }
    r.onFinish(kind, errText, keepOutput);
  }

  function handleWorkerMessage(ev) {
    var msg = ev.data;
    if (!msg || typeof msg !== "object") return;
    if (msg.type === "cache") {
      cachedSeed = {
        compilerModule: msg.compilerModule || (cachedSeed && cachedSeed.compilerModule) || null,
        compilerBytesLen: msg.compilerBytesLen || 0,
        stdFiles: msg.stdFiles || (cachedSeed && cachedSeed.stdFiles) || null,
      };
      return;
    }
    if (!activeRun) return;
    if (msg.type === "status") {
      activeRun.onStatus(msg.stage, msg.message);
      return;
    }
    if (msg.id !== activeRun.id) return;
    if (msg.type === "stream") {
      activeRun.onStream(msg.phase, msg.stream, msg.text);
      return;
    }
    if (msg.type === "done") {
      var r = activeRun;
      activeRun = null;
      if (r.timer) {
        clearTimeout(r.timer);
        r.timer = null;
      }
      r.onDone(msg);
    }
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
        host.setAttribute("data-zynx-pg-bar", "1");
        host.appendChild(bar);
        return;
      }

      if (info.isDiag) {
        var dBadge = document.createElement("span");
        dBadge.className = "zynx-pg-badge is-diag";
        dBadge.textContent = zh ? "报错演示" : "Diagnostic demo";
        bar.appendChild(dBadge);
      }

      var ICON_PLAY = '<svg viewBox="0 0 24 24" aria-hidden="true" fill="currentColor"><path d="M8 5.14v14l11-7-11-7z"/></svg>';
      var ICON_STOP = '<svg viewBox="0 0 24 24" aria-hidden="true" fill="currentColor"><path d="M6 6h12v12H6z"/></svg>';
      var ICON_CLOSE = '<svg viewBox="0 0 24 24" aria-hidden="true" fill="currentColor"><path d="M19 6.41L17.59 5 12 10.59 6.41 5 5 6.41 10.59 12 5 17.59 6.41 19 12 13.41 17.59 19 19 17.59 13.41 12z"/></svg>';
      var ICON_EXT = '<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M14 4h6v6"/><path d="M10 14L20 4"/><path d="M20 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1h5"/></svg>';

      var runBtn = document.createElement("button");
      runBtn.type = "button";
      runBtn.className = "zynx-pg-btn is-primary";
      runBtn.title = zh ? "运行" : "Run";
      runBtn.setAttribute("aria-label", runBtn.title);
      runBtn.innerHTML = ICON_PLAY;

      var stopBtn = document.createElement("button");
      stopBtn.type = "button";
      stopBtn.className = "zynx-pg-btn is-stop";
      stopBtn.title = zh ? "停止" : "Stop";
      stopBtn.setAttribute("aria-label", stopBtn.title);
      stopBtn.innerHTML = ICON_STOP;
      stopBtn.hidden = true;

      var toggleBtn = document.createElement("button");
      toggleBtn.type = "button";
      toggleBtn.className = "zynx-pg-btn";
      toggleBtn.title = zh ? "收起输出" : "Hide output";
      toggleBtn.setAttribute("aria-label", toggleBtn.title);
      toggleBtn.innerHTML = ICON_CLOSE;
      toggleBtn.hidden = true;

      var openLink = document.createElement("a");
      openLink.className = "zynx-pg-btn";
      openLink.target = "_blank";
      openLink.rel = "noopener";
      openLink.href = base;
      openLink.title = zh ? "在游乐场打开" : "Open in Playground";
      openLink.setAttribute("aria-label", openLink.title);
      openLink.innerHTML = ICON_EXT;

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

      var outPanel = null;
      var outTitle = null;
      var outMeta = null;
      var outBody = null;
      var outStderr = null;
      var outWarn = null;
      var currentRunId = 0;

      function ensurePanel() {
        host.classList.add("zynx-has-out");
        if (outPanel) {
          outPanel.hidden = false;
          return;
        }
        outPanel = document.createElement("div");
        outPanel.className = "zynx-pg-out";

        var head = document.createElement("div");
        head.className = "zynx-pg-out-head";
        outTitle = document.createElement("span");
        outTitle.className = "zynx-pg-out-title";
        outMeta = document.createElement("span");
        outMeta.className = "zynx-pg-out-meta";
        head.appendChild(outTitle);
        head.appendChild(outMeta);

        outWarn = document.createElement("pre");
        outWarn.className = "zynx-pg-out-warn";
        outWarn.hidden = true;

        outBody = document.createElement("pre");
        outBody.className = "zynx-pg-out-body";
        outBody.hidden = true;

        outStderr = document.createElement("pre");
        outStderr.className = "zynx-pg-out-stderr";
        outStderr.hidden = true;

        outPanel.appendChild(head);
        outPanel.appendChild(outWarn);
        outPanel.appendChild(outBody);
        outPanel.appendChild(outStderr);
        host.insertAdjacentElement("afterend", outPanel);
      }

      function setIdleButtons() {
        runBtn.disabled = false;
        runBtn.title = zh ? "重新运行" : "Re-run";
        runBtn.setAttribute("aria-label", runBtn.title);
        stopBtn.hidden = true;
        toggleBtn.hidden = !outPanel || outPanel.hidden;
      }

      toggleBtn.addEventListener("click", function () {
        if (!outPanel) return;
        outPanel.hidden = true;
        host.classList.remove("zynx-has-out");
        toggleBtn.hidden = true;
        runBtn.title = zh ? "运行" : "Run";
        runBtn.setAttribute("aria-label", runBtn.title);
      });

      stopBtn.addEventListener("click", function () {
        if (!activeRun || activeRun.id !== currentRunId) return;
        terminateWorker();
        finishActive("stopped", zh ? "已手动停止运行。" : "Stopped by user.", true);
      });

      runBtn.addEventListener("click", function () {
        if (typeof Worker !== "function") {
          ensurePanel();
          outPanel.className = "zynx-pg-out is-err";
          outTitle.textContent = zh ? "不支持" : "Unsupported";
          outMeta.textContent = "";
          outStderr.hidden = false;
          outStderr.textContent = zh ? "当前浏览器不支持 Web Worker。" : "Web Worker is not supported in this browser.";
          toggleBtn.hidden = false;
          return;
        }
        // Cancel any previously running block cleanly.
        if (activeRun) {
          terminateWorker();
          finishActive("stopped", zh ? "已由另一代码块中断。" : "Interrupted by another block.", true);
        }

        ensurePanel();
        outPanel.className = "zynx-pg-out is-busy";
        outTitle.textContent = zh ? "运行输出" : "Output";
        outMeta.textContent = cachedSeed
          ? (zh ? "编译中（模块已缓存）…" : "Compiling (cached)…")
          : (zh ? "正在加载 zynxc.wasm…" : "Loading zynxc.wasm…");
        outWarn.hidden = true;
        outWarn.textContent = "";
        outBody.hidden = true;
        outBody.textContent = "";
        outBody.className = "zynx-pg-out-body";
        outStderr.hidden = true;
        outStderr.textContent = "";

        runBtn.disabled = true;
        stopBtn.hidden = false;
        toggleBtn.hidden = true;

        var id = nextRunId++;
        currentRunId = id;
        var stdoutAcc = "";
        var stderrAcc = "";
        var warnAcc = "";

        var startExecTimer = function () {
          if (runState.timer) clearTimeout(runState.timer);
          runState.execStarted = true;
          runState.timer = setTimeout(function () {
            if (!activeRun || activeRun.id !== id) return;
            terminateWorker();
            finishActive(
              "timeout",
              zh ? "运行超过 10 秒，已自动停止。" : "Timed out after 10 s and stopped.",
              true
            );
          }, TIMEOUT_MS);
        };

        var runState = {
          id: id,
          execStarted: false,
          timer: setTimeout(function () {
            if (!activeRun || activeRun.id !== id) return;
            terminateWorker();
            finishActive(
              "timeout",
              zh ? "加载 zynxc.wasm 超时（>90s），请检查网络后重试。" : "Timed out loading zynxc.wasm (>90s). Check network and retry.",
              true
            );
          }, LOAD_TIMEOUT_MS),
          onStatus: function (stage, message) {
            if (stage === "loading") {
              outMeta.textContent = zh ? "正在加载 zynxc.wasm…" : "Loading zynxc.wasm…";
            } else if (stage === "compiling") {
              if (!runState.execStarted) startExecTimer();
              outMeta.textContent = zh
                ? (cachedSeed ? "编译中（已缓存）…" : "编译中…")
                : (cachedSeed ? "Compiling (cached)…" : "Compiling…");
            } else if (stage === "running") {
              if (!runState.execStarted) startExecTimer();
              outMeta.textContent = zh ? "运行中…" : "Running…";
            } else if (message) {
              outMeta.textContent = message;
            }
          },
          onStream: function (phase, stream, text) {
            if (!text) return;
            if (phase === "compile") {
              warnAcc += text;
              outWarn.textContent = warnAcc;
              outWarn.hidden = false;
            } else if (stream === "stdout") {
              stdoutAcc += text;
              outBody.textContent = stdoutAcc;
              outBody.hidden = false;
            } else {
              stderrAcc += text;
              outStderr.textContent = stderrAcc;
              outStderr.hidden = false;
            }
          },
          onFinish: function (kind, errText, keepOutput) {
            if (!keepOutput) {
              outBody.hidden = true;
              outWarn.hidden = true;
            }
            outPanel.className = "zynx-pg-out " + (kind === "stopped" ? "is-warn" : "is-err");
            outTitle.textContent = kind === "stopped"
              ? (zh ? "已停止" : "Stopped")
              : (kind === "timeout" ? (zh ? "已超时" : "Timed out") : (zh ? "运行出错" : "Error"));
            outMeta.textContent = "";
            if (errText) {
              outStderr.textContent = stderrAcc ? (stderrAcc + "\n" + errText) : errText;
              outStderr.hidden = false;
            }
            setIdleButtons();
          },
          onDone: function (msg) {
            var isOk = !!msg.ok;
            var compileFail = msg.phase === "compile" && !isOk;
            outPanel.className = "zynx-pg-out " + (isOk ? "is-ok" : (info.isDiag && compileFail ? "is-diag" : "is-err"));
            if (isOk) {
              outTitle.textContent = zh ? "运行输出" : "Output";
              outMeta.textContent = (zh
                ? "退出码 " + msg.exitCode + " · 体积 " + msg.wasmSize + " B · 编译 " + formatMs(msg.compileMs) + " · 运行 " + formatMs(msg.runMs)
                : "exit " + msg.exitCode + " · " + msg.wasmSize + " B · compile " + formatMs(msg.compileMs) + " · run " + formatMs(msg.runMs));
            } else if (compileFail) {
              outTitle.textContent = info.isDiag
                ? (zh ? "预期编译诊断" : "Expected diagnostic")
                : (zh ? "编译错误" : "Compile error");
              outMeta.textContent = (zh
                ? "退出码 " + msg.exitCode + " · 编译 " + formatMs(msg.compileMs)
                : "exit " + msg.exitCode + " · compile " + formatMs(msg.compileMs));
            } else {
              outTitle.textContent = zh ? "运行结束（非零退出）" : "Exited with error";
              outMeta.textContent = (zh
                ? "退出码 " + msg.exitCode + " · 体积 " + msg.wasmSize + " B · 编译 " + formatMs(msg.compileMs) + " · 运行 " + formatMs(msg.runMs)
                : "exit " + msg.exitCode + " · " + msg.wasmSize + " B · compile " + formatMs(msg.compileMs) + " · run " + formatMs(msg.runMs));
            }

            if (msg.compileWarnings && msg.compileWarnings.trim()) {
              outWarn.textContent = msg.compileWarnings.replace(/\n$/, "");
              outWarn.hidden = false;
            } else if (info.isDiag && compileFail && msg.stderr) {
              outWarn.textContent = msg.stderr.replace(/\n$/, "");
              outWarn.hidden = false;
            } else {
              outWarn.hidden = true;
            }

            if (msg.stdout) {
              outBody.textContent = msg.stdout.replace(/\n$/, "");
              outBody.className = "zynx-pg-out-body";
              outBody.hidden = false;
            } else if (msg.phase === "run") {
              outBody.textContent = zh ? "（无输出）" : "(no output)";
              outBody.className = "zynx-pg-out-body is-empty";
              outBody.hidden = false;
            } else {
              outBody.hidden = true;
            }

            if (msg.stderr && !(info.isDiag && compileFail)) {
              outStderr.textContent = msg.stderr.replace(/\n$/, "");
              outStderr.hidden = false;
            } else {
              outStderr.hidden = true;
            }

            setIdleButtons();
          },
        };

        activeRun = runState;
        var w = ensureWorker(base);
        w.postMessage({
          type: "run",
          id: id,
          source: code,
          optLevel: "-O2",
          stdin: "",
          args: [],
          seed: cachedSeed,
        });
      });

      bar.appendChild(openLink);
      bar.appendChild(toggleBtn);
      bar.appendChild(stopBtn);
      bar.appendChild(runBtn);
      host.setAttribute("data-zynx-pg-bar", "1");
      host.appendChild(bar);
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
