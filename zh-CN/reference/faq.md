# 常见问题 FAQ（Zynx `v0.7.1`）

大家用 Zynx `v0.7.1` 时常问的几个设计取舍、常见坑和排查办法。

## 为什么 Zynx 没有 Rust 式借用检查器？

Zynx 的目标是保持编译器简单、纯自举、编译迅速且心智模型贴近 C，因此不引入生命周期标注与全程序借用检查。取而代之的是务实的轻量护栏：带 `~Class()` 类型默认 Move-Only（`E0248`）、保守的跨分支 `may-be-freed` `delete` 检查（`E0244`/`E0245`）、逃逸 `this` 错误（`E0254`）、use-after-move 检查（`E0252`）、返回局部地址检查（`E0253`）、`Fn` 闭包原子 RC + `drop_fn`，以及默认开启的越界/除零/`INT_MIN / -1`/`!!` 运行时安全陷阱（退出码 `101`）。参见 [02 所有权与值语义](../effective/02-ownership-and-borrowing.md)。

## 为什么保留 43 个关键字，却把 `where`、`async`、`.await` 做成上下文语法？

为了守住向后兼容与零破坏性承诺：已有的变量名或函数名（如 `let`、`where`、`async`、`await`）不会因为语言升级突然变成语法错误。`where` 仅在泛型声明头后生效，`async` 仅在 `async fn` 位置生效，`.await` 仅在后缀成员位置生效。参见 [文法与 CLI](grammar-and-cli.md)。

## 为什么 `std/` 里没有 `crypto`、`http`、`matrix`？

为了把核心标准库控制在紧凑可审计的体积内（当前 38 个 `.zx` 模块 / 13,827 行，含 `std.zm` 与分类 `mod.zm` 共 49 个文件），避免领域协议拖慢自举或绑架发布节奏。密码学、矩阵/复数、HTTP 请求行解析与 DNS 已拆出至官方包仓库（`zx-core`、`zx-bigint`、`zx-dns`、`zx-crypto`、`zx-matrix`、`zx-http`、`zx-ui`、`zx-example`）；核心 `std/` 只保留跨平台基础原语（如 OS 熵源 `std/math/entropy`、TCP/UDP/L2 `std/net/net` 与 FDLIBM 标量数学 `std/math/math`）。参见 [官方包总览](../packages/index.md)。

## 为什么 `dl_open` 在 Linux 静态 ELF64 上返回 `null`？

`zynxc` 在 Linux x64 上默认产出**零动态链接器依赖的静态 ELF64**（不链接 `libc.so` / `ld-linux`），进程内没有动态符号加载器 `dlopen`。因此 `std/sys/ffi::dl_open` 在 Linux 静态二进制上固定返回 `null`，`openLibResult` 返回可读原因。替代方案：系统调用走 `std/sys/os::linux_syscall6`，进程内函数指针走 `ffi_call6` 或 `ffi_call_abi`。参见 [错误码与标准库](errors-and-stdlib.md)。

## 为什么 `ZIR` 永不折叠浮点数？

IEEE-754 浮点对 `NaN` 载荷、`-0.0` 符号、次正规数与舍入方向极为敏感。编译期十进制往返或代数化简（如 `x + 0.0`、`x * 0.0`）可能静默改变 `-0.0` 或掩盖 `NaN`。因此无论在 `opt.zx` 还是 `zir.zx` 中，Zynx 均**禁止浮点折叠与代数化简**（`opt.zx` 仅原样传播 `EX_FLOAT` 字面量文本），确保优化前后行为严格一致。参见 [编译器内部机制](compiler-internals.md)。

## 什么时候该用 `@asm`、`ffi_call_abi` 还是 `linux_syscall6`？

| 需求场景 | 首选工具 | 原因 |
| --- | --- | --- |
| Linux 静态 ELF64 调用内核系统调用 | `std/sys/os::linux_syscall6` | 无需动态加载器，直接复用标准库声明 |
| 跨 Win64 / SysV / AAPCS64 调用外部 C 函数指针（最多 16 个混合整数/指针/`f64` 参数） | `std/sys/ffi::ffi_call_abi` / `ffi_call_abi_f64` | 自动处理各平台整数/浮点寄存器与栈参数布局 |
| 访读硬件寄存器（如 `cntvct_el0`、`rdtsc`）、特殊指令或手写热路径 | `@asm("x64"|"arm64"|"x86"|"arm") { ... }` | 不做优化，按书写顺序生成机器码，代价是失去跨架构可移植性（跨架构报 `E0251`） |

参见 [04 C ABI 与 `@asm` 边界](../effective/04-interop-and-unsafe.md)。

## 为什么 `panic` 以 `1` 或 `101` 退出且不执行 `defer`？

Zynx **没有异常与栈展开机制**：

- 标准库 `std/sys/os::panic(msg)` 与 `panicCode(code, msg)` 向 stderr 打印消息后直接以 **`1`** 退出；
- 编译器生成的运行时安全陷阱（越界、除零、`INT_MIN / -1`、`!!` 解包失败）向 stderr 打印 `panic: <reason> at <rel-file>:<line>`（设置 `ZYNX_BACKTRACE=1` 可打印帧指针回溯）后直接以 **`101`** 退出。

两者均不执行 `defer` 或 `~Class()`。需要按 LIFO 确定性清理的可恢复错误，请始终使用 `Result<T, E>` + `try`（或 `try { ... }` 块表达式）。参见 [03 错误处理](../effective/03-error-handling.md)。

## 为什么 `import "std/io"` 只加载了部分模块？怎么关掉？

从 `v0.7.1` 起，编译器在构建可执行文件时默认开启三阶段非递归导入规划，会对 `std/*/mod.zm` 伞模块里没被引用的子模块做保守裁剪（想看裁剪明细加 `--import-plan`，想彻底关闭加 `--no-import-opt`；打包 `.zp` 或编库 `--lib=*` 时自动关闭）。

## 为什么 `zxpkg install` 会拦着不让我装包？

`v0.7.1` 的 `zxpkg install`/`import` 默认读取包里的 `ZXD1` 依赖元数据（老包回退 `ZXB1`/`ZXA1`），如果缺少必选依赖或 SemVer 2.0 范围不匹配，就会回滚并报错退出（可选 `@dep`/`@bind` 只警告）。可以用 `zxpkg deps --tree --optimize` 看清楚缺什么；确实需要临时跳过检查时加 `--no-deps-check`。

## 为什么 `zxpkg` 是纯离线的？

在官方托管包中心上线前，让包工具保持纯离线、确定性与可审计（无网络代码、无第三方 TLS/HTTP 栈依赖、零隐藏拉取）更符合 Zynx 的零依赖理念。`zxpkg pack/import/verify/list` 只处理本地 `ZPX1`/`ZXA1` `.zp` 归档与 SHA-256 校验（防 Zip-Slip、拒符号链接、`CHECKSUMS` 逐项验证）。

## `zx-crypto` 经过安全审计了吗？

**没有。** `zx-crypto` 是纯 Zynx Tier 1 实现（复用 `std/math/entropy` 的 OS 硬件熵源与清零原语），**未经独立第三方密码学安全审计**。它适合学习、内部原型与非高风险工具；涉及资金、监管合规或高威胁边界的生产系统，请通过 `std/sys/ffi` 调用经过审计的系统或成熟密码学库。参见 [`zx-crypto`](../packages/zx-crypto/index.md)。
