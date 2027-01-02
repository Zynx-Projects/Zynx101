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

## 5. `v0.7.0 → v0.7.1` 修正与增量说明

- **三阶段非递归导入规划（`--no-import-opt` / `--import-plan`）**：将模块/别名/访问集升级为 O(1) 哈希索引并加入路径与锁文件缓存；可执行文件默认保守裁剪未引用的 `std/*/mod.zm` 子模块；补齐库模式下传递 prelude 依赖裁剪（避免 `std/core/result` 带入 `std/io/fs` 触发 `E0402`）；`W0108` 仅对非 `std/` 用户源码发出。
- **`ZXD1` 依赖元数据与 `zxpkg deps`**：`ZPX1` Section 3 新增非关键 TLV `ZXD1`（`tag = 1`，对 `v0.7.0` 向后兼容）；`zxpkg deps` 支持 SemVer 2.0 范围匹配与完整性检查，`install`/`import` 缺必选依赖默认回滚阻断（可选仅警告，`--no-deps-check` 覆盖）。
- **32 位 `@asm("x86"|"arm")` 与 `linux-arm` 扩展**：`windows-x86` `@asm("x86")` 已在 WOW64 实跑通过；`linux-x86`/`linux-arm`/`windows-arm` `@asm` 交叉产物已过结构与 DWARF 校验；`linux-arm` 补充 `clone`/`futex` 线程、`run_capture`、`ffi`/`dl`、OOP RTTI、`Result` `main`、`try`/`defer` 与 64 位浮点转换（待 ARMv7 实机或 QEMU 验证）。
- **`std/net/net` 与运行时修复**：新增 IPv6 套接字与常用选项辅助函数，补齐 32 位 Linux 8 字节 `timeval`；修复 Windows x64 与 Linux x64 上 `xrt_rename_file` 成功后误返回 `false` 的 bug，以及 ARM32/Thumb-2 `copy_mem` 的 `R9` 别名与 x64/ARM64 `E0401` 归属。

## 6. `v0.7.1 → v0.7.2`：`std/net/net` 与 `zx-net` 职责边界收紧（破坏性）

- **破坏性变更说明**：`v0.7.2` 将 `std/net/net.zx` 严格限制为最底层网络原语（`2,685 → 2,381` 行），移除了 `TcpStream` 隐藏行缓冲字段与 `std/time/time` 依赖，并删除了以下 15 个高层便利 API：
  - `TcpStream.{sendAllRaw,sendAll,sendAllTimeout,recvSome,recvExact,readLine,localPort}`
  - `TcpListener.{bind,bindWithBacklog,acceptStream,localPort}`
  - `UdpSocket.{bindStr,localPort}`
  - 顶层 `tcpConnectSocketAddr`、`tcpConnectAddr`
- **迁移方式**：需要快速开发网络应用时，改用官方包 `Zynx-Packages/packages/zx-net`（`NetStream`/`NetListener`/`NetUdp`/`Endpoint`，`engines.zynx = ">=0.7.1 <1.0.0"`，封装更方便省心但底层灵活性不如 `std/net/net`）；自定义协议、原始 `fd`/L2 帧或零缓冲控制继续直接用 `std/net/net`（`bindAndListen`/`acceptFd`/`send`/`recv`/`pollOne`/`getSocketLocalAddr`/`tcpConnectTimeout`/`tcpConnectV6Timeout`）。
- **门禁与版本说明**：新增 `scripts/check_net_boundary.py`（锁定 144 个低层 `pub` 符号白名单）；按 SemVer 2.0.0 `0.y.z` 规则本次移除公共 API 名义建议为 `0.8.0`，经维护者确认以 `v0.7.2` 发布。
