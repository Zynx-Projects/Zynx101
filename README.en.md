# Zynx101

[中文](README.md) | [English](README.en.md) | [Read Online](https://zynx101.arriles.com/index.en/) | [Playground](playground/index.html) | [Site Home (EN)](index.en.md) | [SUMMARY](SUMMARY.md)

**Zynx101** is the bilingual systems-programming tutorial for **Zynx `v0.7.2`** (CC-BY-4.0). You only need the shipped `zynxc` compiler and its sibling `std/` folder (38 `.zx` modules / 13,827 lines, 49 files including `std.zm` and category `mod.zm` manifests). The package track documents offline `.zp` libraries from [`Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages).

## Five-Track Reading Map

| Track | Audience | What You Get | Entry |
| --- | --- | --- | --- |
| **1. Get Started** | First install / beginners | Install all 7 shipped tools, run Hello World, build your first multi-file module and offline `.zp` dependency | [English](en/get-started/01-install.md) · [中文](zh-CN/get-started/01-install.md) |
| **2. Tour of Zynx** | Systematic learners | 22 concise code-first lessons with zero forward dependencies, covering `where`, `E0248`, `async`/`await`, `ffi_call_abi`, and `@asm` | [English](en/tour/01-console-and-printf.md) · [中文](zh-CN/tour/01-console-and-printf.md) |
| **3. Effective Zynx** | Production developers | 5 idiomatic guides: style & layering, value semantics & Move-Only, error selection, interop/unsafe boundaries, optimization & `ZIR` | [English](en/effective/01-style-and-layering.md) · [中文](zh-CN/effective/01-style-and-layering.md) |
| **4. Guides & Packages** | Real projects & libraries | Word-count CLI capstone, 7-tool workflow, debugging checklist, crypto/rand recipes, WASM & 32-bit targets, and 14 official `.zp` packages (incl. `V0.1.2` additions `zx-zlib`/`zx-xml`/`zx-serial`/`zx-net`/`zx-x509`/`zx-tls` and upgraded `zx-crypto`/`zx-dns`/`zx-http`) | [Guides](en/guides/01-capstone-wordcount-cli.md) · [Packages](en/packages/index.md) |
| **5. Reference** | Lookup & upgrades | Glossary, 43 keywords & CLI table, `E0001`–`E0416` & 38-module overview, less common syntax, compiler internals, `v0.5.0 → v0.6.0` & `v0.6.0 → v0.7.x` migrations, FAQ | [Reference](en/reference/grammar-and-cli.md) · [Migration](en/reference/v06-to-v07-migration.md) |

## Recent Changes (`v0.7.x`)

- **`v0.7.2` networking boundary cleanup (breaking)**: restricts `std/net/net.zx` strictly to lowest-level primitives (`2,685 → 2,381` lines), removes 15 high-level buffering/convenience APIs and hidden `TcpStream` line-buffer state (use `Zynx-Packages/packages/zx-net` for apps), and adds `scripts/check_net_boundary.py`.
- **`v0.7.1` fixes & additions**:
  - 3-stage non-recursive import planner (`Scan → Optimize → Materialize`) with conservative `std/*/mod.zm` pruning enabled by default for executables (`--no-import-opt`, `--import-plan`), plus fixes for transitive prelude pruning in library builds (`E0402`) and `std/`-internal `W0108` warnings;
  - Backward-compatible `ZXD1` dependency TLV in `ZPX1`, `zxpkg deps` with SemVer 2.0 range checks, and rollback-on-missing-dependency blocking in `install`/`import`;
  - Fixed a long-standing `rename_file` bug on Linux x64 and Windows x64 where a successful rename returned `false`;
  - 32-bit inline `@asm("x86"|"arm")` (`windows-x86` ran natively on WOW64; `linux-x86`/`linux-arm`/`windows-arm` are structurally and DWARF verified so far), `linux-arm` runtime expansion (`clone`/`futex` threads, `run_capture`, `ffi`/`dl`, etc., pending ARMv7 host/QEMU testing), and IPv6 socket helpers in `std/net/net`.
- **`v0.7.0` foundation**: browser Playground (`playground/`, updated with `v0.7.1` `zynxc.wasm` and `std-bundle.json`), snippet-backed diagnostics with `zynxc explain`, WASM32 & 32-bit targets, checked integer math, `E0252`–`E0254` safety checks, categorized `std/` (Scheme A2), 8-section `ZPX1` packages, and all 7 shipped pure-Zynx tools.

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

Run the full suite with a local `zynxc` (`0.7.1+`) and matching `std/` directory:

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
