#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 1 ]; then
    echo "usage: sync_playground.sh <path-to-zynx-web-dir> [path-to-zynxc.wasm]" >&2
    exit 2
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC_WEB="$(cd "$1" && pwd)"
WASM_SRC="${2:-$SRC_WEB/playground/zynxc.wasm}"
DST_PG="$ROOT/playground"

mkdir -p "$DST_PG"
for f in index.html playground.mjs codec.mjs worker.mjs; do
    cp -f "$SRC_WEB/playground/$f" "$DST_PG/$f"
done
cp -f "$SRC_WEB/zynx-host.mjs" "$DST_PG/zynx-host.mjs"
cp -f "$SRC_WEB/zynx-run.mjs" "$DST_PG/zynx-run.mjs"

python3 - "$DST_PG/worker.mjs" <<'PY'
import sys
p = sys.argv[1]
with open(p, encoding="utf-8") as fh:
    txt = fh.read()
txt = txt.replace('"../zynx-host.mjs"', '"./zynx-host.mjs"')
with open(p, "w", encoding="utf-8", newline="\n") as fh:
    fh.write(txt)
PY

if [ -f "$WASM_SRC" ]; then
    cp -f "$WASM_SRC" "$DST_PG/zynxc.wasm"
    echo "copied zynxc.wasm"
fi
if [ -f "$SRC_WEB/playground/std-bundle.json" ]; then
    cp -f "$SRC_WEB/playground/std-bundle.json" "$DST_PG/std-bundle.json"
    echo "copied std-bundle.json"
fi
echo "Synced self-contained Playground bundle to $DST_PG"
