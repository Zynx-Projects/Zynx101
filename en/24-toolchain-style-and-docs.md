# Chapter 24: Standalone Toolchain, Style Guide and `zxdoc`

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 23](23-diagnostics-and-capstone.md).
- **Goals**:
  1. Use the pure-Zynx toolchain (6 core tools ship in default installers: `zynxc`, `zxfmt`, `zxdoc`, `zxdb`, `zxprof`, `zxtest`; **`zxpkg` is omitted from default installers** and kept in source builds/CI).
  2. Follow Zynx's recommended naming conventions while respecting the "style never breaks compilation" rule.
  3. Write structured `//!`/`///` doc comments and tagged engineering markers (`// SAFETY:`, `// BOOTSTRAP:`, `// TODO(phase-X):`).

---

## 2. Standalone Toolchain Overview `Core` { #toolchain-overview }

Zynx `0.5.0` ships a pure-Zynx toolchain with zero Python / Node / LLVM / GCC runtime dependencies (while no official package server exists, default installers and portable archives ship the **6 core tools only, omitting `zxpkg`**):

| Tool | Purpose | Key Commands |
| --- | --- | --- |
| **`zynxc`** | Compiler / runner / packer | `build`, `run`, `lex`, `parse` |
| **`zxfmt`** | Lossless CST formatter | `zxfmt <path...>`, `--write`, `--check`, `--verify`, `--recursive`/`-r` (multi-path & recursive since `0.5.0`; dir without `-r` exits `2`) |
| **`zxdoc`** | Doc extractor, exporter & marker checker | `zxdoc <file\|dir> -o <out> [--format md\|txt\|html] [--all]`, `--symbol <name>`, `--check`, `--deny-missing`, `--check-markers` (**single** path per call) |
| **`zxdb`** | DWARF v4 debugger / symbolizer | `inspect`, `symbols`, `addr2line`, `run [--break <sym>]`, `dap` |
| **`zxprof`** | `ZPROF1` trace analyzer | `chrome`, `flamegraph`, `summary` |
| **`zxpkg`** *(not in default installers)* | Packages & `ZYNXLOCK2` lock (source/CI only) | `init`, `build`, `pack`, `lock`, `verify` |
| **`zxtest`** | Test suite & `///` doctest runner | `zxtest [--fixed-point]` |

### Typical Daily Workflow

```text
zynxc build --strict -g --timings --profile app.zprof src/main.zx -o app
zxprof summary app.zprof
zxprof flamegraph app.zprof > app.folded
zxdb inspect app
zxdb addr2line app 0x401230
zxfmt --check src/main.zx src/util.zx
zxfmt --recursive --check src/
zxdoc --check src
zxdoc --check-markers src
zxdoc src -o docs_api --format html
zxdoc std/arena.zx --symbol Arena::reset
# Source-built zxpkg only (omitted from default user installers):
zxpkg init mytool && zxpkg build --dir mytool && zxpkg lock --dir mytool --lock mytool/zynx.lock && zxpkg verify --lock mytool/zynx.lock
```

> Note: Since `0.5.0`, `zxfmt` accepts multiple paths and `--recursive` / `-r` (passing a directory without `-r` exits `2`); `zxdoc` still accepts a **single** `<file|dir>` per call. `zxpkg` is omitted from default user installers while no official package server exists.

---

## 3. Recommended Naming & Zero Style-Errors Policy `Core` { #code-style }

| Construct | Recommended Style | Example |
| --- | --- | --- |
| Locals, params, fields | `camelCase` | `byteCount`, `readyFlag` |
| Functions, methods | `camelCase` | `readTextInto`, `allocArray` |
| Constants (global `val`) | `UPPER_SNAKE` | `OS_WINDOWS`, `MAX_RETRY` |
| `class` / `interface` / `struct` / `enum` / variant | `PascalCase` | `StringBuilder`, `IoError::NotFound` |
| Type parameters | Single uppercase or short `PascalCase` | `T`, `K`, `V`, `Elem` |
| Files / modules | `snake_case` | `std/arena`, `my_app` |

Style rules are conventions and optional lints—the compiler never rejects valid code for naming or formatting.

### L0 / L1 / L2 Layering
- **L0**: ~40 built-in `@extern("native")` primitives.
- **L1**: Thin 1:1 wrappers preserving C-level precision.
- **L2**: Ergonomic helpers returning `Result<T, E>` or RAII classes.

---

## 4. 4 Comment Tiers & `zxdoc` Contract `Optional` { #zxdoc-comments }

| Syntax | Purpose | Extracted? |
| --- | --- | --- |
| `// ...` | Line comment (explain *why*, not *what*) | No (preserved by `zxfmt`) |
| `/* ... */` | Block comment (arbitrary **nesting**; `E0002` if unclosed) | No (preserved by `zxfmt`) |
| `/// ...` / `/** ... */` | Outer doc comment (immediately above decl, **no blank line**) | **Yes** |
| `//! ...` | Module doc comment (at top of file) | **Yes** |

- `////`+ lines, `/*** ... ***/` banners, and empty `/**/` blocks are treated as ordinary comments, not docs.
- Standard Markdown H1 sections: `# Parameters`, `# Returns`, `# Traps`, `# Safety`, `# Ownership`, `# ABI`, `# Example`.

