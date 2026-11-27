#!/bin/bash
# Builds the browser version into build/web, ready to upload to Cloudflare Pages
# (or any static host). Run from the repository root:  bash game/tools/build_web.sh
#
# Cloudflare Pages refuses files over 25 MB and Godot's engine (index.wasm) is
# ~38 MB, so it is shipped gzipped (~9 MB) and unpacked in the browser by a few
# lines added to index.html.
set -euo pipefail
GODOT="${GODOT:-godot}"
OUT=build/web
rm -rf "$OUT"
mkdir -p "$OUT"
"$GODOT" --headless --path game --export-release "Web" "../$OUT/index.html"
gzip -9 -f "$OUT/index.wasm"   # -> index.wasm.gz (the original is removed)
python3 - "$OUT/index.html" <<'PY'
import sys
path = sys.argv[1]
html = open(path, encoding="utf-8").read()
loader = """<script>
// Fetch the gzipped engine and unpack it in the browser.
(function () {
  var realFetch = window.fetch;
  window.fetch = function (input, init) {
    var url = typeof input === "string" ? input : (input && input.url) || "";
    if (/\\.wasm(\\?|$)/.test(url)) {
      return realFetch(url.replace(/\\.wasm/, ".wasm.gz"), init).then(function (r) {
        var body = r.body.pipeThrough(new DecompressionStream("gzip"));
        return new Response(body, { status: 200, headers: { "Content-Type": "application/wasm" } });
      });
    }
    return realFetch(input, init);
  };
})();
</script>
<script>
// On phones: the first tap goes fullscreen and locks to landscape where the
// browser allows it (Android Chrome does; iPhone Safari doesn't).
document.addEventListener("touchend", function goFull() {
  document.removeEventListener("touchend", goFull);
  var el = document.documentElement;
  if (el.requestFullscreen) {
    el.requestFullscreen().then(function () {
      if (screen.orientation && screen.orientation.lock) {
        screen.orientation.lock("landscape").catch(function () {});
      }
    }).catch(function () {});
  }
}, { passive: true });
</script>
<style>html, body { background: #000; }</style>
"""
html = html.replace("<head>", "<head>\n" + loader, 1)
open(path, "w", encoding="utf-8").write(html)
PY
echo "Built $OUT:"
ls -la "$OUT"
