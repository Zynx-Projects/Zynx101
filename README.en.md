# Zynx101

[中文](README.md) | [English](README.en.md) | [Read Online](https://zynx101.arriles.com/index.en/) | [Article Home (EN)](index.en.md) | [SUMMARY](SUMMARY.md)

**Zynx101** is a standalone bilingual systems programming tutorial for **Zynx `v0.5.0`** (CC-BY-4.0), requiring nothing beyond the `zynxc` compiler and its external `std/` directory. It spans Chapter 0 (Quick Start), 25 chapters across 6 parts, a plain-language glossary, and 4 reference appendices.

## Read Online & Entry Points

- **Documentation Site (MkDocs Material)**: <https://zynx101.arriles.com/index.en/>
- **Article Home Pages**: [中文首页](index.md) · [English Home](index.en.md)
- **Quick Start**: [00 Quick Start](en/00-quick-start.md) · [第 0 课：快速开始](zh-CN/00-quick-start.md)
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

Requires a local `zynxc` (`0.5.0`) binary and matching `std/` directory:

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
