# 从 `v0.6.0` 迁移至 `v0.7.0`

> 若你是从 `v0.5.0` 升级至 `v0.6.0`，请先查看历史迁移页 [从 `v0.5.0` 迁移至 `v0.6.0`](v05-to-v06-migration.md)。本页只覆盖 `v0.6.0 → v0.7.0`（正式版）。

## 1. 标准库目录分类（Scheme A2）

`std/` 已从扁平布局整理为 10 个分类目录（**38 个 `.zx` 模块 / 13,827 行 / 含 `.zm` 共 49 文件**）。旧扁平导入仍提供只读兼容，但会触发 **`W0108`** 弃用警告。

| 旧路径（触发 `W0108`） | 新路径 |
| --- | --- |
| `std/mem`, `std/arena`, `std/rc`, `std/option`, `std/result`, `std/scope` | `std/core/<name>` |
| `std/vec`, `std/collections` | `std/collections/<name>`（新增 `sort`） |
| `std/string`, `std/json` | `std/text/<name>`（新增 `regex`、`charset`、`i18n`） |
| `std/io`, `std/console`, `std/fs`, `std/dir`, `std/path` | `std/io/<name>` |
| `std/os`, `std/process`, `std/ffi` | `std/sys/<name>`（新增 `sys`、`wasm_rt`） |
| `std/net` | `std/net/net`（新增 IPv4/IPv6/CIDR/MAC） |
| `std/thread`, `std/sync`, `std/async`, `std/poll` | `std/sync/<name>` |
| `std/time` | `std/time/time`（新增 `tzdata`） |
| `std/math`, `std/rand`, `std/entropy` | `std/math/<name>`（`math` 新增 `checked*`/`divCeil`/`divFloor`） |
| `std/dbg`, `std/prof` | `std/diag/<name>` |

同时新增 Rust + C 双模导入（`import std::{...};`、`import "std/core";`、`mod.zm` 目录重导出）与 `--no-prelude`（关闭自动 `std/core/{mem,option,result}`）。

## 2. 所有权、移动与诊断升级

| 项目 | `v0.6.0` | `v0.7.0` | 迁移建议 |
| --- | --- | --- | --- |
| 逃逸闭包捕获 `this` | `W0202` 警告 | **`E0254` 默认硬错误** | 先把所需字段拷入局部变量再捕获 |
| 单次转移析构类（如 `String b = a;`） | 报 `E0248` | 允许单次 move（运行时 `drop_flag` 保护）；复用报 **`E0252`** | 只转移一次可直写；需借用用 `*T`，需共享用 `Rc`/`Arc` |
| 返回局部栈地址 `&local` | 未统一拦截 | **`E0253` 默认硬错误** | 返回值本身或改为堆分配 |
| 报错输出与工具前缀 | 单行消息 | 源码片段 + `^` + `note:` + 默认 `help:` + `zynxc explain <code>` + `--diag=short`；7 工具统一 `<tool>: error:` | CI 需单行解析时传 `--diag=short` |

## 3. 破坏性包格式升级（`ZPX1` + `ZPE1`）

`v0.7.0` 起，`.zp` 包替换为 8 节 `ZPX1` 预编译格式（`ZXB1` + `ZXI1` + `ZHF1` + `ZXC1` + `ZPE1`，含 `RS-GF256` 纠错恢复记录）。**旧 `v0.6.0` `.zp` 文件会被拒绝并报 `E0108`**，须用新版本重新打包：

```text
zxpkg pack --dir <pkg_dir> -o <name>-<ver>.zp --with-source --recovery 5
```

`zxpkg` 另新增 `install`/`uninstall`（Project/User/Global 三作用域）、`inspect` 与 `repair`。

## 4. 新增目标与数学工具

- **WebAssembly**：`wasm32-browser` / `wasm32-wasi`、`std/sys/wasm_rt` 与浏览器 `playground/`；新增 `E0412`–`E0415`。
- **32 位后端**：`windows-x86`、`linux-x86`、`linux-arm`、`windows-arm`；新增 `E0416`。
- **溢出安全数学**：`std/math/math` 新增 `INT_MIN` / `INT_MAX`、`checkedAdd`/`Sub`/`Mul`/`Div`/`Rem`/`Neg`/`Abs`、`divCeil`/`checkedDivCeil`、`divFloor`/`checkedDivFloor`。
- **可复现构建**：PE32+/COFF 默认写入当前时间戳；字节级复现需显式传 `--reproducible`。
- **字符串字面量**：新增多行原始字符串 `r"..."`/`r#"..."#` 与 `\uXXXX`/`\u{H...}`。
- **内部 ABI v2 与 ARM64 优化**：四端 64 位目标切至寄存器传参 ABI v2；新增 `--fp-contract=off|fast`、`--page-size 4096|16384|65536`、`--target-cpu`、`--target-feature` 与 `zynxc run -- <args...>` 参数透传。
- **库模式、DWARF、`zxfmt` 与 `ZXB1` 修复**：`--emit=obj`/`--lib=static|dynamic` 自动裁剪未使用 prelude 并生成自包含 `panic_loc` 退出码 `101` 桩；补全 x64/ARM64/Thumb-2 函数头 DWARF 行号；修复 `zxfmt` 对 `} else`、`Option<*T>`、`*(expr)`、`-(expr)`、`*[]T`、`fn(...)` 与 `>>` 的间距；修复 `ZXB1` 打包保留 `EX_ENUM` 模块限定（`zx-crypto` 等包无栈溢出）。
