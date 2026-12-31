# Zynx101

[中文](README.md) | [English](README.en.md) | [Read Online](https://zynx101.arriles.com/index.en/) | [Playground](playground/index.html) | [Site Home (EN)](index.en.md) | [SUMMARY](SUMMARY.md)

**Zynx101** is the bilingual systems-programming tutorial for **Zynx `v0.8.0-alpha.1`** (CC-BY-4.0). The core tutorial requires only the shipped `zynxc` compiler and its external `std/` directory (38 `.zx` modules / 13,827 lines, 49 files including `std.zm` and category `mod.zm` manifests); the official-package track documents offline deterministic `.zp` libraries from [`Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages).

## Five-Track Reading Map

| Track | Audience | What You Get | Entry |
| --- | --- | --- | --- |
| **1. Get Started** | First install / beginners | Install all 7 shipped tools, run Hello World, build your first multi-file module and offline `.zp` dependency | [English](en/get-started/01-install.md) · [中文](zh-CN/get-started/01-install.md) |
| **2. Tour of Zynx** | Systematic learners | 22 concise code-first lessons with zero forward dependencies, covering `where`, `E0248`, `async`/`await`, `ffi_call_abi`, and `@asm` | [English](en/tour/01-console-and-printf.md) · [中文](zh-CN/tour/01-console-and-printf.md) |
| **3. Effective Zynx** | Production developers | 5 idiomatic guides: style & layering, value semantics & Move-Only, error selection, interop/unsafe boundaries, optimization & `ZIR` | [English](en/effective/01-style-and-layering.md) · [中文](zh-CN/effective/01-style-and-layering.md) |
| **4. Guides & Packages** | Real projects & libraries | Word-count CLI capstone, 7-tool workflow, debugging checklist, crypto/rand recipes, WASM & 32-bit targets, and 8 official `.zp` packages (`zx-core`/`zx-bigint`/`zx-dns`/`zx-crypto`/`zx-matrix`/`zx-http`/`zx-ui`/`zx-example`) | [Guides](en/guides/01-capstone-wordcount-cli.md) · [Packages](en/packages/index.md) |
| **5. Reference** | Lookup & upgrades | Glossary, 43 keywords & CLI table, `E0001`–`E0416` & 38-module overview, less common syntax, compiler internals, `v0.5.0 → v0.6.0` & `v0.6.0 → v0.8.0-alpha.1` migrations, FAQ | [Reference](en/reference/grammar-and-cli.md) · [Migration](en/reference/v06-to-v08-migration.md) |

## What's New in `v0.8.0-alpha.1`

- **Browser Playground (`wasm32-browser` / `wasm32-wasi`)**: zero-backend `playground/` running `zynxc.wasm` in a dedicated Web Worker with Stop/Timeout, cached `WebAssembly.Module`, `#code=` sharing, and `?embed=1` iframe mode, paired with `assets/zynx101-playground.{js,css}` for inline docs execution.
- **Upgraded diagnostics**: source snippets (`^`), related `note:` spans, default `help:` fixes, `zynxc explain <code>`, and `--diag=short`.
- **32-bit targets & checked math**: `windows-x86`/`linux-x86`/`linux-arm`/`windows-arm` backends, plus `checkedAdd`/`Sub`/`Mul`/`Div`/`Rem`/`Neg`/`Abs` and `divCeil`/`divFloor` in `std/math/math`.
- **Move & safety checks**: single moves guarded by runtime `drop_flag` (`E0252` on use-after-move), escaping local address rejection (`E0253`), escaping `this` closure capture promoted to **`E0254`**, and destructor closure-capture rejection (**`E0248`**).
- **Categorized `std/` (Scheme A2)**: **38 `.zx` modules (13,827 lines; 49 files with `.zm`)** across 10 category directories; legacy flat imports still resolve with `W0108` warnings.
- **Offline packages & optimizer**: `ZPX1` precompiled packages (`ZXB1` + `ZXI1` + `ZHF1` + `ZXC1` + `ZPE1`), `-O0`–`-O3` optimization tiers with opt-in `ZIR`, and all 7 pure-Zynx tools (`zynxc`, `zxtest`, `zxfmt`, `zxdoc`, `zxdb`, `zxprof`, `zxpkg`).

## Repository Layout

```text
.
├── index.md / index.en.md   # Site home pages (with MkDocs attr_list markers)
├── README.md / README.en.md # Repository overview (plain Markdown)
├── SUMMARY.md               # Bilingual five-track table of contents
├── zh-CN/                   # Chinese tutorial (69 pages across 6 dirs)
├── en/                      # English tutorial (69 pages, 1:1 parity)
│   ├── get-started/         # 3 onboarding tutorials
│   ├── tour/                # 22 progressive code-first lessons
│   ├── effective/           # 5 idiomatic guides
│   ├── guides/              # 5 end-to-end recipes
│   ├── packages/            # 26 official .zp package pages (8 × overview/basics/advanced + index/guide)
│   └── reference/           # 8 lookup & migration pages
├── playground/              # Browser Playground (Worker + timeout + cache + #code= share/embed)
├── assets/                  # Docs-page inline "Run in Playground" injector JS/CSS
└── scripts/                 # Parity, links, compile, expect-error, WASM & run checks
```

## Local Verification

Run the full suite with a local `zynxc` (`0.8.0-alpha.1+`) and matching `std/` directory:

```powershell
# Windows (compile + negative E0xxx + WASM check + no W0108 + execute + stale-term check)
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>" -Run -StrictTerms -StrictWarnings -Wasm

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>" --run --strict-terms --strict-warnings --wasm
```

When hosting the Playground, serve `.wasm` with `Content-Type: application/wasm` and enable gzip/brotli compression. Refresh `playground/zynxc.wasm` and `playground/std-bundle.json` with `scripts/sync_playground.{ps1,sh}`.

## License & Links

- **Tutorial License**: [CC-BY-4.0](LICENSE)
- **Compiler License**: Zynx compiler toolchain and standard library are dual-licensed under `MIT OR Apache-2.0`, with an explicit exemption for compiled outputs (no attribution required).
- **Links**: [Zynx Compiler](https://github.com/Zynx-Projects/Zynx) · [Official Packages (Zynx-Packages)](https://github.com/Zynx-Projects/Zynx-Packages) · [Releases](https://github.com/Zynx-Projects/Zynx/releases) · [Report an Issue](https://github.com/Zynx-Projects/Zynx101/issues)
