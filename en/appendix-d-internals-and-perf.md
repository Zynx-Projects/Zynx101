# Appendix D: `0.5.0` Compiler Internals and Performance Case Study (Historical Baselines)

Inside the pure-Zynx self-hosted native compiler, plus two real performance case studies: **self-host speedup** and the **70×–78× `matmul_1024` speedup**.

---

## 1. Pipeline Overview (Zero External `cc`/`as`/`ld`/`codesign`)

```mermaid
flowchart LR
    Src[".zx / .zm"] --> Mod["module.zx expansion"]
    Mod --> Lex["lib/zynx_syntax/lexer.zx (shared lexer)"]
    Lex --> Parse["parser.zx (recursive descent + Pratt) → AST arena"]
    Parse --> Sema["sema.zx (types/monomorph/overloads/OOP/defer)"]
    Sema --> Layout["native/layout.zx (size/align/offsets)"]
    Layout --> X64["codegen_x64.zx + runtime_x64.zx"]
    Layout --> A64["codegen_arm64.zx + runtime_arm64.zx"]
    X64 --> Bin1["binfmt.zx → PE32+ / static ELF64"]
    A64 --> Bin2["macho.zx + sha256.zx → signed Mach-O"]
```

- Shared `lib/zynx_syntax/` powers `zynxc`, `zxfmt`, and `zxdoc` with lossless trivia preservation.
- Deterministic output: no timestamps, randomness, PIDs, or absolute paths (`TimeDateStamp = 0`, deterministic ad-hoc Mach-O signatures, registration-ordered iteration).
- Three-stage fixed-point bootstrap (`stage0 → zynxc_1 → zynxc_2 → zynxc_3`, verifying `sha256(zynxc_2) == sha256(zynxc_3)` and `std_hash`); all 3 default targets reproduce bit-for-bit across hosts.

---

## 2. Stack-Slot Model and `0.2.1` mini-LSRA

By default both backends use a "permanent + temp stack slot" model with hidden `sret` aggregate returns and 16-byte stack alignment—simple and deterministic, yet memory-bound inside tight numeric loops.

### Case Study 1: Why Did `matmul_1024.zx` Take 105 Seconds?

Controlled `N=512` experiments quickly ruled out cache tiling as the primary bottleneck:

| Variant (before optimization, `N=512`) | Time | Finding |
| --- | ---: | --- |
| `V0_real_mulInto` | **13,564 ms** | Baseline |
| `V1_hoist_rows` | 8,971 ms | Avoids inner index multiplies |
| `V3_tiled_64` (64×64 tiling) | 8,784 ms | Only ~2% faster than `V1` |
| `V8_empty_loop` (**empty loop!**) | **3,900 ms** | `29.1 ns/it` pure loop overhead |

**Root cause**: pure stack-slot codegen without register allocation.

### Targeted Fixes
1. **`x64_asm.zx`**: SIB addressing `[base + idx*8]`, direct SSE2 `movsd`, and `XMM8`–`XMM15` REX encoding.
2. **`codegen_x64.zx`**: **mini-LSRA** for call-free, branch-free inner scalar `while` loops (promotes hot locals to `RBX`/`R12`–`R15`/`R8`–`R11` and `XMM4`–`XMM15`, drops redundant copies, auto-disables under `-g`) plus `+= imm`/`-= imm` fast paths.
3. **`std/math.zx::Matrix.mulInto`**: hoisted row pointers + 4-row `bRow[j]` reuse.

| Benchmark | Before | After (Win x64) | After (Linux x64 VM) | Speedup |
| --- | ---: | ---: | ---: | ---: |
| `N=512 V8_empty_loop` | 3,900 ms | **16 ms** | — | **243.8×** |
| `N=512 V1_hoist_rows` | 8,971 ms | **177 ms** | — | **50.7×** |
| `N=1024 V1_hoist_rows` | 71,143 ms | **1,369 ms** | — | **52.0×** |
| `N=1024 matmul_1024` (`--unchecked`) | **105,163 ms** | **1,354–1,561 ms** | **1,346–1,386 ms** | **69.6×–77.7×** |
| `tcp_echo` (1,000 RTTs) | 22 / 38–48 ms | 21 ms | 35–50 ms | — |

