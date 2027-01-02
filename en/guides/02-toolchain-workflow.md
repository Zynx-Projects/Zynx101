# 02 Workflow for All 7 Pure-Zynx Tools

Use all 7 pure-Zynx tools bundled with `v0.7.2` in one practical workflow — optimization tiers, `ZIR` dumps, import planning, WASM builds, formatting, doc marker checks, DWARF/DAP debugging, `ZPROF1` profiling, binary verification, and offline `.zp` packaging (about 10 min). Prereq: [01 Install All 7 Shipped Tools](../get-started/01-install.md).

`Zynx v0.7.1` installers and portable archives ship these **7 pure-Zynx tools** (no external LLVM, GCC, Rust, or Python needed):

| Tool | Responsibility | Key Subcommands / Flags |
| --- | --- | --- |
| `zynxc` | Native/WASM compiler, runner, diagnostic explainer & lex/parse inspector | `build`, `run`, `lex`, `parse`, `explain <code>`, `-O0`..`-O3`, `--zir`, `--emit=zir`, `--strict`, `--diag=short`, `--reproducible`, `--no-prelude`, `--no-import-opt`, `--import-plan` |
| `zxfmt` | Lossless CST formatter | `--write`, `--check`, `--verify`, `-r`/`--recursive`, multi-path |
| `zxdoc` | Doc extractor & marker checker | `-o <dir> --format md\|txt\|html`, `--all`, `--symbol`, `--check`, `--deny-missing`, `--check-markers` |
| `zxdb` | Standalone DWARF v4 debugger & DAP server | `inspect`, `symbols`, `addr2line`, `run --break`, `dap` |
| `zxprof` | `ZPROF1` trace analyzer | `summary`, `flamegraph`, `chrome`, `--binary` |
| `zxtest` | Native/WASM test runner & binary verifier | `--root`, `--opt`, `--binfmt-verify`, `--wasm`, `--fixed-point`, `--verify-binfmt` |
| `zxpkg` | Offline local `.zp` (`ZPX1` + `ZXD1`) library packager (no network) | `pack`, `install`/`import`, `uninstall`, `deps`, `inspect`, `repair`, `verify`, `list`, `init`, `build`, `lock` |

## 1. `zynxc`: Optimization Tiers and `ZIR`

```text
# Dev build: strict checks + debug info (-g automatically forces -O0)
zynxc build --strict -g src/main.zx -o app

# Release builds: four tiers (default is -O0; -O aliases -O2)
zynxc build -O0 src/main.zx -o app_o0
zynxc build -O1 src/main.zx -o app_o1
zynxc build -O2 src/main.zx -o app_o2
zynxc build -O3 src/main.zx -o app_o3

# Opt-in ZIR SSA backend and IR dump
zynxc build --zir -O2 src/main.zx -o app_zir
zynxc build --emit=zir -O2 src/main.zx -o app.zir

# 3-target cross-compilation + phase timings
zynxc build --target linux-x64 -O2 --timings src/main.zx -o app_linux
zynxc build --target macos-arm64 -O2 src/main.zx -o app_macos
```

- **Tiers**: `-O1` runs single-pass folding/simplification and asm peepholes; `-O2` (`-O`) adds refcount DCE, executable-only unreachable function pruning, and extended mini-LSRA; `-O3` adds pure scalar leaf inlining, immutable local constant propagation, and up to 6 fixed-point iterations.
- **`--zir` / `--emit=zir`**: enables block-parameter SSA IR, verifier, linear-scan register allocation (Win64: 6 regs, SysV: 4 regs, ARM64: 9 regs `X19..X27`), and x86-64/ARM64 emission for scalar functions (`int`/`bool`/`float`/`void`). Functions containing `@asm` bypass both AST optimization and `ZIR`.
- **Front-end inspection**: `zynxc lex file.zx` and `zynxc parse file.zx`.

## 2. `zxfmt`: Multi-Path Lossless CST Formatting

```text
# Recursively verify formatting in CI (exit 0 clean, exit 1 diff)
zxfmt --recursive --check src tests

# Format multiple paths in-place
zxfmt -r --write src/core src/main.zx

# Verify lossless CST round-trip, idempotence, and comments
zxfmt --verify src/main.zx
```

`zxfmt` preserves comments and formatting fidelity across the CST, and passes `@asm("x64"|"arm64"|"x86"|"arm") { ... }` (`TK_ASM_BODY`) blocks through unchanged without rewriting instructions, labels, or indentation.

## 3. `zxdoc`: API Docs and Marker Gates

```text
# Export deterministic Markdown / HTML / plain-text API docs
zxdoc src -o docs/api --format md
zxdoc src -o docs/api --format html --all

# Print doc comment for a single symbol
zxdoc src --symbol readTextInto --format txt

# Gates: verify pub doc sections and TODO/FIXME markers
zxdoc --check src
zxdoc --deny-missing src
zxdoc --check-markers .
```

`zxdoc --check-markers` rejects bare `TODO`/`FIXME` and unknown phase tags (write `// TODO(phase-1): ...`), and automatically skips **`.git`, `target`, `tests/invalid`, and `differential/invalid`** when recursing so intentional negative fixtures do not trigger false failures.