```zynx
//! Minimal math helper module demonstrating zxdoc conventions.

/// Computes the inclusive midpoint between `lo` and `hi` without signed overflow.
///
/// # Parameters
/// - `lo`: lower bound (`lo <= hi` expected).
/// - `hi`: upper bound.
///
/// # Example
/// ```zynx
/// int m = midpoint(10, 20);
/// if m != 15 { return 1; }
/// ```
pub fn midpoint(int lo, int hi) => int {
    // Avoid `(lo + hi) / 2` overflowing for large positive integers.
    return lo + (hi - lo) / 2;
}

fn main() => int {
    return if midpoint(10, 20) == 15 { 0 } else { 1 };
}
```

Expected output: *(no stdout; exits with `0` — this example demonstrates `zxdoc` comment tiers)*

### Engineering Markers (`--check-markers`)
- `// SAFETY: ...` — justify raw pointer derefs, `@extern` calls, manual `free`/`delete`, or `--unchecked` assumptions.
- `// BOOTSTRAP: ...` — explain seed-compiler compatibility workarounds.
- `// TODO(phase-X): ...` — **bare `TODO` is forbidden**; attach a roadmap tag and clear it when closing the phase.
- `// FIXME(tag): ...` — **bare `FIXME` is forbidden**; same rule.

---

## 5. Continue to Chapter 25 `Optional` { #wrap-up }

Continue to Chapter 25 for pure-Zynx cryptography and randomness (`std/entropy` and `std/rand` stay in `std/` long-term; `std/crypto` is marked `deprecated (v0.6)` for planned extraction in `v0.7`), or keep the appendices handy:
- [Chapter 25: Cryptography (`std/crypto`) and Randomness (`std/rand`)](25-crypto-and-rand.md)
- [Appendix A: Grammar, Keywords, Precedence and CLI Reference](appendix-a-grammar-and-cli.md)
- [Appendix B: Complete Error Codes and Stdlib Matrix](appendix-b-errors-and-stdlib-matrix.md)
- [Appendix C: Less Common Syntax and C-Style Freedom](appendix-c-less-common-syntax.md)
- [Appendix D: 0.5.0 Compiler Internals and Performance Case Study](appendix-d-internals-and-perf.md)

---

## Supplement: Toolchain Maturity, Install, Naming & Next Steps `Deep Dive` { #supplement-notes }

| Tool | Maturity / Current Limits |
| --- | --- |
| `zynxc` | Core self-hosted compiler (PE32+ / static ELF64 / Mach-O) |
| `zxtest` | Stable repo runner (`--fixed-point`, `///` doctests) |
| `zxfmt` | Usable (lossless CST formatter; `--check`, multi-path and `--recursive`/`-r` since `0.5.0`) |
| `zxdoc` | Usable (`--check-markers .` works as a CI gate) |
| `zxdb` | Early usable (DWARF v4 inspect, `addr2line`, basic `run`/DAP) |
| `zxprof` | Early usable (`flamegraph` outputs folded text, not SVG) |
| `zxpkg` | Early usable (no central registry; since `0.5.0`, `ZYNXLOCK2` uses real **SHA-256** and `zxpkg lock` `dep:<alias>=<sha256>`; omitted from default user installs while no official package server exists) |

- **Install & naming**: Native installers (NSIS / `.pkg` / `.deb` / `.rpm`) and portable archives ship the 6 core tools by default (omitting `zxpkg`; all 7 tools remain built from source and tested in CI). Opt-in gates (`--strict`, `zxfmt --check`) fail on purpose; default mode keeps C-style freedom. New L2 APIs use `camelCase` alongside legacy `snake_case` L0/L1 APIs.
- **CI & CLI examples**:

```bash
# Multi-path and recursive formatting checks (directory without -r/--recursive exits 2)
zxfmt --check src/a.zx src/b.zx
zxfmt --recursive --check src/

# Marker checks, API docs export, and symbol lookup
zxdoc --check-markers .
zxdoc std/rc.zx -o build/docs --format md
zxdoc std/rc.zx --symbol tryGet

# Dependency lock verification (source-built zxpkg)
zxpkg lock --dir . --lock zynx.lock
zxpkg verify --dir . --lock zynx.lock
```

- **Next steps**: Track updates at [Zynx](https://github.com/Zynx-Projects/Zynx) or report tutorial fixes at [Zynx101 Issues](https://github.com/Zynx-Projects/Zynx101/issues).
---

## `v0.6` Preview Update: Optimization Tiers, Pure-Zynx Verifier & Hardening `Deep Dive` { #v06-preview-toolchain }

- **Four optimization tiers**: `-O0` (default; `-g` forces `-O0`), `-O1`, `-O2` (`-O`), and `-O3` (fixed-width/float const-prop, pure leaf inlining, peepholes, and extended regalloc).
- **Pure-Zynx binary format verifier** (`lib/zynx_binfmt/verify.zx`): zero-Python verifier covering ELF64, PE32+ (incl. ASLR/`.reloc`), COFF64, Mach-O 64 (incl. page-level `LC_CODE_SIGNATURE` SHA-256), static archives, `ZPX1` `.zp`, and `ZXA1`. Run via `zxtest --opt --binfmt-verify` or `zxtest --verify-binfmt`.
- **Hardening**: PE32+ enables `DYNAMIC_BASE | HIGH_ENTROPY_VA` (`0x8160`) with `.reloc`; ELF64 emits non-executable `PT_GNU_STACK` (`RW`).
- **`zxdoc --check-markers`**: skips `.git`, `target`, `tests/invalid`, and `differential/invalid` during directory recursion while still failing direct checks with exit code `1`.
