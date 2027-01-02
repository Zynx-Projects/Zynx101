# 术语表（Zynx `v0.7.1`）

> 本页用平实语言解释贯穿教程、编译器诊断与标准库的核心概念，并给出对应学习章节（五轨路径）。

## 基础与工具链

| 术语 | 一句话解释 | 延伸阅读 |
| --- | --- | --- |
| **原生后端** | `zynxc` 直接生成机器码与 PE32+ / ELF64 / Mach-O 可执行文件，不调用 `cc`/`as`/`ld`/`codesign`。 | [02 Hello World](../get-started/02-hello-world.md) |
| **自举（Bootstrap）** | `zynxc` 用自身源码（`compiler_zx/`）编译自己，通过 `stage0 → stage1 → stage2 == stage3` SHA-256 不动点验证构建可复现。 | [编译器内部机制](compiler-internals.md) |
| **外置 `std/`** | 标准库不内嵌在编译器二进制中，而是 38 个 `.zx` 模块（13,827 行，含 `std.zm` 与分类 `mod.zm` 共 49 个文件）的纯 Zynx 源码，按 5 级路径查找。 | [18 模块与包](../tour/18-modules-and-packages.md) |
| **`.zm` 清单** | 模块或项目清单文件（`zynx.zm` / `mod.zm` / `manifest.zm`）。同时支持传统指令式与 TOML 式写法（`[dependencies]` 等）。 | [18 模块与包](../tour/18-modules-and-packages.md) |
| **`zynx.lock`（`lock_version = 2`）** | 记录本地依赖与 SHA-256 的锁文件，支持 TOML `[[package]]` 与旧行式 `ZYNXLOCK1`/`ZYNXLOCK2`；`--no-dep-lock` 仅限本地调试且会打印警告。 | [02 工具链工作流](../guides/02-toolchain-workflow.md) |
| **`.zp` / `ZPX1` / `ZXA1` / `ZPE1` / `ZXD1`** | 平台无关的离线预编译库包格式。8 节 `ZPX1` 携带 `ZXB1`、`ZXI1`、`ZHF1`、`ZXC1` 与 `RS-GF256` 恢复记录 `ZPE1`；`v0.7.1` 新增可选尾部节 `ZXD1` 记录包依赖声明；`--with-source` 可选嵌入 `ZXA1` 源码归档。 | [离线 `.zp` 指南](../packages/guide.md) |
| **`zxpkg`** | 随 `v0.7.x` 默认发行的 7 大纯 Zynx 工具之一，离线本地 `.zp` 库包工具（`pack`/`install`/`import`/`uninstall`/`inspect`/`repair`/`verify`/`list`/`deps`，无网络功能）。 | [01 安装](../get-started/01-install.md) |
| **`wasm32-browser` / `wasm32-wasi`** | `v0.7.x` 提供的两类 WebAssembly 目标（另有 4 个 32 位目标，合计 10 个目标；`v0.7.1` 补齐了 32 位 `@asm("x86"\|"arm")`），支持浏览器在线游乐场与 WASI 运行。 | [05 WASM 与 32 位目标](../guides/05-wasm-and-32bit.md) |
| **确定性构建** | 输出不包含时间戳、随机数、PID 或构建机绝对路径（PE `TimeDateStamp = 0`，异常位置使用规范化相对路径）。 | [编译器内部机制](compiler-internals.md) |
| **安全陷阱（退出码 `101`）** | 默认开启的运行时检查（切片/字符串越界、除零/`INT_MIN / -1`、`!!` 解包失败），向 stderr 打印位置并以 `101` 退出；`--unchecked` 可关闭。 | [03 错误处理](../effective/03-error-handling.md) |
| **`ZPROF1`** | `zynxc --profile <trace>` 或 `std/diag/prof` 生成的轻量性能追踪格式，由 `zxprof` 导出 `summary` / `flamegraph` / `chrome`。 | [文法与 CLI](grammar-and-cli.md) |
| **DWARF v4 / DAP** | `-g`/`--debug` 输出的标准调试信息与 `zxdb dap` 实现的 Debug Adapter Protocol（基于 stdio）。 | [03 诊断排障](../guides/03-debugging-and-diagnostics.md) |

## 类型与抽象