---

## 3. Case Study 2: Self-Host Compile Speed (Dirty-List Reset)

Profiling showed `codegen` consumed **1,290.9 ms / 2,317.8 ms (55.7%)** on Windows x64 due to clearing `xg_sym_off[0..g_syms_len]` and `xg_defer_base[0..g_stmts_len]` on every function entry (O(F × N)). Switching to dirty-list tracking dropped:
- `codegen`: **1,290.9 ms → 624.5 ms (-51.6%, 2.07×)**
- Total self-host: **2,317.8 ms → 1,608.3 ms** (**1,570.5 ms** after mini-LSRA, **-32.2%**)

Earlier on `macos-arm64`, hardware bitwise SHA-256 dropped Mach-O ad-hoc signing `emit` from **27,541 ms → 220.2 ms** (**40.8×** total speedup).

---

## 4. Practical Performance Takeaways

1. Measure first with `--timings`, `--profile` + `zxprof`, and `clock_monotonic_ns()`.
2. Keep inner numeric `while` loops call-free and branch-free with hoisted row pointers so `0.2.1` x64 mini-LSRA fires automatically.
3. Use `Arena` for churny temporaries and `RingBuf` for fixed-capacity queues.
4. Reserve `--unchecked` for benchmarks or proven-safe numeric kernels.

---

## 5. `0.2.3`–`0.5.0` Updates and Known Limitations

- **`0.5.0` updates**: `0b`/`0o`/single-byte ASCII `'a'`/`-9223372036854775808` literals; `dl_error()` (non-thread-safe global static slot) and `openLibResult`/`loadSymResult`; `panic: <reason> at <rel-file>:<line>` (deterministic relative paths, exit `101`, `ZYNX_BACKTRACE=1`/`full` hex return addresses); `Rc::tryGet`/`Arc::tryGet`; `zxfmt` multi-path & `--recursive`/`-r`; `--strict` `W0204` + function-level `@allow("unwrap")`; top-level `@dep`/`@bind` (`E0246`/`E0247`/`W0203`); `zxpkg` `ZYNXLOCK2` real SHA-256 (replacing FNV-1a) + warning-emitting `--no-dep-lock`; default installers/archives ship 6 core tools (no `zxpkg`); added `TRADEMARK.md` & `CHANGELOG.md`; `Zynx-Seed` `v0` bridge verified to recover byte-identical `v0.5.0` `canon_s2`.
- **`0.4.0` updates**: `try { ... }` block expressions; `import "path" as alias;` and `alias::name` (`(module_id, name)` sema tables, `E0206`); `std/entropy.zx` split (29 `.zx` modules, 30 files with `std.zm`), `std/crypto`/`HttpRequestLine`/`Complex`/`Matrix` deprecated (v0.6) for planned v0.7 extraction.

- **`0.3.0` updates**: Added cross-platform native installers (Windows NSIS, macOS `.pkg`, Linux `.deb`/`.rpm`); switched the compiler toolchain and standard library to `MIT OR Apache-2.0` dual licensing with an explicit compiled-output exemption; added pure-Zynx `std/crypto` (Tier 1, unaudited) and `std/rand` (with `deviceRandom*` OS entropy wrappers), expanding `std/` to 28 `.zx` modules (29 files with `std.zm`); clarified `zxpkg` comments that `zynx.lock` uses non-cryptographic 128-bit dual-lane FNV-1a (algorithm and format unchanged); refreshed `bootstrap.lock` `std_hash` and verified the `Zynx-Seed` `v0` emergency recovery chain.
- **`0.2.3` updates**: Linux x64 `mmap` failures (`slab_refill`/`big_mmap`) now return `null` cleanly (`slice_dup` and `realloc_bytes` guard allocation failure without freeing the original buffer); `E0244`/`E0245` now merge `may-be-freed` state across `if`/`else`/`match` branches; escaping `this` captures emit warning `W0202`; call-resolution rules across overloads/generics/variadics/default+named args are formally documented.

