# Compiler Internals, ZIR & Historical Benchmarks (Zynx `v0.7.1`)

Notes for engineers curious about how `zynxc` actually works: pipeline layout, 3-stage import planning, `-O0`–`-O3` passes, the opt-in `ZIR` SSA prototype, `async_lower.zx`, unoptimized `@asm` emission, `ZXD1`/`ZXA1`, binary hardening, and dated historical benchmark tables (**not guarantees or CI gates**).

## 1. Compilation Pipeline

```mermaid
flowchart LR
    Src[".zx / .zm / .zp"] --> Lex["lib/zynx_syntax/lexer.zx (TK_ASM_BODY)"]
    Lex --> Mod["module.zx + parser.zx + zp.zx (ZXA1)"]
    Mod --> Async["async_lower.zx (Future / poll)"]
    Async --> Sema["sema.zx (types, where, E0248-E0251)"]
    Sema --> Opt["opt.zx (-O1..-O3; skips ST_ASM)"]
    Opt -->|"default"| CG["codegen_x64.zx / codegen_arm64.zx"]
    Opt -->|"--zir / --emit=zir"| ZIR["zir.zx (SSA, LSRA, skips ST_ASM)"]
    ZIR --> CG
    CG --> Asm["inline_asm_x64.zx / inline_asm_arm64.zx"]
    Asm --> Emit["binfmt.zx / macho.zx / obj_writer.zx / dynlib.zx / linker.zx"]
    Emit --> Ver["lib/zynx_binfmt/verify.zx (pure Zynx)"]
```

Key components:

- **Shared frontend (`lib/zynx_syntax/`)**: `lexer.zx` and `cst.zx` form the single lexer and lossless CST shared by `zynxc` and `zxfmt` (including raw `TK_ASM_BODY` tokens).
- **Module & 3-stage import planner (`compiler_zx/import_plan.zx` + `module.zx` + `native/zp.zx`)**: In `v0.7.1`, module/alias/visited lookups use O(1) open-addressing hash indexes with path and lock-hash caches, loaded iteratively via `Scan → Optimize → Materialize` (guardrails: `4096` nodes / `16384` edges / depth `128`). Unused `std/*/mod.zm` umbrella submodules are conservatively pruned for executables; `imp_mark_transitive_prelude` marks prelude-only transitive deps (e.g., `std/io/fs`) as `is_prelude` so library builds (`--emit=obj`/`--lib=static|dynamic`) do not hit `E0402`. `ZPX1` Section 3 adds non-critical TLV `ZXD1` (`tag = 1`). `rename_file` also fixes the fallthrough bug on Windows x64 and Linux x64 where a successful rename returned `false`.
- **Binary hardening & pure-Zynx verifier**:
  - **PE32+ (`.exe`/`.dll`)**: Headers expanded to `0x400`, `.reloc` emitted, `DYNAMIC_BASE | HIGH_ENTROPY_VA` ASLR enabled (`0x8160`), `TimeDateStamp = 0`.
  - **ELF64 (`.exe`/`.so`)**: `XELF_TEXT_FILE_OFF = 0x200` with non-executable `PT_GNU_STACK` (`RW`).
  - **Mach-O 64 (ARM64)**: 16 KiB page alignment, `LC_DYLD_CHAINED_FIXUPS`, and deterministic page-level SHA-256 `LC_CODE_SIGNATURE`.
  - **`lib/zynx_binfmt/verify.zx`**: Zero Python, zero `compiler_zx/` dependency (embedded FIPS 180-4 SHA-256), validating ELF64, PE32+, COFF64, Mach-O, static archives, `ZPX1`, and `ZXA1` (including `CHECKSUMS`). Wired into `zxtest --binfmt-verify` and `zxtest --verify-binfmt`.

## 2. Four-Tier AST Optimizer (`compiler_zx/opt.zx`)

Default is **permanently `-O0`**; `-g`/`--debug` forces `-O0`; library builds keep all `pub` symbols; functions containing `ST_ASM` skip `opt.zx` completely.

| Level | Passes |
| --- | --- |
| **`-O0` (default)** | Skips `opt.zx`, peepholes, compare-branch fusion, and extended LSRA; retains basic call-free/branch-free scalar `while` mini-LSRA (off under `-g`) |
| **`-O1`** | Single-pass constant folding (preserving exit-`101` div/mod-by-zero and `INT_MIN / -1` traps), algebraic simplification, boolean short-circuit, constant `if`/`while`, post-terminator truncation (skipping blocks with `defer`/`goto`) + `x64_asm`/`arm64_asm` peepholes (redundant `mov`/`fmov`/`add 0`, fallthrough jumps, adjacent `store; load`, shortest x64 `imm8`) + integer compare-branch fusion |
| **`-O` / `-O2`** | Up to 2 folding passes + pure refcount DCE + executable-only unreachable function pruning (`g_fn_live`) + extended `for`/simple `if`/non-variadic scalar call mini-LSRA + pure `TY_INT` leaf-function regalloc |
| **`-O3`** | Adds safe single-expression pure scalar leaf-function inlining (≤ 4 params, ≤ 16 nodes, 4,096-node clone budget, excluding `/` and `%`, up to 2 incremental wrapper-chain rediscovery rounds), **O(1) epoch-stamped `sym_id` lookup** for immutable scalar const-prop, cached per-function `goto`/`defer` flags, and up to 6 fixed-point iterations finalized with pure DCE and pruning |

