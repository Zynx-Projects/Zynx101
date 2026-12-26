# Zynx101

[中文](README.md) | [English](README.en.md) | [在线阅读](https://zynx101.arriles.com/) | [文章首页（中文）](index.md) | [总目录](SUMMARY.md)

**Zynx101** 当前预览版面向 **Zynx `v0.6.0-beta.1` 及 `main` 预演特性**（CC-BY-4.0），除编译器 `zynxc` 与外置 `std/`（29 个 `.zx` 模块 / 7,452 行）外无其他依赖。

<!-- REMOVE-AT-RELEASE: beta-notice -->
> **预览版公告**：Beta / 预览版内容仅供预览与尝鲜，部分特性和 API（如 `ZIR`、`async`/`await`、`std/` 拆包细节）可能在正式版发布前被修改或移除。需要稳定 `v0.5.0` 参考请查看 [`stable/`](stable/index.md)。
<!-- /REMOVE-AT-RELEASE: beta-notice -->

## 在线阅读与入口

- **在线站点（MkDocs Material）**：<https://zynx101.arriles.com/>
- **文章首页**：[中文首页](index.md) · [English Home](index.en.md)
- **快速上手**：[第 0 课：快速开始](zh-CN/00-quick-start.md) · [00 Quick Start](en/00-quick-start.md)
- **官方库专题**：[官方库总览](zh-CN/packages/index.md) · [Official Packages](en/packages/index.md)
- **正式版快照（`v0.5.0`）**：[stable/index.md](stable/index.md) · [stable/index.en.md](stable/index.en.md)
- **完整目录**：[SUMMARY.md](SUMMARY.md) · [术语表](zh-CN/glossary.md)

## 内容概览

| 范围 | 内容 |
| --- | --- |
| 第 0 课 | 安装 `zynxc`（默认 6 个核心工具，不含 `zxpkg`）、跑通 Hello World |
| Part I（01–04） | 编译与运行机制、原始/定宽类型、`0b`/`0o`/单字节字符/`INT_MIN` 字面量、控制流与 `goto` |
| Part II（05–10） | `enum`/`match`/`any`、`Option`/`Result`/`try { ... }`/`W0204`/`@allow("unwrap")`、重载、泛型、`@repr(C)`、UTF-8 切片 |
| Part III（11–13） | 闭包与 `W0202`、`defer`/RAII、`class`/`interface`/跨分支 `delete` 检查 |
| Part IV（14–17） | 分层内存与 `Arena`、`Rc`/`Arc`（含 `tryGet()`）、泛型容器与 JSON、`std/math` |
| Part V（18–22） | 模块别名 `as`/`alias::name`、`@dep`/`@bind`/`ZYNXLOCK2` SHA-256、文件/进程/时间、`std/ffi` 与 `dl_error()`、并发、TCP/UDP 网络 |
| Part VI（23–25） | 诊断与定位 `panic`（`at <rel-file>:<line>`、`ZYNX_BACKTRACE`）、CLI 实战、工具链（`zxfmt --recursive` 等）、`std/crypto` 与 `std/rand` |
| 附录 A–D | 文法/关键字/CLI、错误码与 29 个 `.zx` 标准库矩阵、冷门语法边界、`0.5.0` 内部机制与基准方法 |

## 仓库结构

```text
.
├── index.md / index.en.md   # 文章站点首页（含 MkDocs 样式标记）
├── README.md / README.en.md # 仓库说明（纯 Markdown）
├── SUMMARY.md               # 中英双语总目录
├── zh-CN/                   # 中文教程（31 篇）
├── en/                      # 英文教程（31 篇，1:1 对齐）
└── scripts/                 # 链接、双语对齐与代码块编译校验脚本
```

## 本地校验

需要本机已准备好 `zynxc`（`0.6.0-beta.1` 及以上预览构建）与对应 `std/` 目录：

```powershell
# Windows
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>"

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>"
```

## 许可与相关链接

- **教程许可**：[CC-BY-4.0](LICENSE)
- **编译器许可**：Zynx 编译器工具链与标准库采用 `MIT OR Apache-2.0` 双许可，编译出的程序产物不受该许可约束（无需署名）。
- **链接**：[Zynx 编译器仓库](https://github.com/Zynx-Projects/Zynx) · [Release 下载](https://github.com/Zynx-Projects/Zynx/releases) · [反馈问题](https://github.com/Zynx-Projects/Zynx101/issues)
