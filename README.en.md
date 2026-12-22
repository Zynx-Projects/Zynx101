# Zynx101

[中文](README.md) | [English](README.en.md) | [SUMMARY](SUMMARY.md) | [Glossary](en/glossary.md)

**Built for readers with basic programming experience who want to dive deep into systems programming. Brand new? Follow the Quick Start route (starting at Chapter 0).**

**Zynx101** is a systems programming tutorial for Zynx (CC-BY-4.0) with no dependencies beyond the `zynxc` compiler and its external `std/` directory. It walks from your first native binary to memory byte layouts, monomorphization, `defer`/RAII, atomics and threads, raw syscall networking, C ABI trampolines, and compiler optimization case studies.

[Start Chapter 0 (Quick Start) →](en/00-quick-start.md){ .zynx-cta-primary } [Download & Install](#install){ .zynx-cta-secondary }

More entry points: [Full 24 Chapters (start at Ch 1)](en/01-first-program.md) · [8-Lesson Fast Track](#fast-track) · [Glossary](en/glossary.md) · [Report an Issue](https://github.com/Zynx-Projects/Zynx101/issues)

---

## Fast-Track Route (Recommended for Newcomers, 8 Lessons) { #fast-track }

Don't want to read all 24 chapters up front? Follow this path and read only the **`Core`** sections to write a working file-reading CLI program quickly.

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

> All other chapters (`01`, `03`, `05`, `08`, `11`–`18`, `20`–`22`, `24`, and Appendices A–D) are marked **Advanced — read on demand**.

---

## Installing Zynx (First Run) { #install }

This tutorial repository does not bundle compiler binaries.

1. Download the archive for your platform (plus `SHA256SUMS.txt`) from [Zynx Releases](https://github.com/Zynx-Projects/Zynx/releases):
    - Windows x64: `zynx-<ver>-windows-x64.zip`
    - Linux x64: `zynx-<ver>-linux-x64.tar.gz`
    - macOS Apple Silicon (ARM64): `zynx-<ver>-macos-arm64.tar.gz`
2. Verify SHA-256 (recommended):
    - Windows: `Get-FileHash zynx-<ver>-windows-x64.zip -Algorithm SHA256`
    - Linux / macOS: `sha256sum -c SHA256SUMS.txt` (or `shasum -a 256`)
3. Extract keeping `std/` beside `zynxc` (and `zxtest`/`zxfmt`/`zxdoc`/`zxdb`/`zxprof`/`zxpkg`), then add the directory to `PATH`; if `std/` lives elsewhere, pass `--std-dir <dir>` or set `ZYNX_STD_DIR`.
4. **Cold-checkout source bootstrap note**: `bootstrap/stage0/` binaries are gitignored and not committed. To bootstrap from source, download `stage0-zynxc-<target>` from Releases into `bootstrap/stage0/` (or pass `--stage0 <path>` / `ZYNX_STAGE0`).
5. Verify:

```text
zynxc --version
zynxc run hello.zx
```

---

## Full Learning Path (6 Parts, 24 Chapters + Appendices) { #full-path }

| Part | Chapters | Audience | Est. Time | Topics |
| --- | --- | --- | --- | --- |
| **Start** | [00](en/00-quick-start.md) | First run / newcomers | 3 min | Install `zynxc`, run and edit Hello World |
| **Part I: Foundations & Value Model** | [01](en/01-first-program.md)–[04](en/04-control-flow-and-expressions.md) | Experienced / coming from C, Rust, Go | 2–3 hrs | Compile model & `main`, primitive/fixed-width types (`03` advanced), precedence traps, control flow & `goto` |
| **Part II: Type System & Abstraction** | [05](en/05-enums-match-and-any.md)–[10](en/10-slices-strings-and-utf8.md) | After Part I | 4–5 hrs | `enum`/`match`/`any` (`05` advanced), `Option`/`Result`/`try`/`!!`, overloads & named args, generics (`08` advanced), `@repr(C)`, slices & UTF-8 |
| **Part III: Resources, OOP & Functional** | [11](en/11-closures-and-scope-helpers.md)–[13](en/13-classes-interfaces-and-oop.md) | Advanced / on demand | 2–3 hrs | Closure captures & `W0202`, `defer`/RAII, `class`/interfaces/`virtual`/branch `delete` checks |
| **Part IV: Memory, Collections & Math** | [14](en/14-memory-alloc-and-arena.md)–[17](en/17-math-complex-and-matrix.md) | Advanced / systems & numeric | 3–4 hrs | L0–L2 memory & `Arena`, `Rc`/`Arc`, generic collections & JSON, `Complex`/`Matrix` |
| **Part V: Modules, OS, Concurrency & Net** | [18](en/18-modules-manifests-and-packages.md)–[22](en/22-networking-with-std-net.md) | Advanced / apps & services | 4–5 hrs | `.zm`/`std_hash`, files/process/time, `std/ffi`, threads/atomics/data races, TCP streams & UDP |
| **Part VI: Engineering & Toolchain** | [23](en/23-diagnostics-and-capstone.md)–[24](en/24-toolchain-style-and-docs.md) | End-to-end / on demand | 2–3 hrs | Error codes, `@error`, CLI word-count capstone, 7-tool maturity & `zxdoc` |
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

> **Version Notice (2026-12-22)**: This tutorial is aligned with public Release **Zynx `v0.2.3`** (uniform Linux `mmap` OOM returning `null`, branch-merged `delete` checking, and escaping-`this` warning `W0202`). Differences from `v0.2.2` remain noted where helpful for readers on older binaries.

| Tutorial Revision | Target Compiler | Public Release | Key Differences |
| --- | --- | --- | --- |
| `2026-12-22` (current) | `0.2.3` | `v0.2.3` | Aligned with `v0.2.3` Release: `W0202`, branch-merged `delete` checking, and Linux `mmap` OOM returning `null` (`0.2.2` already included `std/net`, `std/ffi`, `@error("EUXXX")`, unified `printf`, and `W0201`) |

## What This Tutorial Covers, Scope & Links { #about }

- **Under-the-hood view & comparisons**: Most chapters include diagrams (ASCII/Mermaid), execution traces, troubleshooting tables, and C / Rust / Kotlin comparisons. Appendix A is a core grammar summary; the authoritative full grammar lives in the compiler repo's `docs/grammar.md`.
- **Coverage**: **Chapter 0 + 6 parts, 24 chapters, Glossary, and 4 reference appendices** covering all 43 keywords, fixed-width types, `@repr(C)`, generics, `try`, `!!`, default/named args, `this` extension functions, `Fn` closures, `class`/`interface`/vtable, `Arena`, `Rc`/`Arc`, generic collections, `std/ffi`, `std/net`, toolchain maturity, and the `matmul_1024` speedup case study.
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