**Precision & safety guards**:

- Covers fixed-width integers (`i8`/`u8`/`i16`/`u16`/`i32`/`u32`/`u64`/`int`), conservatively skipping high-bit signed-sensitive `TY_U64` ops; `x / 2^n → x >> n` is restricted strictly to `TY_U8`.
- Floating-point propagation copies `EX_FLOAT` literal `sval` verbatim with **zero float algebraic simplification or decimal round-trip folding**, preserving `NaN`, `-0.0`, and rounding.

## 3. Opt-in `ZIR` Block-Parameter SSA (`compiler_zx/zir.zx`)

`ZIR` (`--zir` / `--emit=zir`) is a flat-pool, block-parameter SSA IR (Cranelift/MLIR style using `bb_params` instead of classic `phi` nodes), currently opt-in for scalar functions (`TY_INT`/`TY_BOOL`/`TY_FLOAT`/`TY_VOID`).

- **Verifier & passes**: Built-in IR verifier (`E0402`), intra-block `mem2reg` forwarding, constant folding (preserving exit-`101` traps; **floats never folded**), algebraic simplification, copy propagation, dead-store/DCE, and unreachable-block pruning.
- **Target-aware Linear Scan Register Allocation (LSRA)**:
  - Windows x64: **6** registers
  - SysV x64 (Linux): **4** registers
  - ARM64: **9** callee-saved registers (`X19`–`X27`)
- **Historical snapshot (`v0.6.0` baseline)**: `sumLoop` compiles to `spills=0`; all 35 `tests/cases/*.zx` `.out` tests pass under `--zir -O2` (including float test `037_zir_float`).

## 4. `async_lower.zx` & `@asm` Internals

### 4.1 Stackless State-Machine Lowering (`compiler_zx/async_lower.zx`)

Each `async fn name(A a) => R` lowers before `sema.zx` into:

1. A concrete state struct `<name>__Future` (`state` integer, parameters, live locals crossing `.await`, child future storage).
2. `<name>__zero()` initializer and constructor wrapper.
3. `<name>__poll(*<name>__Future, *Waker) => Poll<R>` (`void` `async fn` lowers to `Poll<int>` `Ready(0)` while binding/returning it is rejected).

Supports top-level LIFO `defer` across `.await`/early returns and `.await` inside `if`/`else if`/`else`/`while`/`loop` (with `break`/`continue`). `module.zx` preserves `g_item_is_async` when appending module items in dependency postorder. Unsupported positions emit `E0250`.

### 4.2 Zero-Opt `@asm` & ARM64 `mrs`/`msr` Fix

- Functions containing `ST_ASM` skip `opt.zx`, bypass `ZIR`, and disable leaf regalloc, mini-LSRA, and peepholes; frame slots preserve callee-saved registers excluding `rsp`/`rbp`/`sp`/`x29`/`x30`, emitting instructions 1:1 in written order.
- No policy-based instruction bans; the assembler checks encoding legality (`E0411`) while cross-arch targets fail with `E0251`.
- **Historical fix (`v0.6.0`, `inline_asm_arm64.zx`)**: System-register encoding mask for `mrs`/`msr` widened from `0x3FFF` to **`0x7FFF`**, preserving bit 14 (`op0`) so `mrs x0, cntvct_el0` encodes `0xD53BE040` instead of illegal `0xD533E040` on Apple Silicon.

## 5. Historical Performance Baselines (Dated, Non-Guaranteed)

> Copied from dated historical measurements in the compiler repo to document optimization decisions. Hardware, power state, and background load vary widely — re-measure locally with `zynxc build --timings --profile <trace.zprof>` and `zxprof`.

### 5.1 Phase F Dirty-List Reset (Windows x64, `2026-12-21`)

Replaced `O(F·N)` full clears of `xg_sym_off`/`xg_defer_base` per function with dirty-list tracking:

| Stage | Before (after Phase D+E) | After (Phase F, 3× median / range) | Delta |
| --- | ---: | ---: | ---: |
| `load+parse` | `614.3 ms` | `586.9 ms` (`582.3–618.7`) | `-4.5%` |
| `sema` | `221.0 ms` | `215.9 ms` (`215.5–217.0`) | `-2.3%` |
| `codegen` | `1,290.9 ms` | **`624.5 ms`** (`620.2–627.7`) | **`-51.6%` (`2.07×`)** |
| `emit` | `191.4 ms` | `162.8 ms` (`159.7–184.1`) | `-14.9%` |
| **Total** | **`2,317.8 ms`** | **`1,608.3 ms`** (`1,585.8–1,621.7`) | **`-30.6%`** |

### 5.2 `matmul_1024` (`--unchecked`) & `poll_echo` Measurements