### Remaining Architectural Limitations

- No general IR/SSA optimizer, AVX2 vectorization, or cross-branch borrow checker yet.
- Direct PE32+ emission statically imports only `kernel32.dll` (other DLLs load via `std/ffi`).
- Structs pass/return via memory slots / hidden `sret` pointers (no small-struct register packing yet).
- Linux static ELF64 `std/ffi::dl_open` returns `null` (`std/net` uses direct syscalls).
- `std/net` uses thread-per-connection (no `epoll`/`IOCP`/`kqueue`).

---

## 6. Measurement Environment, Disclaimers & Overload Scoring

> **Historical disclaimer**: Numbers in this appendix are dated historical measurements (2026-12-09 / 2026-12-13 / 2026-12-21), **not CI thresholds**.

- **Environment (2026-12-21)**: Windows 11 x64 (Intel Core Ultra 9 275HX, 31.4 GB RAM) and Debian 13 Linux x64 VM (16 vCPU, 15 GiB RAM), median of 3 runs; `compiler_zx/` had **28,391** lines of `.zx` and `std/` had **1,588** lines.
- **Key ratios**: `matmul_1024` (`--unchecked`) improved from `105,163 ms` to `1,510 ms` (Windows) / `1,380 ms` (Linux VM) = **69.6×–77.7×** (`~1.56 GFLOP/s`). On macOS SHA-256 rewrite (2026-12-13), `emit` dropped `27,541.0 ms -> 220.2 ms` (~**125×**), while **total** build time dropped `28,176.1 ms -> 691.2 ms` (**40.8×**).
- **mini-LSRA scope**: x86-64 only (no ARM64 parity or macOS `matmul_1024` figure yet).
- **Reproduce**: `zynxc build --timings --profile out.zprof compiler_zx/zynx.zm -o bench_zynxc` and `zynxc build --unchecked benchmarks/matmul_1024.zx -o matmul`.
- **Internal overload scoring (from Ch 7)**: `score = (has_variadic * 2 + any_box) * 10 + (if tp_len > 0 { 1 } else { 0 })` (lowest wins; ties report `E0206`).
---

## `v0.6` Preview Supplement: `opt.zx`, Opt-In `ZIR`, and `async_lower.zx` { #v06-preview-internals }

*(Historical `0.5.0` measurements above are preserved verbatim.)*

- **AST optimizer (`compiler_zx/opt.zx`)**: `-O0`–`-O3` with fixed-width/float constant propagation, pure leaf inlining, O(1) epoch `sym_id` tables, pure DCE, and unreachable function pruning (preserving exit-101 traps).
- **Opt-in `ZIR` (`compiler_zx/zir.zx`)**: flat-pool block-parameter SSA + verifier + intra-block `mem2reg` forwarding + constant folding (**floats never folded**, preserving `-0.0` and NaN) + dead-store/DCE + target-aware LSRA (Win64 6 regs / SysV 4 regs / ARM64 9 regs `X19..X27`) emitting ABI v1 x86-64 and ARM64 scalars (`i64`/`bool`/`f64`/`void`). `sumLoop` hits `spills=0` under `--emit=zir -O2`; all 35 `tests/cases/*.zx` `.out` fixtures match expected output under `--zir -O2`. Aggregate/address-taken SSA, LICM, and v0.8 SIMD remain future work.
- **Coroutine lowering (`compiler_zx/async_lower.zx`)**: runs before `sema`, leaving native backends unchanged; cross-compiles and passes pure-Zynx binfmt checks on `windows-x64`, `linux-x64`, and `macos-arm64` (native Linux/macOS execution awaits CI runners).
