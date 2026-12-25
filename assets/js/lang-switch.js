// Switches between / (English) and /zh/ (Chinese) without a page reload.
//
// The switch is a normal link ([data-lang-switch]). This script fetches the
// other page, swaps #page, the title, <html lang>, the description and the
// canonical / hreflang links, and updates the address bar with pushState.
// Back and forward (popstate) swap the same way. The reading position is
// kept: the section at the top of the window stays there. If anything
// fails, the browser just follows the link (or reloads on popstate).
(function () {
  "use strict";

  if (!window.fetch || !window.DOMParser || !history.pushState) return;

  var cache = {}; // path -> Promise<Document>
  var shown = location.pathname; // the page whose content is on screen
  var busy = false;

  function path(url) {
    return new URL(url, location.href).pathname;
  }

  function load(url) {
    var key = path(url);
    if (!cache[key]) {
      cache[key] = fetch(key, { credentials: "same-origin" }).then(function (res) {
        if (!res.ok) throw new Error("HTTP " + res.status);
        return res.text();
      }).then(function (html) {
        var doc = new DOMParser().parseFromString(html, "text/html");
        if (!doc.getElementById("page")) throw new Error("no #page");
        return doc;
      });
      cache[key].catch(function () { delete cache[key]; });
    }
    return cache[key];
  }

  // Where the reader is: the section that crosses the top of the window
  // and how far into it, as a fraction of its height.
  function readPosition() {
    var sections = document.querySelectorAll("#page .section");
    for (var i = 0; i < sections.length; i++) {
      var r = sections[i].getBoundingClientRect();
      if (r.bottom > 0 && r.top <= 0) {
        return { id: sections[i].id, frac: -r.top / r.height };
      }
    }
    return null;
  }

  function restorePosition(pos, fallbackY) {
    var el = pos && document.getElementById(pos.id);
    if (el) {
      var r = el.getBoundingClientRect();
      window.scrollTo(0, window.scrollY + r.top + pos.frac * r.height);
    } else {
      window.scrollTo(0, fallbackY);
    }
  }

  function syncHead(doc) {
    document.title = doc.title;
    document.documentElement.lang = doc.documentElement.lang;
    var sel = 'meta[name="description"], link[rel="canonical"], link[rel="alternate"][hreflang]';
    var old = document.head.querySelectorAll(sel);
    for (var i = 0; i < old.length; i++) old[i].remove();
    var add = doc.head.querySelectorAll(sel);
    for (var j = 0; j < add.length; j++) document.head.appendChild(document.importNode(add[j], true));
  }

  function swap(doc) {
    var pos = readPosition();
    var y = window.scrollY;
    var focused = document.activeElement && document.activeElement.hasAttribute("data-lang-switch");
    syncHead(doc);
    document.getElementById("page").replaceWith(document.importNode(doc.getElementById("page"), true));
    restorePosition(pos, y);
    if (focused) {
      var sw = document.querySelector("[data-lang-switch]");
      if (sw) sw.focus({ preventScroll: true });
    }
  }

  // Swaps in the page at url, unless the address bar has moved on while it
  // was being fetched (location is no longer at `at`): then the late page is
  // dropped and the promise gives false.
  function show(url, at) {
    return load(url).then(function (doc) {
      if (location.pathname !== at) return false;
      swap(doc);
      shown = path(url);
      return true;
    });
  }

  document.addEventListener("click", function (e) {
    var a = e.target.closest && e.target.closest("a[data-lang-switch]");
    if (!a || e.defaultPrevented || e.button !== 0 ||
        e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
    var url = new URL(a.href, location.href);
    if (url.origin !== location.origin) return;
    e.preventDefault();
    if (busy) return;
    busy = true;
    show(url.href, location.pathname).then(function (done) {
      if (done) history.pushState(null, "", url.href);
      busy = false;
    }, function () {
      location.href = url.href;
    });
  });

  // Fetch the other page early, when the reader points at the switch.
  function prefetch(e) {
    var a = e.target.closest && e.target.closest("a[data-lang-switch]");
    if (a) load(a.href).catch(function () {});
  }
  document.addEventListener("pointerover", prefetch);
  document.addEventListener("focusin", prefetch);

  window.addEventListener("popstate", function () {
    if (location.pathname === shown) return; // e.g. only the #hash changed
    show(location.href, location.pathname).catch(function () {
      location.reload();
    });
  });

  // The browser would restore the old scroll offset before the content is
  // swapped back; swap() keeps the reading position instead.
  if ("scrollRestoration" in history) history.scrollRestoration = "manual";
})();
