# Zynx101

[中文](index.md) | [English](index.en.md) | [SUMMARY](SUMMARY.md) | [Glossary](en/glossary.md)

**Built for readers with basic programming experience who want to dive deep into systems programming. Brand new? Follow the Quick Start route (starting at Chapter 0).**

**Zynx101** is a systems programming tutorial for Zynx (CC-BY-4.0) with no dependencies beyond the `zynxc` compiler and its external `std/` directory. It walks from your first native binary to memory byte layouts, monomorphization, `defer`/RAII, atomics and threads, raw syscall networking, C ABI trampolines, and compiler optimization case studies.

[Start Chapter 0 (Quick Start) →](en/00-quick-start.md){ .zynx-cta-primary } [Download & Install](#install){ .zynx-cta-secondary }

More entry points: [Full 25 Chapters (start at Ch 1)](en/01-first-program.md) · [8-Lesson Fast Track](#fast-track) · [Glossary](en/glossary.md) · [Report an Issue](https://github.com/Zynx-Projects/Zynx101/issues)

---

## Fast-Track Route (Recommended for Newcomers, 8 Lessons) { #fast-track }

Don't want to read all 25 chapters up front? Follow this path and read only the **`Core`** sections to write a working file-reading CLI program quickly.

| Order | Chapter | Read Only | Outcome |
| --- | --- | --- | --- |
| 1 | [00 Quick Start](en/00-quick-start.md) | Whole page (~3 min) | Install `zynxc` and run Hello World |
| 2 | [02 Values, Types & Expressions](en/02-values-types-and-expressions.md) | `Core` sections | Declare variables, primitives, expressions |
| 3 | [04 Control Flow](en/04-control-flow-and-expressions.md) | `Core` sections | Write `if`, `while`, `for`, expression blocks |
| 4 | [07 Functions & Arguments](en/07-functions-overloads-and-ergonomics.md) | `Core` sections | Split code into functions with default/named args |
| 5 | [09 Struct Basics](en/09-structs-pointers-and-layout.md) | `Core` sections (skip raw pointers & `@repr(C)` for now) | Group fields into `struct` types |
| 6 | [10 Slices & Strings](en/10-slices-strings-and-utf8.md) | `Core` sections | Work with UTF-8 strings and slices |
| 7 | [06 `Option` / `Result` & `try`](en/06-option-result-and-try.md) | `Core` sections | Handle errors explicitly with types |
| 8 | [19 Files & Paths](en/19-os-fs-dir-process-and-time.md) | `Core` sections | Read/write files and join paths |
| *(Optional capstone)* | [23 CLI Word-Count Capstone](en/23-diagnostics-and-capstone.md) | `Core` sections | Combine everything into a small CLI tool |

> All other chapters (`01`, `03`, `05`, `08`, `11`–`18`, `20`–`22`, `24`–`25`, and Appendices A–D) are marked **Advanced — read on demand**.

---

## Installing Zynx (First Run) { #install }

This tutorial repository does not bundle compiler binaries.

1. Download a **native installer** or **portable archive** (plus `SHA256SUMS.txt`) from [Zynx Releases](https://github.com/Zynx-Projects/Zynx/releases):
    - **Native installers (recommended; configure `PATH` automatically)**:
        - Windows x64: `zynx-<ver>-windows-x64-setup.exe` (NSIS, Per-User / All-Users modes; optional `ZYNX_STD_DIR` checked by default for bare `cmd.exe` calls)
        - macOS Apple Silicon (ARM64): `zynx-<ver>-macos-arm64.pkg` (installs to `/usr/local/lib/zynx/{bin,std}` with wrappers in `/usr/local/bin/*`; if Gatekeeper blocks an unsigned package, right-click → Open or run `xattr -d com.apple.quarantine zynx-<ver>-macos-arm64.pkg`, or install via `sudo installer -pkg zynx-<ver>-macos-arm64.pkg -target /`)
        - Linux x64 (Debian/Ubuntu): `zynx_<pkg_ver>_amd64.deb` (installs to `/usr/lib/zynx/{bin,std}` with wrappers in `/usr/bin/*`; pre-release `-` maps to `~`)
        - Linux x64 (Fedora/RHEL): `zynx-<pkg_ver>-1.x86_64.rpm` (same layout as `.deb`; pre-release `-` maps to `~`)
    - **Portable archives**:
        - Windows x64: `zynx-<ver>-windows-x64.zip`
        - Linux x64: `zynx-<ver>-linux-x64.tar.gz`
        - macOS Apple Silicon (ARM64): `zynx-<ver>-macos-arm64.tar.gz`
2. Verify SHA-256 (recommended):
    - Windows: `Get-FileHash <installer-or-archive> -Algorithm SHA256`
    - Linux / macOS: `sha256sum -c SHA256SUMS.txt` (or `shasum -a 256`)
3. For **portable archives**, extract keeping `std/` beside `zynxc` (and `zxtest`/`zxfmt`/`zxdoc`/`zxdb`/`zxprof`), then add the directory to `PATH`; if `std/` lives elsewhere, pass `--std-dir <dir>` or set `ZYNX_STD_DIR`. While no official package server exists, `zxpkg` is omitted from default user installs and portable archives (still built from source and tested in CI). **`PATH` precedence**: if both a portable copy and a `.deb`/`.rpm`/`.pkg` install are on `PATH`, whichever entry comes first wins.
4. **Cold-checkout source bootstrap note**: `bootstrap/stage0/` binaries are gitignored and not committed. To bootstrap from source, download `stage0-zynxc-<target>` from Releases into `bootstrap/stage0/` (or pass `--stage0 <path>` / `ZYNX_STAGE0`).
5. Verify:

```text
zynxc --version
zynxc run hello.zx
```

---

## Full Learning Path (6 Parts, 25 Chapters + Appendices) { #full-path }

| Part | Chapters | Audience | Est. Time | Topics |
| --- | --- | --- | --- | --- |
| **Start** | [00](en/00-quick-start.md) | First run / newcomers | 3 min | Install `zynxc`, run and edit Hello World |
| **Part I: Foundations & Value Model** | [01](en/01-first-program.md)–[04](en/04-control-flow-and-expressions.md) | Experienced / coming from C, Rust, Go | 2–3 hrs | Compile model & `main`, primitive/fixed-width types (`03` advanced), precedence traps, control flow & `goto` |
| **Part II: Type System & Abstraction** | [05](en/05-enums-match-and-any.md)–[10](en/10-slices-strings-and-utf8.md) | After Part I | 4–5 hrs | `enum`/`match`/`any` (`05` advanced), `Option`/`Result`/`try`/`!!`, overloads & named args, generics (`08` advanced), `@repr(C)`, slices & UTF-8 |
| **Part III: Resources, OOP & Functional** | [11](en/11-closures-and-scope-helpers.md)–[13](en/13-classes-interfaces-and-oop.md) | Advanced / on demand | 2–3 hrs | Closure captures & `W0202`, `defer`/RAII, `class`/interfaces/`virtual`/branch `delete` checks |
| **Part IV: Memory, Collections & Math** | [14](en/14-memory-alloc-and-arena.md)–[17](en/17-math-complex-and-matrix.md) | Advanced / systems & numeric | 3–4 hrs | L0–L2 memory & `Arena`, `Rc`/`Arc`, generic collections & JSON, `Complex`/`Matrix` |
| **Part V: Modules, OS, Concurrency & Net** | [18](en/18-modules-manifests-and-packages.md)–[22](en/22-networking-with-std-net.md) | Advanced / apps & services | 4–5 hrs | `.zm`/`std_hash`, files/process/time, `std/ffi`, threads/atomics/data races, TCP streams & UDP |
| **Part VI: Engineering, Toolchain & Security** | [23](en/23-diagnostics-and-capstone.md)–[25](en/25-crypto-and-rand.md) | End-to-end / on demand | 3–4 hrs | Error codes, `@error`, CLI word-count capstone, 6 default bundled tools (7 incl. source-only `zxpkg`) & `zxdoc`, `std/crypto` (Tier 1, `deprecated v0.6`) & `std/rand` / `std/entropy` |
| **Reference & Appendices** | [Glossary](en/glossary.md), [A](en/appendix-a-grammar-and-cli.md)–[D](en/appendix-d-internals-and-perf.md) | Quick lookup | On demand | Plain-language glossary, core grammar/CLI, error/stdlib matrix, less common syntax, internals & benchmarks |

---

## Value Semantics & Move-Only Types { #value-semantics-move-only-types }

Zynx does **not** currently implement explicit copy constructors or a Rust-style borrow checker. Assignment, passing, and returning copy values byte-for-byte, so heap/handle-owning types follow these rules:

| Type | Copy / Assign / Pass | Element / Env Drop | Safety Rule |
| --- | --- | --- | --- |
| `int` / `u8` / `i8`–`u64` / `f32` / `float` / `bool` / plain `struct` | Value copy | None | Freely copyable |
| `struct` containing `*T` | **Shallow copy** (copies pointer value) | None | Keep pointee alive and avoid double `free` |
| `str` (16B `{ptr, len}`) | Shallow slice-view copy | No auto-free | Distinguish borrowed (literals, `arg_get`, `str_trim`, `String.view()`) vs heap-owned (`read_file`/`try_read_file`/`str + str`/`json_get_str`); Windows `env_get` allocates & leaks on each call |
| `[]T` (24B `{ptr, len, cap}`) | Shallow slice-header copy | No auto-free | `!!` checks `ptr != null` only |
| `Fn(...) => R` (16B closure fat pointer) | Shallow copy of `{code_ptr, env_ptr}` | Current codegen does **not** decrement/free `env_ptr` yet (`rc=1`, `drop_fn=0`) | Immutable captures copy bytes; mutable captures box into a shared heap cell; escaping `this` warns `W0202` |
| Classes with `~Class()` (`String`, `StringBuilder`, `Vec<T>`, `Deque<T>`, `RingBuf<T>`, `HashMap<K, V>`, `Matrix`, `Arena`, `TcpStream`, `TcpListener`, `UdpSocket`, `Lock`) | **Treat as Move-Only** (compiler does not yet reject value copies—copying causes double-free!) | Frees main buffer/handle only; **`Vec`/`Deque`/`RingBuf`/`HashMap`/`Arena` do NOT invoke element `~T()`** | Pass/share by `*T` pointer; do not copy by value |
| `Rc<T>` / `Arc<T>` | **Clone via `Rc<T>(r.share())` / `Arc<T>(a.share())` only** | Frees `T` bytes only; **does NOT run nested destructors inside `T`** | Plain `Rc<T> b = a;` causes double decrement; do not store owning RAII fields directly inside `T` |

---

## Version Matrix { #versions }

> **Version Notice (2026-12-23)**: This tutorial is aligned with **Zynx `v0.5.0`** (covering `v0.4.0` `try { ... }` blocks, `import ... as alias;` / `alias::name`, `std/entropy` split, and `std/crypto` deprecation notice, plus `v0.5.0` `0b`/`0o`/single-byte char/`INT_MIN` literals, `dl_error()`, located `panic` + `ZYNX_BACKTRACE`, `Rc::tryGet`/`Arc::tryGet`, `zxfmt --recursive`, `--strict` `W0204` + `@allow("unwrap")`, `@dep`/`@bind`/`ZYNXLOCK2` SHA-256 + `--no-dep-lock`, `zxpkg` omitted from default installs, and `TRADEMARK.md` / `CHANGELOG.md`).

| Tutorial Revision | Target Compiler | Public Release | Key Differences |
| --- | --- | --- | --- |
| `2026-12-23` (current) | `0.5.0` | `v0.5.0` | Combined `v0.4.0` + `v0.5.0`: `try { ... }` blocks, `import ... as alias;` / `alias::name`, 29 `.zx` `std/` modules (30 files with `std.zm`, `std/entropy.zx` split, `std/crypto` etc. deprecated v0.6); `0b`/`0o`/`'a'`/`-9223372036854775808`, `dl_error()` (non-thread-safe global slot), located `panic` (`at <rel-file>:<line>`, `ZYNX_BACKTRACE`), `Rc::tryGet`/`Arc::tryGet`, `zxfmt --recursive`, `W0204`+`@allow("unwrap")`, `@dep`/`@bind`/`ZYNXLOCK2` (real SHA-256 replacing FNV-1a); default packages ship 6 core tools (no `zxpkg`); `TRADEMARK.md` & `CHANGELOG.md` |
| `2026-12-22` (historical) | `0.3.0` | `v0.3.0` | Native installers (NSIS / `.pkg` / `.deb` / `.rpm`), `std/crypto` (Tier 1), `std/rand` + `deviceRandom*`, dual license `MIT OR Apache-2.0` |
| `2026-12-22` (historical) | `0.2.3` | `v0.2.3` | `W0202`, branch-merged `delete` checking, and Linux `mmap` OOM returning `null` (`0.2.2` already included `std/net`, `std/ffi`, `@error("EUXXX")`, unified `printf`, and `W0201`) |

## What This Tutorial Covers, Scope & Links { #about }

- **Under-the-hood view & comparisons**: Most chapters include diagrams (ASCII/Mermaid), execution traces, troubleshooting tables, and C / Rust / Kotlin comparisons. Appendix A is a core grammar summary; the authoritative full grammar lives in the compiler repo's `docs/grammar.md`.
- **Coverage**: **Chapter 0 + 6 parts, 25 chapters, Glossary, and 4 reference appendices** covering all 43 keywords, fixed-width types, `@repr(C)`, generics, `try`, `!!`, default/named args, `this` extension functions, `Fn` closures, `class`/`interface`/vtable, `Arena`, `Rc`/`Arc`, generic collections, `std/ffi`, `std/net`, native installers, `std/crypto` (Tier 1), `std/rand` (29 `.zx` `std/` modules, 30 files with `std.zm`), toolchain maturity, and the `matmul_1024` speedup case study.
- **Verification scope**: `scripts/check_docs.{ps1,sh}` checks 1:1 bilingual file parity, relative links, and compiles every **complete ```` ```zynx ```` block containing `fn main(`** (partial snippets, exercise prompts, and intentional error examples are excluded).
- **Links**: [Zynx Compiler Repo](https://github.com/Zynx-Projects/Zynx) · [Releases](https://github.com/Zynx-Projects/Zynx/releases) · [Zynx101 Repo](https://github.com/Zynx-Projects/Zynx101) · [Report an Issue](https://github.com/Zynx-Projects/Zynx101/issues)

## Verifying Examples Locally { #verify-locally }

Requires a local `zynxc` binary and matching `std/` directory:

```powershell
# Windows
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>"

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>"
```

## License { #license }

Licensed under [CC-BY-4.0](LICENSE).

> **Compiler license note**: Starting in `v0.3.0`, the Zynx compiler toolchain and standard library are dual-licensed under `MIT OR Apache-2.0`, with an explicit output clarification: programs compiled with `zynxc`, including any standard library code incorporated into them, are not subject to that license and may be distributed under any terms, without attribution.