| Benchmark | Date | Platform / Mode | Before | After | Delta |
| --- | --- | --- | ---: | ---: | ---: |
| `matmul_1024` | `2026-12-21` | Windows x64 (mini-LSRA, 3× median) | `105,163 ms` | **`1,510 ms`** (`1,354–1,561`) | `69.6×` |
| `matmul_1024` | `2026-12-21` | Linux x64 VM (mini-LSRA, 3× median) | — | **`1,380 ms`** (`1,371–1,386`) | — |
| `matmul_1024` | `2026-12-23` | Windows x64 re-check (post resource-safety) | — | `1,585 ms` | Parity |
| `poll_echo` (10,000 IOCP events) | `2026-12-23` | Windows x64 (`std/sync/poll` prototype) | — | **`56.3 ms`** (`56.2862 ms`) | — |
| `matmul_1024` | `2026-12-24` | macOS ARM64 (`X19`–`X28` / `-O`) | `3,674 ms` (5 GPR `-O0`) | **`199 ms`** (`-O0`: `216 ms`) | **`18.5×`** |
| `matmul_1024` binary size | `2026-12-24` | macOS ARM64 (`-O`) | `165,953 B` | **`83,393 B`** | **`-49.7%`** |

### 5.3 `opt.zx` O(1) Epoch Speedup (`0.6.0-alpha.3` Baseline, Windows x64, `2026-12-25`, 3× Median)

| Level | `opt` Before | `opt` After | `opt` Delta | `total` Before | `total` After | Artifact Size (Before → After) |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| `-O0` | `0.0 ms` | `0.0 ms` | — | `2,261.5 ms` | `2,246.2 ms` | `3,321,344 → 3,336,192 B` |
| `-O1` | `128.1 ms` | `135.2 ms` | `+5.5%` | `2,338.6 ms` | `2,354.1 ms` | `3,042,816 → 3,055,616 B` |
| `-O2` | `539.6 ms` | **`410.7 ms`** | **`-23.9%`** | `2,740.8 ms` | `2,677.7 ms` | `2,995,200 → 3,007,488 B` |
| `-O3` | `1,377.4 ms` | **`1,050.2 ms`** | **`-23.8%`** | `3,583.6 ms` | `3,429.7 ms` | `2,992,128 → 3,004,416 B` |

> Post-change 3-stage bootstrap fixed point: `sha256(zynxc_2) == sha256(zynxc_3)` = `adb20fa5716fb123e3bff1c3c9768be72b5794ad8cc1f8b19bf7b1a43e6594e1`.

### 5.4 `v0.7.0` Architecture Highlights & Windows x64 + WASM32 Snapshot (`2026-12-31`, 10 Targets)

- **Library-mode pruning & self-contained `panic_loc`**: `--emit=obj` and `--lib=static|dynamic` prune unused implicit prelude and transitive dependencies across `-O0`–`-O3`, emitting self-contained exit-`101` `panic_loc` stubs on x64 and ARM64 (resolving `E0402`).
- **DWARF & `ZXB1` integrity**: x64, ARM64 (incl. ZIR), and Thumb-2 record function-header line entries at entry offset; `ast_bin.zx` snapshots and restores `EX_ENUM` (`alias::fn` / `alias::CONST` / `alias::Class`) before `ZXB1` emission so precompiled packages retain module qualification.
- **WASM `TypeInfo` / `EX_IS`**: populates 24-byte `TypeInfo` and walks parent chains for `is` class/interface checks; Zynx101's inline runner executes via a shared Web Worker and renders results directly (no `<iframe>`).
- **Source size**: `compiler_zx/` `76,376` `.zx` lines; `std/` `12,846` `.zx` lines (38 `.zx` modules / 49 files).

| Metric (Intel Core Ultra 9 275HX / `31.4 GiB` RAM / Node.js `v24.13.0`) | `-O0` | `-O1` | `-O2` | `-O3` |
| --- | ---: | ---: | ---: | ---: |
| Self-compile `compiler_zx/main.zx` (3× median) | `5,667.2 ms` | `6,109.0 ms` | `6,953.8 ms` | `7,920.5 ms` |
| Self-compiled `zynxc.exe` size | `6,846,976 B` | `6,281,216 B` | `6,195,200 B` | `6,196,224 B` |
| Peak working set | `178.7 MiB` | `178.1 MiB` | `178.1 MiB` | `178.0 MiB` |
| `matmul_1024` (`--unchecked`, 5× median) | `1,311 ms` | `1,302 ms` | `1,304 ms` | `1,303 ms` |
| `001_hello.zx` (Win64) | `53,248 B` | `49,664 B` | `15,360 B` | `15,360 B` |

- `poll_echo.zx` (IOCP `10,000` events, `-O2`): **`22.0 ms`** median; `001_hello.zx` WASM32 `-O2`: `wasm32-browser` **`1,875 B`**, `wasm32-wasi` **`1,963 B`**; `zynxc.wasm` `-O2`: `6,086,591 B` (`4.5 ms` module compile, `14.0 ms` warm median `hello.zx` compile).
