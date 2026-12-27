# Zynx101

[中文](README.md) | [English](README.en.md) | [在线阅读](https://zynx101.arriles.com/) | [站点首页（中文）](index.md) | [总目录](SUMMARY.md)

**Zynx101** 是面向 **Zynx `v0.6.0` 正式版**的双语系统编程教程（CC-BY-4.0）。核心教程仅依赖随包分发的 `zynxc` 编译器与外置 `std/`（29 个 `.zx` 模块 / 8,022 行，含 `std.zm` 共 30 个文件）；官方包专题对应 [`Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) 的离线确定性 `.zp` 库包。

本次 `v0.6.0` 版本重构采用 **Go Doc 五轨结构**，并融合 **菜鸟教程（Rust）** 的线性零门槛编排与 **Rust By Example** 的“代码先行、必验输出、正反例成对、动手试一试”教学法。

## 五轨阅读入口

| 轨道 | 适合谁 | 核心内容 | 入口 |
| --- | --- | --- | --- |
| **1. Get Started（快速上手）** | 首次安装 / 零基础 | 安装 7 个随包工具、跑通 Hello World、创建第一个多文件模块与离线 `.zp` 依赖 | [中文](zh-CN/get-started/01-install.md) · [English](en/get-started/01-install.md) |
| **2. Tour of Zynx（语言导览）** | 系统学习全部核心语法 | 22 篇短平快示例课：严格无前向依赖，覆盖 `where`、`E0248`、`async`/`await`、`ffi_call_abi` 与 `@asm` | [中文](zh-CN/tour/01-console-and-printf.md) · [English](en/tour/01-console-and-printf.md) |
| **3. Effective Zynx（地道编程）** | 写工程代码的开发者 | 5 篇最佳实践：风格与分层、值语义与 Move-Only、错误选型、互操作与不安全边界、优化与 `ZIR` | [中文](zh-CN/effective/01-style-and-layering.md) · [English](en/effective/01-style-and-layering.md) |
| **4. Guides & Packages（实战与官方包）** | 落地项目与选型 | 词频统计 CLI、7 工具工作流、排障清单、随机与密码学配方，以及 5 个官方 `.zp` 包（`zx-crypto`/`zx-matrix`/`zx-http`/`zx-ui`/`zx-example`） | [实战](zh-CN/guides/01-capstone-wordcount-cli.md) · [官方包](zh-CN/packages/index.md) |
| **5. Reference（参考与附录）** | 随时查阅 / 版本升级 | 术语表、43 关键字与 CLI 全表、`E0001`–`E0411` 与 29 模块矩阵、冷门语法、编译器内部机制、`v0.5.0 → v0.6.0` 迁移、FAQ | [参考总览](zh-CN/reference/grammar-and-cli.md) · [迁移指南](zh-CN/reference/v05-to-v06-migration.md) |

## `v0.6.0` 重点变化

- **全部 7 个纯 Zynx 工具随包分发**：`zynxc`、`zxtest`、`zxfmt`、`zxdoc`、`zxdb`、`zxprof` 与离线本地 `.zp` 工具 `zxpkg`。
- **资源安全转正**：`~Class()` 析构类拷贝或闭包捕获未标 `@allow("copy")` 默认报错 **`E0248`**；闭包 `Fn` 支持原子 RC 与 `drop_fn`；容器与 `Rc`/`Arc` 递归析构，并新增 `Weak`/`ArcWeak` 与 `Arena::registerDrop`。
- **现代语言特性**：上下文 `where T: Bound`（`E0249`）、上下文无栈 `async fn` / `.await` 与 `std/async::Reactor`（`E0250`）、`alias::Type` 限定类型、无限制 MSVC 风格 **`@asm("x64"|"arm64") { ... }`**（`E0251`/`E0411`）。
- **C ABI 与离线包**：`ffi_call_abi` / `ffi_call_abi_f64`（最多 16 个混合 int/ptr/`f64` 参数）、`@export("c")` 回调指针修复、内存 `ZXA1` 多文件 `.zp` 加载器、TOML `.zm` 与 `zynx.lock`（`lock_version = 2`）。
- **优化与校验**：四档优化 `-O0`–`-O3`、opt-in `ZIR` 标量 SSA（`--zir`、`--emit=zir`，x86-64 与 ARM64）、纯 Zynx `lib/zynx_binfmt/verify.zx`、PE32+ ASLR 与 ELF64 非可执行 `PT_GNU_STACK`。
- **标准库精简**：`std/` 收敛至 **29 个 `.zx` 模块（8,022 行）**；`zx-crypto`、`zx-matrix`、`zx-http` 已迁至 `Zynx-Packages`，旧非泛型/弃用 API 已移除（详见[迁移指南](zh-CN/reference/v05-to-v06-migration.md)）。

## 仓库结构

```text
.
├── index.md / index.en.md   # 站点门户首页（含 MkDocs 属性标记）
├── README.md / README.en.md # 仓库说明（纯 Markdown）
├── SUMMARY.md               # 中英双语五轨总目录
├── zh-CN/                   # 中文教程（48 篇，五轨目录）
│   ├── get-started/         # 快速上手（3 篇）
│   ├── tour/                # 语言导览（22 篇）
│   ├── effective/           # 地道 Zynx（5 篇）
│   ├── guides/              # 工程实战（4 篇）
│   ├── packages/            # 官方包专题（7 篇）
│   └── reference/           # 参考与附录（7 篇）
├── en/                      # 英文教程（与 zh-CN/ 1:1 对齐，48 篇）
└── scripts/                 # 双语对齐、链接、编译、负例断言与运行校验脚本
```

## 本地校验

使用本地 `zynxc`（`0.6.0` 及以上）与对应 `std/` 目录运行全套校验：

```powershell
# Windows（编译 + 负例 E0xxx 断言 + 运行输出 + 漂移词检查）
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>" -Run -StrictTerms

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>" --run --strict-terms
```

## 许可与链接

- **教程许可**：[CC-BY-4.0](LICENSE)
- **编译器许可**：Zynx 编译器工具链与标准库采用 `MIT OR Apache-2.0` 双许可，编译出的程序产物不受该许可约束（无需署名）。
- **相关链接**：[Zynx 编译器仓库](https://github.com/Zynx-Projects/Zynx) · [官方包仓库（Zynx-Packages）](https://github.com/Zynx-Projects/Zynx-Packages) · [Release 下载](https://github.com/Zynx-Projects/Zynx/releases) · [反馈问题](https://github.com/Zynx-Projects/Zynx101/issues)
