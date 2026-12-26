# Zynx101

[中文](index.md) | [English](index.en.md) | [Official Packages](en/packages/index.md) | [SUMMARY](SUMMARY.md) | [Glossary](en/glossary.md)

<!-- REMOVE-AT-RELEASE: beta-notice -->
> **Preview Notice (`v0.6.0-beta.1` + `main` preview)**: These pages cover Zynx `0.6.0-beta.1` plus unreleased `main` preview features (`std/` extraction, `E0248`, `ZIR`, and `async`/`await`). **Beta / preview content is for preview only; some features and APIs may change or be removed before the stable release.** Switch to the [Stable (`v0.5.0`) snapshot](stable/index.en.md) for the released baseline.
<!-- /REMOVE-AT-RELEASE: beta-notice -->

**Built for readers with basic programming experience who want to dive deep into systems programming. Brand new? Follow the Quick Start route (starting at Chapter 0).**

**Zynx101** is a systems programming tutorial for Zynx (CC-BY-4.0) with no dependencies beyond the `zynxc` compiler and its external `std/` directory. It walks from your first native binary to memory byte layouts, monomorphization, `defer`/RAII, atomics and threads, raw syscall networking, C ABI trampolines, and compiler optimization case studies.

[Start Chapter 0 (Quick Start) →](en/00-quick-start.md){ .zynx-cta-primary } [Download & Install](#install){ .zynx-cta-secondary }

More entry points: [Full 25 Chapters (start at Ch 1)](en/01-first-program.md) · [Official Packages (`Zynx-Packages`)](en/packages/index.md) · [8-Lesson Fast Track](#fast-track) · [Glossary](en/glossary.md) · [Report an Issue](https://github.com/Zynx-Projects/Zynx101/issues)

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
| **Part IV: Memory, Collections & Math** | [14](en/14-memory-alloc-and-arena.md)–[17](en/17-math-complex-and-matrix.md) | Advanced / systems & numeric | 3–4 hrs | L0–L2 memory, `Arena::registerDrop`, recursive `Rc`/`Arc` + `Weak`, container element drops, scalar math (`Complex`/`Matrix` moved to [`zx-matrix`](en/packages/zx-matrix.md)) |
| **Part V: Modules, OS, Concurrency & Net** | [18](en/18-modules-manifests-and-packages.md)–[22](en/22-networking-with-std-net.md) | Advanced / apps & services | 4–5 hrs | `.zm`/`alias::Type`/`.zp` `@dep`, files/process/time, `openLibResult`, `Channel<T>`/`std/poll`/`async`/`await` + `Reactor` (preview), TCP/UDP (HTTP moved to [`zx-http`](en/packages/zx-http.md)) |
| **Part VI: Engineering, Toolchain & Security** | [23](en/23-diagnostics-and-capstone.md)–[25](en/25-crypto-and-rand.md) | End-to-end / on demand | 3–4 hrs | `E0248`–`E0250`, `@error`, CLI capstone, 6 default tools & pure-Zynx binfmt verifier, `-O0`–`-O3`, `std/entropy`/`std/rand` (`std/crypto` moved to [`zx-crypto`](en/packages/zx-crypto.md)) |
| **Official Packages (Menu)** | [Packages Overview](en/packages/index.md) | On demand | On demand | [`zx-crypto`](en/packages/zx-crypto.md) · [`zx-matrix`](en/packages/zx-matrix.md) · [`zx-http`](en/packages/zx-http.md) · [`zx-example`](en/packages/zx-example.md) · [`.zp` Guide](en/packages/guide.md) |
| **Reference & Appendices** | [Glossary](en/glossary.md), [A](en/appendix-a-grammar-and-cli.md)–[D](en/appendix-d-internals-and-perf.md) | Quick lookup | On demand | Plain-language glossary, core grammar/CLI (incl. `--zir`), error/`std/` matrix (29 modules), less common syntax, internals & `ZIR` overview |

---

## Value Semantics & Move-Only Types { #value-semantics-move-only-types }

Zynx does **not** currently implement explicit copy constructors or a Rust-style borrow checker. Assignment, passing, and returning copy values byte-for-byte, so heap/handle-owning types follow these rules:

| Type | Copy / Assign / Pass | Element / Env Drop | Safety Rule |
| --- | --- | --- | --- |
| `int` / `u8` / `i8`–`u64` / `f32` / `float` / `bool` / plain `struct` | Value copy | None | Freely copyable |
| `struct` containing `*T` | **Shallow copy** (copies pointer value) | None | Keep pointee alive and avoid double `free` |
| `str` (16B `{ptr, len}`) | Shallow slice-view copy | No auto-free | Distinguish borrowed (literals, `arg_get`, `str_trim`, `String.view()`) vs heap-owned (`read_file`/`try_read_file`/`str + str`/`json_get_str`/`env_get_owned`); Windows `env_get` uses a spinlock cache (Linux zero-alloc `envp`) |
| `[]T` (24B `{ptr, len, cap}`) | Shallow slice-header copy | No auto-free | `!!` checks `ptr != null` only |
| `Fn(...) => R` (16B closure fat pointer) | Shared `{code_ptr, env_ptr}` | Atomic RC + per-lambda `drop_fn` (16B ABI v1 layout unchanged) | Immutable captures copy bytes; mutable captures box into a shared heap cell; escaping `this` warns `W0202`; capturing `~Class()` without `@allow("copy")` errors **`E0248`** |
| Classes with `~Class()` (`String`, `StringBuilder`, `Vec<T>`, `Deque<T>`, `RingBuf<T>`, `HashMap<K, V>`, `Arena`, `Reactor`, `Channel<T>`, `Poller`, `TcpStream`, `TcpListener`, `UdpSocket`, `Lock`) | **Move-Only (default error `E0248`; opt out with `@allow("copy")`)** | `Vec`/`Deque`/`RingBuf`/`HashMap`/`Channel` drop elements via `dropInPlace<T>`; `Arena::registerDrop` runs LIFO callbacks | Pass/share by `*T` pointer |
| `Rc<T>` / `Arc<T>` | **Clone via `Rc<T>(r.share())` / `Arc<T>(a.share())` only** | Runs **`dropInPlace<T>` recursively** when strong count hits zero; supports **`Weak<T>` / `ArcWeak<T>`** lock-free upgrade | No cycle detector; plain `Rc<T> b = a;` triggers `E0248` or double decrement |

---

## Version Matrix { #versions }

> **Version Notice (2026-12-25 · Preview)**: This page is aligned with **Zynx `v0.6.0-beta.1` and current `main` preview features** (preview only; may change or be removed before stable release). For the released baseline, visit the [Stable `v0.5.0` snapshot](stable/index.en.md).

| Tutorial Revision | Target Compiler | Channel / Release | Key Differences |
| --- | --- | --- | --- |
| `2026-12-25` (current preview) | `0.6.0-beta.1` + `main` preview | Preview (Beta) | **Beta**: resource safety (`@allow("copy")`, closure RC/`drop_fn`, `dropInPlace<T>`, container/`Rc`/`Arc` recursive drops, `Weak`/`ArcWeak`, `Arena::registerDrop`), `Channel<T>`, `where T: Bound` (`E0249`), `std/poll`, `openLibResult`/`loadSymResult`, `-O0`–`-O3` pipeline, PE32+ ASLR / ELF64 `PT_GNU_STACK`, pure-Zynx `lib/zynx_binfmt/verify.zx`, `alias::Type`. **`main` preview**: `std/` extraction (29 `.zx` / 7,452 lines: `zx-crypto`/`zx-matrix`/`zx-http`), `W0205 -> E0248`, opt-in `ZIR` (x86-64 + ARM64, `f64`), contextual `async`/`await` + `Reactor` (`E0250`) |
| `2026-12-23` (stable snapshot) | `0.5.0` | `v0.5.0` | [Open `v0.5.0` snapshot](stable/index.en.md): `try { ... }` blocks, `import ... as alias;`, `std/entropy` split, `0b`/`0o`/`'a'`/`INT_MIN`, located `panic`, `Rc::tryGet`, `zxfmt --recursive`, `@dep`/`@bind`/`ZYNXLOCK2` SHA-256 |
| `2026-12-22` (historical) | `0.3.0` | `v0.3.0` | Native installers (NSIS / `.pkg` / `.deb` / `.rpm`), `std/crypto` (Tier 1), `std/rand` + `deviceRandom*`, dual license `MIT OR Apache-2.0` |
| `2026-12-22` (historical) | `0.2.3` | `v0.2.3` | `W0202`, branch-merged `delete` checking, and Linux `mmap` OOM returning `null` (`0.2.2` already included `std/net`, `std/ffi`, `@error("EUXXX")`, unified `printf`, and `W0201`) |

## What This Tutorial Covers, Scope & Links { #about }

- **Under-the-hood view & comparisons**: Most chapters include diagrams (ASCII/Mermaid), execution traces, troubleshooting tables, and C / Rust / Kotlin comparisons. Appendix A is a core grammar summary; the authoritative full grammar lives in the compiler repo's `docs/grammar.md`.
- **Coverage**: **Chapter 0 + 6 parts, 25 chapters, Official Packages section (6 pages), Glossary, and 4 reference appendices** covering 43 keywords (`where`, `async`/`.await` are contextual), fixed-width types, `@repr(C)`, generics + `where`, resource safety (`E0248`/`dropInPlace`), `std/poll` & `Reactor`, opt-in `ZIR`, 29 `.zx` `std/` modules (7,452 lines, 30 files with `std.zm`), and 4 official standalone `.zp` packages.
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
