# Zynx101

[中文](README.md) | [English](README.en.md) | [Read Online](https://zynx101.arriles.com/index.en/) | [Article Home (EN)](index.en.md) | [SUMMARY](SUMMARY.md)

**Zynx101** (current preview) targets **Zynx `v0.6.0-beta.1` plus `main` preview features** (CC-BY-4.0), requiring nothing beyond the `zynxc` compiler and its external `std/` directory (29 `.zx` modules / 7,452 lines).

<!-- REMOVE-AT-RELEASE: beta-notice -->
> **Preview Notice**: Beta / preview content is for preview only; some features and APIs (such as `ZIR`, `async`/`await`, and `std/` extraction details) may change or be removed before the stable release. For the stable `v0.5.0` reference, see [`stable/`](stable/index.en.md).
<!-- /REMOVE-AT-RELEASE: beta-notice -->

## Read Online & Entry Points

- **Documentation Site (MkDocs Material)**: <https://zynx101.arriles.com/index.en/>
- **Article Home Pages**: [中文首页](index.md) · [English Home](index.en.md)
- **Quick Start**: [00 Quick Start](en/00-quick-start.md) · [第 0 课：快速开始](zh-CN/00-quick-start.md)
- **Official Packages**: [Official Packages](en/packages/index.md) · [官方库总览](zh-CN/packages/index.md)
- **Stable Snapshot (`v0.5.0`)**: [stable/index.en.md](stable/index.en.md) · [stable/index.md](stable/index.md)
- **Full Directory**: [SUMMARY.md](SUMMARY.md) · [Glossary](en/glossary.md)

## Overview

| Scope | Topics |
| --- | --- |
| Chapter 0 | Install `zynxc` (6 core tools by default; `zxpkg` omitted while no package server exists) and run Hello World |
| Part I (01–04) | Execution model, primitive/fixed-width types, `0b`/`0o`/single-byte char/`INT_MIN` literals, control flow & `goto` |
| Part II (05–10) | `enum`/`match`/`any`, `Option`/`Result`/`try { ... }`/`W0204`/`@allow("unwrap")`, overloads, generics, `@repr(C)`, UTF-8 slices |
| Part III (11–13) | Closures & `W0202`, `defer`/RAII, `class`/`interface`/branch-merged `delete` checks |
| Part IV (14–17) | Layered memory & `Arena`, `Rc`/`Arc` (with `tryGet()`), generic collections & JSON, `std/math` |
| Part V (18–22) | Import aliases `as`/`alias::name`, `@dep`/`@bind`/`ZYNXLOCK2` SHA-256, files/process/time, `std/ffi` & `dl_error()`, concurrency, TCP/UDP networking |
| Part VI (23–25) | Diagnostics & located `panic` (`at <rel-file>:<line>`, `ZYNX_BACKTRACE`), CLI capstone, toolchain (`zxfmt --recursive`, etc.), `std/crypto` & `std/rand` |
| Appendices A–D | Grammar/keywords/CLI, error codes & 29 `.zx` stdlib matrix, less common syntax, `0.5.0` internals & benchmarks |

## Repository Layout

```text
.
├── index.md / index.en.md   # Article site home pages (with MkDocs attributes)
├── README.md / README.en.md # Repository overview (plain Markdown)
├── SUMMARY.md               # Bilingual table of contents
├── zh-CN/                   # Chinese tutorial (31 pages)
├── en/                      # English tutorial (31 pages, 1:1 parity)
└── scripts/                 # Parity, link, and zynx code-block verification
```

## Verify Locally

Requires a local `zynxc` (`0.6.0-beta.1`+ preview build) and matching `std/` directory:

```powershell
# Windows
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>"

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>"
```

## License & Links

- **Tutorial License**: [CC-BY-4.0](LICENSE)
- **Compiler License**: The Zynx compiler toolchain and standard library are dual-licensed under `MIT OR Apache-2.0`; programs compiled with `zynxc` (including incorporated stdlib code) are not subject to that license and require no attribution.
- **Links**: [Zynx Compiler Repo](https://github.com/Zynx-Projects/Zynx) · [Releases](https://github.com/Zynx-Projects/Zynx/releases) · [Report an Issue](https://github.com/Zynx-Projects/Zynx101/issues)
