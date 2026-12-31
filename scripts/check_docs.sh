#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZYNXC="${ZYNXC:-}"
STD_DIR="${STD_DIR:-}"
LIB_DIR="${LIB_DIR:-}"
RUN_BLOCKS="0"
STRICT_TERMS="0"
STRICT_WARNINGS="0"
CHECK_WASM="0"

while [ "$#" -gt 0 ]; do
    case "$1" in
        --zynxc) ZYNXC="$2"; shift 2 ;;
        --std-dir) STD_DIR="$2"; shift 2 ;;
        --lib-dir) LIB_DIR="$2"; shift 2 ;;
        --run) RUN_BLOCKS="1"; shift ;;
        --strict-terms) STRICT_TERMS="1"; shift ;;
        --strict-warnings) STRICT_WARNINGS="1"; shift ;;
        --wasm) CHECK_WASM="1"; shift ;;
        *) echo "usage: check_docs.sh [--zynxc <path>] [--std-dir <dir>] [--lib-dir <dir>] [--run] [--strict-terms] [--strict-warnings] [--wasm]" >&2; exit 2 ;;
    esac
done

if [ -z "$ZYNXC" ]; then
    ZYNXC="$(command -v zynxc || true)"
fi
if [ -z "$ZYNXC" ] || [ ! -x "$ZYNXC" ]; then
    echo "error: zynxc not found; pass --zynxc <path> or add zynxc to PATH" >&2
    exit 2
fi

python3 - "$ROOT" "$ZYNXC" "$STD_DIR" "$LIB_DIR" "$RUN_BLOCKS" "$STRICT_TERMS" "$STRICT_WARNINGS" "$CHECK_WASM" <<'PY'
import os, platform, re, shutil, subprocess, sys, tempfile

root, zynxc, std_dir, lib_dir, run_blocks, strict_terms, strict_warnings, check_wasm = (
    sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4],
    sys.argv[5] == "1", sys.argv[6] == "1", sys.argv[7] == "1", sys.argv[8] == "1",
)
mach = platform.machine().lower()
host_arch = "arm64" if mach in ("arm64", "aarch64") else "x64"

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
    print("[FAIL] zh-CN/ and en/ differ:", sorted(set(zh) ^ set(en)))
    sys.exit(1)
print(f"[PASS] zh-CN/ and en/ parity ({len(zh)} pages each)")

files = [os.path.join(root, f) for f in ("README.md", "README.en.md", "index.md", "index.en.md", "SUMMARY.md") if os.path.exists(os.path.join(root, f))]
files += [os.path.join(root, "zh-CN", f) for f in zh]
files += [os.path.join(root, "en", f) for f in en]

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

if strict_terms:
    global_banned = [
        r'v0\.6\.0-beta',
        r'main 预演',
        r'main preview',
        r'不含\s*`?zxpkg`?',
        r'omits\s+`?zxpkg`?',
        r'does not ship\s+`?zxpkg`?',
        r'7,452',
        r'appendix-e-version-status',
        r'REMOVE-AT-RELEASE',
    ]
    removed_api_banned = [
        r'\bOptionInt\b', r'\bResultInt\b', r'\bResultStr\b',
        r'\bIntList\b', r'\bStrIntMap\b', r'\bIntChannel\b',
        r'\bchan_new\b', r'\blastDlError\b', r'\bW0205\b',
    ]
    term_errs = 0
    for path in files:
        rel = os.path.relpath(path, root).replace(os.sep, "/")
        is_mig = rel.endswith("reference/v05-to-v06-migration.md")
        with open(path, encoding="utf-8") as fh:
            for idx, raw in enumerate(fh, 1):
                ln = raw.rstrip("\r\n")
                for pat in global_banned:
                    if re.search(pat, ln):
                        print(f"[FAIL] Stale term ({pat}) at {rel}:{idx}: {ln}")
                        term_errs += 1
                if not is_mig:
                    for pat in removed_api_banned:
                        if re.search(pat, ln):
                            print(f"[FAIL] Removed API/diag ({pat}) at {rel}:{idx}: {ln}")
                            term_errs += 1
    if term_errs:
        sys.exit(1)
    print(f"[PASS] Zero stale terms or removed v0.5 APIs across {len(files)} files")

interactive_re = re.compile(
    r'\b(input|read_line|read_line_checked|read_byte|TcpListener|UdpSocket|tcpConnectFd|tcpConnectTimeout|'
    r'write_file|append_file|remove_file|rename_file|mkdir|mkdir_all|rmdir|remove_dir_all|'
    r'run_cmd|run_capture|run_capture_clean|runProcessInto|openLib|dl_open|chdir|exit_proc|sleep_ms|L2Socket)\s*\('
)

