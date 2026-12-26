(function () {
  "use strict";

  // 1. Style section tier tags in headings while keeping clean Markdown for GitHub.
  var TIER_MAP = {
    "必学": "zynx-tier-core",
    "Core": "zynx-tier-core",
    "深入": "zynx-tier-deep",
    "Deep Dive": "zynx-tier-deep",
    "选学": "zynx-tier-opt",
    "Optional": "zynx-tier-opt",
  };

  function decorateTierBadges() {
    var nodes = document.querySelectorAll(".md-content h2 code, .md-content h3 code, .md-content blockquote code, .md-content td code, .md-content p code");
    nodes.forEach(function (el) {
      var label = (el.textContent || "").trim();
      var cls = TIER_MAP[label];
      if (cls) {
        el.classList.add("zynx-tier", cls);
      }
    });

    // Keep the right TOC clean by stripping trailing tier words from entries.
    var tocLabels = document.querySelectorAll(".md-sidebar--secondary .md-ellipsis");
    var tierSuffixRe = /\s+(?:必学|深入|选学|Core|Deep Dive|Optional)\s*$/;
    tocLabels.forEach(function (el) {
      if (el.children.length === 0 && tierSuffixRe.test(el.textContent || "")) {
        el.textContent = (el.textContent || "").replace(tierSuffixRe, "");
      }
    });

    // Quietly style the inline pipe breadcrumb row directly under H1.
    var h1 = document.querySelector(".md-content article h1");
    if (h1 && h1.nextElementSibling && h1.nextElementSibling.tagName === "P") {
      var p = h1.nextElementSibling;
      if (p.querySelectorAll("a").length >= 2 && (p.textContent || "").indexOf("|") !== -1) {
        p.classList.add("zynx-crumb-row");
      }
    }
  }

  // 2. Language- & channel-filtered search results (zero extra MkDocs plugins).
  function detectPageLang() {
    var path = window.location.pathname || "/";
    if (path.indexOf("/en/") !== -1 || path.indexOf("/index.en") !== -1) {
      return "en";
    }
    return "zh";
  }

  // REMOVE-AT-RELEASE: channel-switcher
  function detectPageChannel() {
    var path = window.location.pathname || "/";
    return path.indexOf("/stable/") !== -1 || path === "/stable" ? "stable" : "preview";
  }

  function classifyResultChannel(href) {
    if (!href) return "preview";
    var urlPath = href;
    try {
      urlPath = new URL(href, window.location.href).pathname;
    } catch (e) {
      urlPath = href;
    }
    return urlPath.indexOf("/stable/") !== -1 || urlPath === "/stable" ? "stable" : "preview";
  }

  function initChannelSwitcher() {
    var sw = document.querySelector(".zynx-channel-switch");
    if (!sw) return;
    var path = window.location.pathname || "/";
    var isStable = detectPageChannel() === "stable";
    var isEn = detectPageLang() === "en";
    var rel = isStable ? path.replace(/^\/stable(\/|$)/, "/") : path;
    var isPkgPage = rel.indexOf("/packages/") !== -1;

    var stableBtn = sw.querySelector('[data-channel="stable"]');
    var previewBtn = sw.querySelector('[data-channel="preview"]');
    if (stableBtn) {
      if (isPkgPage) {
        stableBtn.setAttribute("href", isEn ? "/stable/index.en/" : "/stable/");
      } else {
        stableBtn.setAttribute("href", rel === "/" ? "/stable/" : "/stable" + rel);
      }
    }
    if (previewBtn) {
      previewBtn.setAttribute("href", rel || "/");
    }
  }
  // /REMOVE-AT-RELEASE: channel-switcher

  function classifyResultHref(href) {
    if (!href) return "both";
    var urlPath = href;
    try {
      urlPath = new URL(href, window.location.href).pathname;
    } catch (e) {
      urlPath = href;
    }
    if (urlPath.indexOf("/en/") !== -1 || urlPath.indexOf("/index.en") !== -1) {
      return "en";
    }
    if (urlPath.indexOf("/zh-CN/") !== -1 || urlPath === "/" || urlPath.endsWith("/index.html")) {
      return "zh";
    }
    if (urlPath.indexOf("/SUMMARY") !== -1) {
      return "both";
    }
    return "both";
  }

  function initSearchFilter() {
    var output = document.querySelector(".md-search__output");
    var list = document.querySelector(".md-search-result__list");
    var meta = document.querySelector(".md-search-result__meta");
    if (!output || !list) return;

    var mode = detectPageLang();
    var lastRawMeta = "";
    var bar = document.createElement("div");
    bar.className = "zynx-search-filter";
    var label = document.createElement("span");
    label.textContent = mode === "en" ? "Scope:" : "范围：";
    bar.appendChild(label);

    var buttons = [
      { key: "zh", text: "仅中文" },
      { key: "en", text: "English" },
      { key: "all", text: mode === "en" ? "All" : "全部" },
    ];

    function applyFilter() {
      var items = list.querySelectorAll(":scope > .md-search-result__item");
      if (!items.length) return;
      var shown = 0;
      var curChan = detectPageChannel(); // REMOVE-AT-RELEASE: channel-switcher
      items.forEach(function (item) {
        var link = item.querySelector("a.md-search-result__link");
        var href = link ? link.getAttribute("href") : "";
        var lang = classifyResultHref(href);
        var chan = classifyResultChannel(href); // REMOVE-AT-RELEASE: channel-switcher
        var keep = (chan === curChan) && (mode === "all" || lang === "both" || lang === mode);
        item.classList.toggle("zynx-search-hidden", !keep);
        if (keep) shown += 1;
      });
      if (meta) {
        var raw = (meta.textContent || "").trim();
        if (raw && /\d/.test(raw) && meta.getAttribute("data-zynx-filtered") !== "1") {
          lastRawMeta = raw;
        }
        if (mode === "all") {
          meta.setAttribute("data-zynx-filtered", "0");
          meta.textContent =
            lastRawMeta ||
            (detectPageLang() === "en"
              ? shown + " matching document(s)"
              : shown + " 条匹配结果（含中英文）");
        } else {
          meta.setAttribute("data-zynx-filtered", "1");
          meta.textContent =
            mode === "en"
              ? shown + " matching English document(s)"
              : shown + " 条中文匹配结果";
        }
      }
      bar.querySelectorAll("button").forEach(function (btn) {
        btn.classList.toggle("is-active", btn.getAttribute("data-lang") === mode);
      });
    }

    buttons.forEach(function (spec) {
      var btn = document.createElement("button");
      btn.type = "button";
      btn.textContent = spec.text;
      btn.setAttribute("data-lang", spec.key);
      if (spec.key === mode) btn.classList.add("is-active");
      btn.addEventListener("click", function () {
        mode = spec.key;
        applyFilter();
      });
      bar.appendChild(btn);
    });

    output.insertBefore(bar, output.firstChild);

    var observer = new MutationObserver(function () {
      window.requestAnimationFrame(applyFilter);
    });
    observer.observe(list, { childList: true });

    var searchInput = document.querySelector(".md-search__input");
    if (searchInput) {
      searchInput.addEventListener("input", function () {
        lastRawMeta = "";
        if (meta) meta.setAttribute("data-zynx-filtered", "0");
      });
    }
  }

  // 3. 404 embedded search form bridges cleanly into Material's search modal.
  function init404Search() {
    var form = document.querySelector(".zynx-404-search-form");
    if (!form) return;
    form.addEventListener("submit", function (ev) {
      ev.preventDefault();
      var qInput = form.querySelector(".zynx-404-search-input");
      var q = qInput ? qInput.value.trim() : "";
      var toggle = document.querySelector('[data-md-toggle="search"]');
      var searchInput = document.querySelector(".md-search__input");
      if (toggle) {
        toggle.checked = true;
        toggle.dispatchEvent(new Event("change"));
      }
      if (searchInput) {
        setTimeout(function () {
          searchInput.focus();
          if (q) {
            searchInput.value = q;
            searchInput.dispatchEvent(new Event("input", { bubbles: true }));
          }
        }, 50);
      }
    });
  }

  function boot() {
    decorateTierBadges();
    initChannelSwitcher(); // REMOVE-AT-RELEASE: channel-switcher
    initSearchFilter();
    init404Search();
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", boot);
  } else {
    boot();
  }
})();