## 4. `zxdb`: Standalone DWARF v4 Debugger and DAP

Build with `-g` / `--debug` (which downgrades optimization to `-O0`) to emit DWARF v4 debug info:

```text
zynxc build -g src/main.zx -o app

# Inspect binary headers, DWARF types, functions, and line tables
zxdb inspect app

# List function symbols and address ranges
zxdb symbols app

# Map a hex frame address from a backtrace to function + file:line:col
zxdb addr2line app 0x1000012a0

# Launch with a DWARF symbol breakpoint
zxdb run app --break main

# Start the stdio Debug Adapter Protocol (DAP) server for editors
zxdb dap
```

## 5. `zxprof`: `ZPROF1` Trace Analysis

Use `zynxc build --timings` for compiler phase timings. For `ZPROF1` trace files (`.zprof`), analyze and export views with `zxprof`:

```text
# Print summary of hotspots and durations
zxprof summary trace.zprof --binary app

# Export folded stacks for flamegraphs
zxprof flamegraph trace.zprof -o trace.folded --binary app

# Export Chrome DevTools / Perfetto Trace Event JSON
zxprof chrome trace.zprof -o trace.json --binary app
```

## 6. `zxtest`: Test Suite and Pure-Zynx Binary Verification

```text
# Run the full suite (doctests, optimization mode, pure-Zynx binfmt checks)
zxtest --root . --std-dir std --opt --binfmt-verify

# Verify 3-stage self-hosting fixed point
zxtest --fixed-point

# Verify standalone artifacts (ELF64 / PE32+ / COFF64 / Mach-O 64 / archives / ZPX1 / ZXA1)
zxtest --verify-binfmt app.exe app_linux app_macos my-pkg.zp
```

Both `--binfmt-verify` and `--verify-binfmt` use the pure-Zynx **`lib/zynx_binfmt/verify.zx`** verifier (zero Python dependency, embedded FIPS 180-4 SHA-256), validating:

- **PE32+ ASLR hardening**: headers expanded to `0x400`, `.reloc` section emitted, `DllCharacteristics = 0x8160` (`DYNAMIC_BASE | HIGH_ENTROPY_VA`);
- **ELF64 non-executable stack**: **`PT_GNU_STACK`** program header (`0x6474E551`, `RW` flags `6`, no execute bit);
- **Mach-O 64 ARM64**: page-level SHA-256 `LC_CODE_SIGNATURE` verification;
- **`.zp` (`ZPX1` + `ZXA1`)**: dual SHA-256, `CHECKSUMS`, anti-Zip-Slip, no symlinks, and no trailing bytes.

For legacy artifacts you can pass `--allow-no-aslr`, `--allow-no-gnu-stack`, or `-q` to `--verify-binfmt`.

## 7. `zxpkg`: Offline `.zp` (`ZPX1` + `ZXD1`) Library Packager

`v0.7.2` ships `zxpkg` as an offline `lib`-only packager (no network features), producing 8-section `ZPX1` packages (including backward-compatible non-critical `ZXD1` dependency metadata and `ZPE1` `RS-GF256` recovery) across Project / User / Global scopes:

```text
# Pack a platform-independent deterministic .zp (default -O2, --with-source embeds compressed source, --recovery 1..10)
zxpkg pack --dir my_pkg -o my-pkg-0.1.0.zp --with-source --recovery 5

# Install with SHA-256 and dependency completeness checks (missing required deps roll back; --no-deps-check overrides)
zxpkg install my-pkg-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>

# Analyze dependency tree, SemVer 2.0 ranges, and minimal-import hints (falls back to ZXB1/ZXA1 on older packages)
zxpkg deps --dir my_app --tree --optimize --json

# Inspect ZPX1 metadata, ZXI1 exports, and ZXD1 deps / repair a damaged package
zxpkg inspect my-pkg-0.1.0.zp
zxpkg repair damaged.zp -o repaired.zp

# Verify and list installed packages (verify supports --no-deps-check / --strict; uninstall warns on reverse dependents)
zxpkg verify --dir my_app
zxpkg list --all
```

> All 7 tools now emit unified `<tool>: error: <msg>` prefixes. See [05 WASM & 32-Bit Targets](05-wasm-and-32bit.md) for `wasm32-browser` / `wasm32-wasi` and 32-bit builds.

See [Offline `.zp` Packaging & Usage Guide](../packages/guide.md) for `manifest.zm` `exports = ["src/lib.zx"]` and in-memory `zynxc -L` loading.

## 8. Recommended Local CI Pipeline

```text
zxfmt -r --check src && \
zxdoc --check-markers . && \
zynxc build --strict -O2 src/main.zx -o target/app && \
zxtest --verify-binfmt target/app && \
zxpkg verify --dir .
```

## Next Step

- Diagnose compiler errors, exit codes, and panics → [03 Debugging, Diagnostics & Backtraces](03-debugging-and-diagnostics.md)
- Full CLI option matrix → [Grammar, 43 Keywords, Precedence & CLI](../reference/grammar-and-cli.md)