tmp = tempfile.mkdtemp(prefix="zynx101_check_")
eff_lib_dir = lib_dir
if lib_dir and os.path.isdir(lib_dir):
    stage_libs = os.path.join(tmp, "libs")
    os.makedirs(stage_libs, exist_ok=True)
    for fn in sorted(os.listdir(lib_dir)):
        if not fn.endswith(".zp"):
            continue
        src_zp = os.path.join(lib_dir, fn)
        shutil.copy2(src_zp, os.path.join(stage_libs, fn))
        m_ver = re.match(r'^(.+)-\d+\.\d+\.\d+(?:[-+].+)?\.zp$', fn)
        if m_ver:
            alias_zp = os.path.join(stage_libs, f"{m_ver.group(1)}.zp")
            if not os.path.exists(alias_zp):
                shutil.copy2(src_zp, alias_zp)
    eff_lib_dir = stage_libs
compiled = neg_passed = ran = skipped = failed = 0
wasm_compiled = wasm_ran = wasm_skipped = w0108_hits = 0
wasm_runner = os.path.join(root, "playground", "zynx-run.mjs")
has_node = shutil.which("node") is not None
wasm_native_imp_re = re.compile(r'import\s+"std/(net/net|sync/thread|sys/ffi|sys/process|sync/poll|io/fs|io/dir|math/entropy)"')
wasm_native_call_re = re.compile(
    r'\b(TcpListener|UdpSocket|tcpConnectFd|tcpConnectTimeout|L2Socket|dl_open|openLib|openLibResult|'
    r'ffi_call6|ffi_call_abi|ffi_call_abi_f64|run_cmd|run_capture|run_capture_clean|runProcessInto|'
    r'write_file|append_file|remove_file|rename_file|mkdir|mkdir_all|rmdir|remove_dir_all|read_dir|chdir|'
    r'linux_syscall6|spawnThread|thread_spawn)\s*\('
)
try:
    for path in files:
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
                    if "// no-compile" in code or 'import "./' in code:
                        skipped += 1
                        continue
                    pm = re.search(r'^//\s*requires-pkg:\s*(.+?)\s*$', code, re.M)
                    use_lib = False
                    if pm:
                        if not lib_dir:
                            skipped += 1
                            continue
                        pkgs = [p.strip() for p in pm.group(1).split(",") if p.strip()]
                        miss = [p for p in pkgs if not os.path.exists(os.path.join(eff_lib_dir, f"{p}.zp"))]
                        if miss:
                            print(f"[FAIL] {path} block#{bidx} missing .zp in {lib_dir}: {', '.join(miss)}")
                            failed += 1
                            continue
                        use_lib = True
                    am = re.search(r'^//\s*arch:\s*(x64|arm64)\s*$', code, re.M)
                    if am and am.group(1) != host_arch:
                        skipped += 1
                        continue
                    fm = re.search(r'^//\s*flags:\s*(.+?)\s*$', code, re.M)
                    extra = fm.group(1).split() if fm else []
                    em = re.search(r'^//\s*expect-error:\s*(\S+)\s*$', code, re.M)
                    if em:
                        want = em.group(1)
                        src = os.path.join(tmp, "neg.zx")
                        out = os.path.join(tmp, "neg.bin")
                        with open(src, "w", encoding="utf-8") as oh:
                            oh.write(code)
                        cmd = [zynxc, "build"] + (["--std-dir", std_dir] if std_dir else []) + (["-L", eff_lib_dir] if use_lib else []) + extra + [src, "-o", out]
                        res = subprocess.run(cmd, capture_output=True, text=True)
                        comb = (res.stderr or "") + "\n" + (res.stdout or "")
                        if res.returncode == 0 or want not in comb:
                            print(f"[FAIL] {path} block#{bidx} expected {want}, rc={res.returncode}\n{comb}")
                            failed += 1
                        else:
                            neg_passed += 1
                        if os.path.exists(out):
                            os.remove(out)
                        continue
                    if "fn main(" in code and "}" in code:
                        src = os.path.join(tmp, "block.zx")
                        out = os.path.join(tmp, "block.bin")
                        with open(src, "w", encoding="utf-8") as oh:
                            oh.write(code)
                        cmd = [zynxc, "build"] + (["--std-dir", std_dir] if std_dir else []) + (["-L", eff_lib_dir] if use_lib else []) + extra + [src, "-o", out]
                        res = subprocess.run(cmd, capture_output=True, text=True)
                        if res.returncode != 0:
                            print(f"[FAIL] {path} block#{bidx}\n{res.stderr}")
                            failed += 1
                        else:
                            if strict_warnings and "W0108" in ((res.stderr or "") + (res.stdout or "")):
                                combined_w = (res.stderr or "") + (res.stdout or "")
                                if not use_lib:
                                    doc_w0108 = True
                                else:
                                    doc_w0108 = any(f'"{m}"' in code for m in re.findall(r"deprecated std module path '([^']+)'", combined_w))
                                if doc_w0108:
                                    print(f"[FAIL] W0108 deprecated import at {path} block#{bidx}\n{res.stderr}")
                                    w0108_hits += 1
                                    failed += 1
                            compiled += 1
                            if run_blocks:
                                skip_run = ("// compile-only" in code) or ("// skip-run" in code)
                                xm = re.search(r'^//\s*expect-exit:\s*(-?\d+)\s*$', code, re.M)
                                is_inter = (xm is None) and bool(interactive_re.search(code))
                                if not skip_run and not is_inter:
                                    want_exit = int(xm.group(1)) if xm else 0
                                    try:
                                        rr = subprocess.run([out], capture_output=True, text=True, timeout=5)
                                        if rr.returncode != want_exit:
                                            print(f"[FAIL] RUN {path} block#{bidx} expected exit={want_exit}, got {rr.returncode}\n{rr.stdout}\n{rr.stderr}")
                                            failed += 1
                                        else:
                                            ran += 1
                                    except subprocess.TimeoutExpired:
                                        print(f"[FAIL] RUN {path} block#{bidx} timed out")
                                        failed += 1
                            if check_wasm:
                                is_wasm_blocked = use_lib or ("@asm" in code) or ("// native-only" in code) or bool(re.search(r'\bgoto\b', code)) or bool(wasm_native_imp_re.search(code)) or bool(wasm_native_call_re.search(code))
                                if is_wasm_blocked:
                                    wasm_skipped += 1
                                else:
                                    wout = os.path.join(tmp, "block.wasm")
                                    wextra = [f for f in extra if f not in ("--zir", "-g")]
                                    wcmd = [zynxc, "build"] + (["--std-dir", std_dir] if std_dir else []) + ["--target", "wasm32-browser"] + wextra + [src, "-o", wout]
                                    wres = subprocess.run(wcmd, capture_output=True, text=True)
                                    if wres.returncode != 0:
                                        print(f"[FAIL] WASM {path} block#{bidx}\n{wres.stderr}")
                                        failed += 1
                                    else:
                                        wasm_compiled += 1
                                        if run_blocks and has_node and os.path.exists(wasm_runner):
                                            skip_run = ("// compile-only" in code) or ("// skip-run" in code)
                                            xm = re.search(r'^//\s*expect-exit:\s*(-?\d+)\s*$', code, re.M)
                                            is_inter = (xm is None) and bool(interactive_re.search(code))
                                            if not skip_run and not is_inter:
                                                want_exit = int(xm.group(1)) if xm else 0
                                                try:
                                                    wr = subprocess.run(["node", wasm_runner, wout], capture_output=True, text=True, timeout=5)
                                                    if wr.returncode != want_exit:
                                                        print(f"[FAIL] WASM RUN {path} block#{bidx} expected exit={want_exit}, got {wr.returncode}\n{wr.stdout}\n{wr.stderr}")
                                                        failed += 1
                                                    else:
                                                        wasm_ran += 1
                                                except subprocess.TimeoutExpired:
                                                    print(f"[FAIL] WASM RUN {path} block#{bidx} timed out")
                                                    failed += 1
                                    if os.path.exists(wout):
                                        os.remove(wout)
                        if os.path.exists(out):
                            os.remove(out)
                else:
                    buf.append(ln)
finally:
    shutil.rmtree(tmp, ignore_errors=True)

wasm_tail = f", wasm={wasm_compiled} compiled/{wasm_ran} ran/{wasm_skipped} skipped" if check_wasm else ""
if failed:
    print(f"[FAIL] {failed} block(s) failed ({compiled} compiled, {neg_passed} neg-ok, {ran} ran, {skipped} skipped{wasm_tail}, w0108={w0108_hits})")
    sys.exit(1)
print(f"[PASS] {compiled} compiled, {neg_passed} negative assertions passed, {ran} executed, {skipped} skipped{wasm_tail}")
PY
