#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZYNXC="${ZYNXC:-}"
STD_DIR="${STD_DIR:-}"

while [ "$#" -gt 0 ]; do
    case "$1" in
        --zynxc) ZYNXC="$2"; shift 2 ;;
        --std-dir) STD_DIR="$2"; shift 2 ;;
        *) echo "usage: check_docs.sh [--zynxc <path>] [--std-dir <dir>]" >&2; exit 2 ;;
    esac
done

if [ -z "$ZYNXC" ]; then
    ZYNXC="$(command -v zynxc || true)"
fi
if [ -z "$ZYNXC" ] || [ ! -x "$ZYNXC" ]; then
    echo "error: zynxc not found; pass --zynxc <path> or add zynxc to PATH" >&2
    exit 2
fi

python3 - "$ROOT" "$ZYNXC" "$STD_DIR" <<'PY'
import os, re, shutil, subprocess, sys, tempfile

root, zynxc, std_dir = sys.argv[1], sys.argv[2], sys.argv[3]
def walk_md(base):
    out = []
    for d, _, fns in os.walk(base):
        for fn in fns:
            if fn.endswith(".md"):
                out.append(os.path.relpath(os.path.join(d, fn), base).replace(os.sep, "/"))
    return sorted(out)

zh = walk_md(os.path.join(root, "zh-CN"))
en = walk_md(os.path.join(root, "en"))
if zh != en:
    print("[FAIL] zh-CN/ and en/ differ:", set(zh) ^ set(en))
    sys.exit(1)
print(f"[PASS] zh-CN/ and en/ parity ({len(zh)} pages each)")

stable_root = os.path.join(root, "stable")
if os.path.isdir(stable_root):
    szh = walk_md(os.path.join(stable_root, "zh-CN"))
    sen = walk_md(os.path.join(stable_root, "en"))
    if szh != sen:
        print("[FAIL] stable/ zh-CN/ and en/ differ:", set(szh) ^ set(sen))
        sys.exit(1)
    print(f"[PASS] stable/ zh-CN/ and en/ parity ({len(szh)} pages each)")

compile_files = [os.path.join(root, f) for f in ("README.md", "README.en.md", "index.md", "index.en.md", "SUMMARY.md") if os.path.exists(os.path.join(root, f))]
compile_files += [os.path.join(root, "zh-CN", f) for f in zh]
compile_files += [os.path.join(root, "en", f) for f in en]
files = list(compile_files)
if os.path.isdir(stable_root):
    for d, _, fns in os.walk(stable_root):
        for fn in sorted(fns):
            if fn.endswith(".md"):
                files.append(os.path.join(d, fn))

link_re = re.compile(r'\[[^\]]*\]\(([^)]+)\)')
forbid_re = re.compile(r'(creationwong/Zynx(\.git)?/|\.\./Zynx|(?<!github\.com/Zynx-Projects)/Zynx/)')
errors = 0
for path in files:
    d = os.path.dirname(path)
    in_fence = False
    with open(path, encoding="utf-8") as fh:
        for idx, raw in enumerate(fh, 1):
            ln = raw.rstrip("\r\n")
            if re.match(r'^\s*```', ln):
                in_fence = not in_fence
                continue
            if in_fence:
                continue
            if forbid_re.search(ln):
                print(f"[FAIL] Forbidden main-repo ref {path}:{idx}: {ln}")
                errors += 1
            for m in link_re.finditer(ln):
                tgt = m.group(1).strip()
                if tgt.startswith(("http://", "https://", "mailto:", "#")):
                    continue
                p = tgt.split("#", 1)[0]
                if p and not os.path.exists(os.path.join(d, p)):
                    print(f"[FAIL] Broken link {path}:{idx} -> {tgt}")
                    errors += 1
if errors:
    sys.exit(1)
print(f"[PASS] All relative links valid and zero main-repo coupling links ({len(files)} files)")

tmp = tempfile.mkdtemp(prefix="zynx101_check_")
compiled = failed = 0
try:
    for path in compile_files:
        with open(path, encoding="utf-8") as fh:
            lines = [l.rstrip("\r\n") for l in fh]
        in_z = False
        buf = []
        bidx = 0
        for ln in lines:
            if not in_z:
                if ln == "```zynx":
                    in_z = True
                    buf = []
                    bidx += 1
            else:
                if ln == "```":
                    in_z = False
                    code = "\n".join(buf) + "\n"
                    if "fn main(" in code and "}" in code and "// no-compile" not in code and 'import "./' not in code:
                        src = os.path.join(tmp, "block.zx")
                        out = os.path.join(tmp, "block.bin")
                        with open(src, "w", encoding="utf-8") as oh:
                            oh.write(code)
                        cmd = [zynxc, "build"]
                        if std_dir:
                            cmd += ["--std-dir", std_dir]
                        cmd += [src, "-o", out]
                        res = subprocess.run(cmd, capture_output=True, text=True)
                        if res.returncode != 0:
                            print(f"[FAIL] {path} block#{bidx}\n{res.stderr}")
                            failed += 1
                        else:
                            compiled += 1
                        if os.path.exists(out):
                            os.remove(out)
                else:
                    buf.append(ln)
finally:
    shutil.rmtree(tmp, ignore_errors=True)

if failed:
    print(f"[FAIL] {failed} code block(s) failed ({compiled} passed)")
    sys.exit(1)
print(f"[PASS] All {compiled} complete ```zynx code blocks compiled cleanly")
PY
