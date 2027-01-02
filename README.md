# Zynx101

[中文](README.md) | [English](README.en.md) | [在线阅读](https://zynx101.arriles.com/) | [在线游乐场](playground/index.html) | [站点首页（中文）](index.md) | [总目录](SUMMARY.md)

**Zynx101** 是面向 **Zynx `v0.7.2`** 的双语系统编程教程（CC-BY-4.0）。跟着学只需要随包分发的 `zynxc` 编译器和旁边的 `std/` 目录（38 个 `.zx` 模块 / 13,827 行，含 `std.zm` 与分类 `mod.zm` 共 49 个文件）；官方包专题对应 [`Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) 里的离线 `.zp` 库包。

## 五轨阅读入口

| 轨道 | 适合谁 | 核心内容 | 入口 |
| --- | --- | --- | --- |
| **1. Get Started（快速上手）** | 首次安装 / 零基础 | 安装 7 个随包工具、跑通 Hello World、创建第一个多文件模块与离线 `.zp` 依赖 | [中文](zh-CN/get-started/01-install.md) · [English](en/get-started/01-install.md) |
| **2. Tour of Zynx（语言导览）** | 系统学习全部核心语法 | 22 篇短平快示例课：严格无前向依赖，覆盖 `where`、`E0248`、`async`/`await`、`ffi_call_abi` 与 `@asm` | [中文](zh-CN/tour/01-console-and-printf.md) · [English](en/tour/01-console-and-printf.md) |
| **3. Effective Zynx（地道编程）** | 写工程代码的开发者 | 5 篇最佳实践：风格与分层、值语义与 Move-Only、错误选型、互操作与不安全边界、优化与 `ZIR` | [中文](zh-CN/effective/01-style-and-layering.md) · [English](en/effective/01-style-and-layering.md) |
| **4. Guides & Packages（实战与官方包）** | 落地项目与选型 | 词频统计 CLI、7 工具工作流、排障清单、随机与密码学配方、WASM 与 32 位目标，以及 14 个官方 `.zp` 包（含 `V0.1.2` 新增的 `zx-zlib`/`zx-xml`/`zx-serial`/`zx-net`/`zx-x509`/`zx-tls` 与升级的 `zx-crypto`/`zx-dns`/`zx-http`） | [实战](zh-CN/guides/01-capstone-wordcount-cli.md) · [官方包](zh-CN/packages/index.md) |
| **5. Reference（参考与附录）** | 随时查阅 / 版本升级 | 术语表、43 关键字与 CLI 全表、`E0001`–`E0416` 与 38 模块目录、冷门语法、编译器内部机制、`v0.5.0 → v0.6.0` 与 `v0.6.0 → v0.7.x` 迁移、FAQ | [参考总览](zh-CN/reference/grammar-and-cli.md) · [迁移指南](zh-CN/reference/v06-to-v07-migration.md) |

## `v0.7.x` 近期变化

- **`v0.7.2` 网络分层收紧（破坏性）**：`std/net/net.zx` 严格限制为最底层原语（`2,685 → 2,381` 行），移除 15 个高层缓冲/便利 API 与隐藏行缓冲（应用层开发改用 `Zynx-Packages/packages/zx-net`），新增 `scripts/check_net_boundary.py` 符号白名单校验。
- **`v0.7.1` 修正与补齐**：
  - 三阶段非递归导入规划（`Scan → Optimize → Materialize`），默认保守裁剪未引用的 `std/*/mod.zm` 子模块（可用 `--no-import-opt` 关闭或 `--import-plan` 查看），并修复库模式下传递 prelude 依赖裁剪（`E0402`）与 `std/` 内部路径误报 `W0108`；
  - `ZPX1` 新增向后兼容的非关键 `ZXD1` 依赖元数据，`zxpkg deps` 支持 SemVer 2.0 范围与完整性分析，`install`/`import` 缺必选依赖时默认阻断并回滚；
  - 修复 Linux x64 / Windows x64 上 `rename_file` 成功后误返回 `false` 的老问题；
  - 新增 32 位内联汇编 `@asm("x86"|"arm")`（`windows-x86` WOW64 已实跑，`linux-x86`/`linux-arm`/`windows-arm` 目前仅做结构与 DWARF 校验），`linux-arm` 补充 `clone`/`futex` 线程、`run_capture`、`ffi`/`dl` 等运行时实现（待 ARMv7 实机或 QEMU 验证），`std/net/net` 新增 IPv6 套接字与常用选项辅助函数。
- **`v0.7.0` 基础能力**：浏览器在线游乐场（`playground/`，已同步 `zynxc.wasm` 与 `std-bundle.json`）、带源码片段与 `help:` 的诊断和 `zynxc explain`、WASM32 与 32 位后端、溢出安全数学、`E0252`–`E0254` 检查、Scheme A2 分类 `std/`、8 段式 `ZPX1` 离线包以及 7 个随包纯 Zynx 工具。

## 仓库结构

```text
.
├── index.md / index.en.md   # 站点门户首页（含 MkDocs 属性标记）
├── README.md / README.en.md # 仓库说明（纯 Markdown）
├── SUMMARY.md               # 中英双语五轨总目录
├── zh-CN/                   # 中文教程（69 篇，五轨目录）
│   ├── get-started/         # 快速上手（3 篇）
│   ├── tour/                # 语言导览（22 篇）
│   ├── effective/           # 地道 Zynx（5 篇）
│   ├── guides/              # 工程实战（5 篇）
│   ├── packages/            # 官方包专题（26 篇：8 包 × 简介/基础/进阶 + 总览/指南）
│   └── reference/           # 参考与附录（8 篇）
├── en/                      # 英文教程（与 zh-CN/ 1:1 对齐，69 篇）
├── playground/              # 浏览器在线游乐场（Worker + 超时 + 缓存 + #code= 分享/嵌入）
├── assets/                  # 文档页内“在游乐场运行”注入脚本与样式
└── scripts/                 # 双语对齐、链接、编译、负例、WASM 与运行校验脚本
```

## 本地校验

使用本地 `zynxc`（`0.7.1` 及以上）与对应 `std/` 目录运行全套校验：

```powershell
# Windows（编译 + 负例 E0xxx + WASM 校验 + 禁 W0108 + 运行输出 + 漂移词检查）
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>" -Run -StrictTerms -StrictWarnings -Wasm

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>" --run --strict-terms --strict-warnings --wasm
```

部署在线游乐场时，请确保静态服务器为 `.wasm` 返回 `Content-Type: application/wasm` 并启用 gzip/brotli 压缩；从编译器构建产物同步 `playground/zynxc.wasm` 与 `playground/std-bundle.json` 可运行 `scripts/sync_playground.{ps1,sh}`。

## 许可与链接

- **教程许可**：[CC-BY-4.0](LICENSE)
- **编译器许可**：Zynx 编译器工具链与标准库采用 `MIT OR Apache-2.0` 双许可，编译出的程序产物不受该许可约束（无需署名）。
- **相关链接**：[Zynx 编译器仓库](https://github.com/Zynx-Projects/Zynx) · [官方包仓库（Zynx-Packages）](https://github.com/Zynx-Projects/Zynx-Packages) · [Release 下载](https://github.com/Zynx-Projects/Zynx/releases) · [反馈问题](https://github.com/Zynx-Projects/Zynx101/issues)