| 术语 | 一句话解释 | 延伸阅读 |
| --- | --- | --- |
| **值语义** | 数据默认直接存放在变量或结构体内，赋值与传参按字节复制（无隐式拷贝构造函数，也无 GC）。 | [02 所有权与值语义](../effective/02-ownership-and-borrowing.md) |
| **定宽数值类型** | 语义层内建解析的非保留字数值类型：`i8`/`i16`/`i32`/`u16`/`u32`/`u64`/`f32`（`i64` 映射 `int`，`f64` 映射 `float`）。 | [03 定宽与转换](../tour/03-fixed-width-and-casts.md) |
| **单态化（Monomorphization）** | 编译期为泛型 `fn<T>` / `struct<T>` / `enum<T>` / `class<T>` 的每个具体类型实参单独生成特化代码，零运行时泛型开销。 | [10 泛型与 `where`](../tour/10-generics-and-where.md) |
| **`where` 约束** | 上下文约束语法（如 `where T: Ord + Copy` 或用户 `interface`），不占用 43 个保留关键字；在单态化时检查，违例报 **`E0249`**。 | [10 泛型与 `where`](../tour/10-generics-and-where.md) |
| **`Option<T>` / `Result<T, E>`** | 泛型枚举：`Option<T>` 表示有值 `Some(T)` 或无值 `None`；`Result<T, E>` 表示成功 `Ok(T)` 或可恢复错误 `Err(E)`。 | [09 `Option`/`Result` 与 `try`](../tour/09-option-result-and-try.md) |
| **`try` / `try { ... }`** | 针对 `Result<T, E>` 的错误传播表达式与短路块表达式；失败时按 LIFO 执行当前作用域 `defer` 与析构后返回 `Err`。 | [09 `Option`/`Result` 与 `try`](../tour/09-option-result-and-try.md) |
| **穷尽性检查** | 要求 `match` 覆盖枚举全部变体、`any` 全部 5 种基础类型，或提供 `_` 通配分支，否则报 `E0213`。 | [08 枚举、`match` 与 `any`](../tour/08-enums-match-and-any.md) |
| **扩展函数（`this` 接收者）** | 顶层函数首个参数加 `this`（如 `fn normSq(this Vec2 v)`），支持 `v.normSq()` 静态调用改写，无虚表开销。 | [06 结构体与方法](../tour/06-structs-and-methods.md) |
| **`Fn(...) => R` 闭包** | 16 字节胖指针 `{code_ptr, env_ptr}`，可捕获外层变量；环境分配使用原子引用计数与每 Lambda `drop_fn`。 | [11 闭包与 `std/core/scope`](../tour/11-closures-and-scope.md) |
| **`alias::Type` 模块限定类型** | 允许在类型注解与泛型位置写 `alias::Type` / `alias::Type<T...>`；`std` 仅作目录前缀，写 `std::Type` 报 `E0200`。 | [18 模块与包](../tour/18-modules-and-packages.md) |

## 内存、指针与所有权

| 术语 | 一句话解释 | 延伸阅读 |
| --- | --- | --- |
| **借用 vs 堆拥有（`str`）** | `str` 仅保存 `{ptr, len}`，不携带所有权标记。字面量、`arg_get`、`env_get`、`String.view()` 为借用（禁 `str_free`）；`read_file`/`try_read_file`/`env_get_owned`/`json_get_str`（成功时）等为堆所有权（须 `str_free`）。 | [07 切片与字符串](../tour/07-slices-and-strings.md) |
| **Move-Only（`E0248`）** | 按值拷贝或捕获任何带 `~Class()` 析构函数的类型默认直接报编译错误 **`E0248`**，防止隐式双释放。 | [02 所有权与值语义](../effective/02-ownership-and-borrowing.md) |
| **`@allow("copy")`** | 显式豁免 Move-Only 检查的属性注解，用于开发者确认按值复制安全时放行 `E0248`；函数级 `@allow("unwrap")` 则豁免 `--strict` 下的 `W0204`。 | [13 类与接口](../tour/13-classes-and-interfaces.md) |
| **`dropInPlace<T>(*T)`** | 编译器提供的原地析构原语；`Vec<T>`/`Deque<T>`/`RingBuf<T>`/`HashMap<K, V>`/`Channel<T>`/`Rc<T>`/`Arc<T>` 均调用它递归释放元素或载荷。 | [16 分配器与 `Arena`](../tour/16-allocators-and-arena.md) |
| **`Arena::registerDrop`** | 为 bump 分配器 `Arena` 注册析构回调，在 `reset()` 或 `~Arena()` 时按 LIFO 逆序执行。 | [16 分配器与 `Arena`](../tour/16-allocators-and-arena.md) |
| **`Rc<T>` / `Arc<T>`** | 库级引用计数智能指针（单线程 / 原子线程安全），显式通过 `share()` 共享；强引用归零时调用 `dropInPlace<T>`。不含环检测。 | [17 `Rc`/`Arc` 与 `Weak`](../tour/17-rc-arc-and-weak.md) |
| **`Weak<T>` / `ArcWeak<T>`** | 配套弱引用，不阻止对象释放；通过 `downgrade()` 创建，经 `upgradeBox()`（`ArcWeak` 为无锁 CAS 升级）安全判活。 | [17 `Rc`/`Arc` 与 `Weak`](../tour/17-rc-arc-and-weak.md) |
| **`@repr(C)`** | 结构体属性，按 C 自然对齐锁定字段布局，供外部 ABI 交互使用（`sizeof` 返回精确字节数）。 | [15 指针与布局](../tour/15-pointers-and-layout.md) |
| **`may-be-freed` 检查** | 编译期保守跟踪局部类指针在直线路径与 `if`/`else`/`match` 分支合并后的 `delete` 状态，重复释放报 `E0244`，释放后使用报 `E0245`（不追踪别名）。 | [15 指针与布局](../tour/15-pointers-and-layout.md) |

