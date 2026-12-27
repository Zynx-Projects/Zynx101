# Zynx101

[中文](README.md) | [English](README.en.md) | [Read Online](https://zynx101.arriles.com/index.en/) | [Site Home (EN)](index.en.md) | [SUMMARY](SUMMARY.md)

**Zynx101** is the bilingual systems-programming tutorial for **Zynx `v0.6.0` (stable)** (CC-BY-4.0). The core tutorial requires only the shipped `zynxc` compiler and its external `std/` directory (29 `.zx` modules / 8,022 lines, 30 files including `std.zm`); the official-package track documents offline deterministic `.zp` libraries from [`Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages).

This `v0.6.0` rewrite adopts a **Go Doc five-track architecture**, blending **Runoob Rust**'s zero-friction linear progression with **Rust By Example**'s code-first, verified-output, error-pair, and *Try it* pedagogy.

## Five-Track Reading Map

| Track | Audience | What You Get | Entry |
| --- | --- | --- | --- |
| **1. Get Started** | First install / beginners | Install all 7 shipped tools, run Hello World, build your first multi-file module and offline `.zp` dependency | [English](en/get-started/01-install.md) · [中文](zh-CN/get-started/01-install.md) |
| **2. Tour of Zynx** | Systematic learners | 22 concise code-first lessons with zero forward dependencies, covering `where`, `E0248`, `async`/`await`, `ffi_call_abi`, and `@asm` | [English](en/tour/01-console-and-printf.md) · [中文](zh-CN/tour/01-console-and-printf.md) |
| **3. Effective Zynx** | Production developers | 5 idiomatic guides: style & layering, value semantics & Move-Only, error selection, interop/unsafe boundaries, optimization & `ZIR` | [English](en/effective/01-style-and-layering.md) · [中文](zh-CN/effective/01-style-and-layering.md) |
| **4. Guides & Packages** | Real projects & libraries | Word-count CLI capstone, 7-tool workflow, debugging checklist, crypto/rand recipes, and 5 official `.zp` packages (`zx-crypto`/`zx-matrix`/`zx-http`/`zx-ui`/`zx-example`) | [Guides](en/guides/01-capstone-wordcount-cli.md) · [Packages](en/packages/index.md) |
| **5. Reference** | Lookup & upgrades | Glossary, 43 keywords & CLI table, `E0001`–`E0411` & 29-module matrix, less common syntax, compiler internals, `v0.5.0 → v0.6.0` migration, FAQ | [Reference](en/reference/grammar-and-cli.md) · [Migration](en/reference/v05-to-v06-migration.md) |

## What's New in `v0.6.0`

- **All 7 pure-Zynx tools ship by default**: `zynxc`, `zxtest`, `zxfmt`, `zxdoc`, `zxdb`, `zxprof`, and offline local `.zp` tool `zxpkg`.
- **Resource safety by default**: copying or capturing a type with `~Class()` without `@allow("copy")` now fails with **`E0248`**; `Fn` closures use atomic RC + `drop_fn`; containers and `Rc`/`Arc` recursively drop elements, alongside `Weak`/`ArcWeak` and `Arena::registerDrop`.
- **Language upgrades**: contextual `where T: Bound` (`E0249`), contextual stackless `async fn` / `.await` with `std/async::Reactor` (`E0250`), module-qualified `alias::Type`, and unrestricted MSVC-style **`@asm("x64"|"arm64") { ... }`** (`E0251`/`E0411`).
- **C ABI & offline packages**: `ffi_call_abi` / `ffi_call_abi_f64` (up to 16 mixed int/ptr/`f64` args), `@export("c")` callback pointer fix, in-memory `ZXA1` multi-file `.zp` loader, TOML `.zm` manifests, and `zynx.lock` (`lock_version = 2`).
- **Optimization & hardening**: `-O0`–`-O3` optimization tiers, opt-in scalar SSA `ZIR` (`--zir`, `--emit=zir` on x86-64 and ARM64), pure-Zynx `lib/zynx_binfmt/verify.zx`, PE32+ ASLR, and ELF64 non-executable `PT_GNU_STACK`.
- **Lean `std/`**: **29 `.zx` modules (8,022 lines)** after extracting `zx-crypto`, `zx-matrix`, and `zx-http` to `Zynx-Packages` and removing deprecated non-generic helpers (see the [Migration Guide](en/reference/v05-to-v06-migration.md)).

## Repository Layout

```text
.
├── index.md / index.en.md   # Site home pages (with MkDocs attr_list markers)
├── README.md / README.en.md # Repository overview (plain Markdown)
├── SUMMARY.md               # Bilingual five-track table of contents
├── zh-CN/                   # Chinese tutorial (48 pages across 6 dirs)
├── en/                      # English tutorial (48 pages, 1:1 parity)
│   ├── get-started/         # 3 onboarding tutorials
│   ├── tour/                # 22 progressive code-first lessons
│   ├── effective/           # 5 idiomatic guides
│   ├── guides/              # 4 end-to-end recipes
│   ├── packages/            # 7 official .zp package pages
│   └── reference/           # 7 lookup & migration pages
└── scripts/                 # Parity, links, compile, expect-error, run & term checks
```

## Local Verification

Run the full suite with a local `zynxc` (`0.6.0+`) and matching `std/` directory:

```powershell
# Windows (compile + negative E0xxx assertions + execute + stale-term check)
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>" -Run -StrictTerms

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>" --run --strict-terms
```

## License & Links

- **Tutorial License**: [CC-BY-4.0](LICENSE)
- **Compiler License**: Zynx compiler toolchain and standard library are dual-licensed under `MIT OR Apache-2.0`, with an explicit exemption for compiled outputs (no attribution required).
- **Links**: [Zynx Compiler](https://github.com/Zynx-Projects/Zynx) · [Official Packages (Zynx-Packages)](https://github.com/Zynx-Projects/Zynx-Packages) · [Releases](https://github.com/Zynx-Projects/Zynx/releases) · [Report an Issue](https://github.com/Zynx-Projects/Zynx101/issues)