## 并发、底层、编译优化与诊断

| 术语 | 一句话解释 | 延伸阅读 |
| --- | --- | --- |
| **`Poll<T>` / `Waker` / `Reactor`** | `std/sync/async` 的无栈异步原语：`Poll<T>` 为 `Ready(T) | Pending`，`Reactor` 封装 `std/sync/poll::Poller`（Linux `epoll` / Windows `IOCP` / macOS `kqueue`）。 | [20 并发与 `async`](../tour/20-concurrency-and-async.md) |
| **上下文 `async fn` / `.await`** | 不新增保留字的无栈协程语法糖，由 `async_lower.zx` 降级为 `<name>__Future` 状态结构体与 `<name>__poll` 函数；不支持位置报 **`E0250`**。 | [20 并发与 `async`](../tour/20-concurrency-and-async.md) |
| **`Channel<T>`** | `std/sync/async` 提供的泛型线程安全消息通道，析构时通过 `dropInPlace<T>` 清理未读元素。 | [20 并发与 `async`](../tour/20-concurrency-and-async.md) |
| **`ZIR`** | Zynx Intermediate Representation：扁平数组存储的块参数 SSA 中间表示（`--zir` / `--emit=zir`，目前为 opt-in 标量原型）。 | [编译器内部机制](compiler-internals.md) |
| **LSRA** | 线性扫描寄存器分配（Linear Scan Register Allocation）。ZIR 针对 Win64 6 个 / SysV 4 个 / ARM64 9 个（`X19`–`X27`）寄存器分配；`mini-LSRA` 则覆盖默认路径的热循环。 | [05 性能与 `-O0..-O3`](../effective/05-performance-and-opt.md) |
| **`@asm("x64"\|"arm64"\|"x86"\|"arm") { ... }`** | MSVC 风格无限制裸内联汇编块，直接引用局部变量/参数/全局/函数，不做优化，按书写顺序生成机器码；跨架构拒绝报 **`E0251`**，指令编码错误报 **`E0411`**。 | [22 FFI 与 `@asm`](../tour/22-ffi-and-inline-asm.md) |
| **`ffi_call_abi`** | 混合 C ABI 跳板原语（另有 `ffi_call_abi_f64` 与驼峰包装），支持最多 16 个整数/指针/`f64` 混合参数跨 Win64 / SysV / AAPCS64 调用外部函数指针。 | [22 FFI 与 `@asm`](../tour/22-ffi-and-inline-asm.md) |
| **`@dep` / `@bind`** | 函数级依赖门控与优先绑定属性：缺依赖或锁校验失败报 `E0246`，`@bind` 无匹配重载报 `E0247`，未标注本地定义遮蔽直接导入警告 `W0203`。 | [18 模块与包](../tour/18-modules-and-packages.md) |
| **`@error("EUXXX", "msg")`** | 顶层编译期用户自定义诊断属性，编码须为 `EU` + 3 位大写十六进制（如 `EU0A3`）。 | [错误码与标准库](errors-and-stdlib.md) |
| **`E0248`–`E0254` / `E0411`–`E0416`** | 核心语义与后端诊断：`E0248` Move-Only；`E0249` `where` 约束；`E0250` `async`/`await`；`E0251` `@asm` 架构；`E0252` use-after-move；`E0253` 返回局部地址；`E0254` 逃逸 `this`；`E0411` 内联汇编校验；`E0412`–`E0416` WASM 与 32 位后端限制。 | [错误码与标准库](errors-and-stdlib.md) |
| **`defer` / RAII** | `defer` 在词法块退出或 `return`/`try` 提前返回时按 LIFO 顺序执行，并与局部 `~Class()` 析构交织。`panic` 与退出码 `101` 陷阱不触发它们。 | [12 `defer` 与 RAII](../tour/12-defer-and-raii.md) |
| **三段制诊断码** | `E0xxx`/`W0xxx`（编译器）、`E1xxx`/`W1xxx`（环境与系统，规划）、`EUxxx`/`WUxxx`（用户自定义，`EUxxx` 已实施）。 | [错误码与标准库](errors-and-stdlib.md) |
