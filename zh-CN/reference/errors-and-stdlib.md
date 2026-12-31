# 错误码（`E0001`–`E0416`）与 38 模块标准库矩阵（Zynx `v0.8.0-alpha.1`）

> 本页汇总 Zynx `v0.8.0-alpha.1` 的三段制诊断架构（含源码片段、`note:`、默认 `help:` 与 `zynxc explain <code>`）、警告码 `W0108`/`W0201`–`W0204`、完整错误码表 `E0001`–`E0416`、以及外置标准库 **38 个 `.zx` 模块（13,827 行，含 `std.zm` 与分类 `mod.zm` 共 49 个文件）**。若要查询已从 `v0.5.0` 迁出或移除的接口与旧诊断，请参阅 [从 `v0.5.0` 迁移至 `v0.6.0`](v05-to-v06-migration.md)。

## 1. 三段制诊断架构

所有诊断输出采用固定无色格式 `error[CODE]: message` / `warning[CODE]: message`（可选 `--> rel-path:line:col`），绝不写入构建机绝对路径。

| 前缀 | 进制 | 定位 | 默认 CLI 退出码 | `v0.6.0` 状态 |
| --- | --- | --- | --- | --- |
| `E0xxx` | 十进制 | `zynxc` 编译器诊断（词法/语法/模块/语义/原生与 WASM 后端） | `1`（用法/目标为 `2`） | **已实施**（`E0001`–`E0416`） |
| `E1xxx` | 十进制 | 环境与系统引发诊断（缺 `std/`、`std_hash` 不匹配、I/O、OOM） | I/O 为 `3`，其余 `1` | 规划中（不迁移既有 `E0xxx`） |
| `EUxxx` | 十六进制（`EU` + 3 位大写十六进制） | 用户自定义诊断（`0x000`–`0xFFF`，如 `EU0A3`） | 编译期 `1`；运行期由 `panicCode` 决定 | **已实施**（`@error("EUXXX", "msg");` 与 `std/sys/os::panicCode`） |
| `W0xxx` | 十进制 | `zynxc` 编译器警告 | 不影响退出码（`0`） | **已实施**（`W0108`、`W0201`–`W0204`） |
| `W1xxx` | 十进制 | 环境与系统警告 | 不影响退出码（`0`） | 规划中 |
| `WUxxx` | 十六进制（`WU` + 3 位大写十六进制） | 用户自定义警告（`WU000`–`WUFFF`） | 不影响退出码（`0`） | 规划中 |

> 运行期安全陷阱（切片/字符串越界、除零/`INT_MIN / -1`、`!!` 解包失败）向 stderr 打印 `panic: <reason> at <rel-file>:<line>` 并以 **`101`** 退出；标准库 `std/sys/os::panic` 与 `panicCode` 以 **`1`** 退出；两者均不展开栈，不运行 `defer` 或 `~Class()`。

## 2. 警告码表（`W0108`、`W0201`–`W0204`）

| 码 | 含义 | 处置建议 |
| --- | --- | --- |
| `W0108` | 使用已弃用的扁平 `std/<name>` 导入路径 | 改为分类路径（如 `std/io/console`、`std/core/mem`） |
| `W0201` | `printf` 在未使用 `%` 格式说明符的前提下混用 `{name}` 与 `{}` | 推荐统一使用 `{name}` |
| `W0203` | 无 `@bind`（且非 `@bind("local")`）时，本地顶层定义遮蔽了直接 import 的同名声明 | 添加 `@bind("local")` 或改用 `alias::name` |
| `W0204` | `--strict` 下使用了后缀 `!!`（所在顶层函数未标注 `@allow("unwrap")`） | 改用 `Option`/`Result` 匹配或显式标注 `@allow("unwrap")` |

> 逃逸闭包捕获 `this` 已升级为默认错误 **`E0254`**；拷贝或捕获带 `~Class()` 析构函数的类型已升级为默认错误 **`E0248`**。运行 `zynxc explain <code>` 可直接查看任意诊断说明与修复建议；传 `--diag=short` 可切回单行简版输出。

## 3. 完整错误码表（`E0001`–`E0416`）

### 3.1 词法错误（`lib/zynx_syntax/lexer.zx`）

| 码 | 含义 |
| --- | --- |
| `E0001` | 非法或意外字符 |
| `E0002` | 未闭合块注释 `/* ...` 或未闭合 `@asm` 块 |
| `E0003` | 未闭合字符/字符串字面量、未闭合转义或字符串内裸换行 |
| `E0004` | 非法转义（含 `\xNN`）、空字符 `''`、多字节 `'ab'` 或非 ASCII 字符字面量 |
| `E0005` | 非法或溢出 64 位整数的十进制/十六进制/二进制/八进制字面量（如裸 `9223372036854775808`） |

### 3.2 语法、模块与包错误（`parser.zx` / `module.zx` / `native/zp.zx`）

| 码 | 含义 |
| --- | --- |
| `E0100` | 期望特定 token、属性格式错误（含无效 `@error`/`@allow` 语法）或声明格式错误 |
| `E0101` | 期望标识符 |
| `E0102` | 期望类型（或单括号类型后缺少 `=>`） |
| `E0103` | 期望表达式 |
| `E0104` | 期望 `match` 模式 |
| `E0105` | 块 / 结构体 / 枚举 / 类 / 接口 / `match` 中意外 EOF |
| `E0106` | 非法函数或 Lambda 体（期望 `{` 或 `=>`） |
| `E0107` | 模块/清单错误：缺失或循环 `import`、重复或非法别名（含 `as std`）、找不到 `std/`、`.zm` 语法错误或未知指令 |
| `E0108` | `.zp` 包错误：magic 非法、截断、ABI 版本不支持、`ZXA1` 校验失败 |

### 3.3 语义错误（`sema.zx` / `async_lower.zx`）

| 码 | 含义 |
| --- | --- |
| `E0200` | 未声明的变量/函数/类型；未导入 `std/io/console` 使用 `printf`；使用目录前缀 `std::X` |
| `E0201` | 同作用域重名声明、重复标签或重复局部变量 |
| `E0202` | 类型不兼容、字面量超范围、`printf` 格式串错误、非 `slice`/`str` 的 `for-range` 等 |
| `E0203` | `null`、`[]` 或无上下文 `try { ... }` 块缺少显式类型上下文 |
| `E0204` | 向不可变 `val` 赋值或执行 `++`/`--` |
| `E0205` | `++`/`--` 需要可变左值；在类方法外使用 `this` |
| `E0206` | 非法调用、实参数量不匹配、`printf` 占位符缺参、跨模块无限定调用歧义（提示 `alias::name`） |
| `E0207` | 未知结构体/类字段、`str`/切片属性或非法成员访问 |
| `E0208` | 不可索引类型或非法下标 |
| `E0210` | 结构体字面量非法（未知/缺失/重复字段，或泛型结构体缺类型实参） |
| `E0211` | 枚举构造非法（未知枚举/变体或载荷数量错误） |
| `E0212` | 非法类型位置、泛型实参个数错/非泛型/递归超限、空结构体/枚举、按值递归环、继承环 |
| `E0213` | `match` 不穷尽、模式与 scrutinee 不匹配，或非 `any` 使用类型模式 |
| `E0214` | 循环外 `break`/`continue`、未声明 `goto` 标签或跳入嵌套作用域 |
| `E0215` | 多返回值解构需要匹配的元组 |
| `E0216` | 不支持的 `@extern` ABI、泛型或变参 `@extern` 函数 |
| `E0217` | 捕获闭包不能转为裸函数指针 `fn(...) => R`，或 Lambda 非法捕获外层变量 |
| `E0218` | 非法 `defer` 位置（`if`/`while`/`match` 内）或非调用；`goto` 跨越 `defer` 注册点 |
| `E0220` | 缺少入口 `fn main` 或 `main` 签名非法 |
| `E0222` | 递归调用仍处于返回类型推断中的函数 |
| `E0225` | `@export("c")` 函数包含泛型、变参或非 FFI-safe 参数/返回类型 |
| `E0230` | 对象切片：派生类值赋给基类值变量 |
| `E0231` | 泛型方法不能标记 `virtual` 或 `override` |
| `E0232` | 访问不可见的 `private` / `protected` 成员 |
| `E0233` | `override` 非虚方法或签名不匹配 |
| `E0234` | 类未实现 `interface` 要求的方法 |
| `E0240` | `try` 出现在非 `Result<_, E>` 函数且不在 `try { ... }` 块内 |
| `E0241` | `try` 操作数不是 `Result<T, E>` |
| `E0242` | `try` 错误类型与外层函数或 `try` 块错误类型不匹配 |
| `E0243` | `--strict` 下出现隐式变量声明（附编辑距离 ≤ 2 的拼写建议） |
| `E0244` | 保守 `may-be-freed` 检测到重复 `delete` 同一局部类指针 |
| `E0245` | 保守 `may-be-freed` 检测到 `delete` 后继续使用指针 |
| `E0246` | 调用或 `main` 因 `@dep` 缺失或 `zynx.lock` 哈希校验未通过而不可用 |
| `E0247` | `@bind("pkg")` 指定包无匹配签名的重载（绝不回退本地或其它导入） |
| **`E0248`** | **按值拷贝或捕获带 `~Class()` 析构函数的类型（未标注 `@allow("copy")`）** |
| **`E0249`** | **泛型 `where` 约束失败、未知类型参数或未知约束名** |
| **`E0250`** | **非法 `async`/`await` 用法（`async fn main`、泛型 `async fn`、绑定/返回 void async 结果、缺少显式局部类型、非直接调用 `.await`、条件/循环内 `defer` 等）** |
| **`E0251`** | **非法 `@asm` 架构声明（须为 `"x64"` 或 `"arm64"`）或跨架构编译（绝不静默跳过）** |
| **`E0252`** | **use-after-move（move-only 局部变量移动或 `dropInPlace` 后再用，或在循环内移动外层变量）** |
| **`E0253`** | **返回局部栈变量/值参地址（含值字段/值数组索引、`if`/`match` 分支尾、1 跳局部别名与 `async fn` 内 `&local`）** |
| **`E0254`** | **逃逸闭包捕获裸 `this`（已由 `W0202` 升级为硬错误）** |

### 3.4 原生后端、WASM、32 位与内联汇编错误（`compiler_zx/native/*` / `zir.zx`）

| 码 | 含义 |
| --- | --- |
| `E0400` | 输入对象文件格式非法（ELF64 / COFF / Mach-O ARM64） |
| `E0401` | 原生/WASM 后端不支持的外部符号、原生原语或未解析符号 |
| `E0402` | 原生后端内部不变量（未绑定标签、ARM64 分支超范围）或 `ZIR` 校验器失败 |
| `E0410` | 链接器发现重复强符号 |
| **`E0411`** | **内联汇编检查器错误（未知助记符/伪指令、非法寄存器/寻址/操作数/立即数范围、未定义或重复局部标签、后端架构断言不匹配）** |
| **`E0412`** | **目标不支持的构造或选项（如 WASM 上的 `goto`、`--zir`、`-g`、`--emit=obj`、`--lib=static|dynamic`）** |
| **`E0413`** | **`@extern("wasm")` / `@export("wasm")` 签名含无法映射到 WASM 值类型的参数或返回值** |
| **`E0414`** | **WASM 导入或导出名重复，或导入模块名非法** |
| **`E0415`** | **WASM 内存参数非法（如栈大于初始内存、总容量超出 4 GiB）** |
| **`E0416`** | **对象或静态数据超出 32 位目标寻址限制（4 GiB）** |

> 空缺编号（如 `E0209`、`E0219`、`E0221`、`E0223`–`E0224`、`E0226`–`E0229`、`E0235`–`E0239`、`E03xx`、`E0403`–`E0409`）当前未分配。

## 4. 外置标准库 38 模块目录（13,827 行 `.zx` / 含 `.zm` 共 49 文件）

自 `v0.7.0` / `v0.8.0-alpha.1` 起，`std/` 按 10 个分类目录组织（`core`、`collections`、`text`、`io`、`sys`、`net`、`sync`、`time`、`math`、`diag`），共 **38 个 `.zx` 文件 / 13,827 行**（含 `std.zm` 与分类 `mod.zm` 共 **49 个文件**）。新增模块包括 `collections/sort`、`sys/sys`、`sys/wasm_rt`、`net/net`（IPv4/IPv6/CIDR/MAC）、`time/tzdata`、`text/regex`、`text/charset`、`text/i18n` 与 `math/math` 溢出安全函数（`checkedAdd`/`Sub`/`Mul`/`Div`/`Rem`/`Neg`/`Abs`、`divCeil`/`divFloor`）。下表保留核心教学模块速查（完整 API 请配合 `zynxc` + `zxdoc` 生成）：

| # | 模块 | 行数 | 主要类型与函数 | 备注 / 平台边界 |
| ---: | --- | ---: | --- | --- |
| 1 | `std/core/arena` | 199 | `Arena`（`allocBytes`/`registerDrop`/`reset`/`bytesUsed`）、`arenaAlloc<T>`、`arenaAllocZeroed<T>` | 分块 bump 分配；`reset()`/`~Arena()` LIFO 调析构回调 |
| 2 | `std/sync/async` | 358 | `Poll<T>`、`Waker`/`wakerWake`/`noopWaker`、`YieldOnce`/`yieldOnce`、`Reactor`、`Channel<T>`、`Executor` | 支撑 `async fn`/`.await`；`~Channel()` 析构未读元素 |
| 3 | `std/collections/collections` | 506 | `Deque<T>`、`RingBuf<T>`、`BitSet`、`HashMap<K, V>`（`hashInt`/`eqInt`/`hashStr`/`eqStr`） | 泛型 RAII 容器，自动调用 `dropInPlace<T>` |
| 4 | `std/io/console` | 574 | `print`/`println`/`eprint`/`eprintln`、`read_byte`/`read_line`/`read_line_checked`/`input`、`print_bool`/`print_int`/`print_float`、`printf`、`flush_stdout`/`flush_stderr` | 统一 `{name}`/`{}`/`%spec`；`read_line*` 成功返回堆所有权 `str` |
| 5 | `std/diag/dbg` | 62 | `dbg_validate_range`、`dbg_read_checked`、`dbg_write_checked`、`dbg_launch_child` | 仅供 `zxdb` 使用的隔离调试原语 |
| 6 | `std/io/dir` | 258 | `is_dir`/`is_file`/`is_symlink`、`mkdir`/`mkdir_all`/`rmdir`/`remove_dir_all`、`dir_open`/`try_dir_open`/`dir_next`/`dir_close`、`read_dir`、`getcwd`/`chdir` | 不跟随符号链接；`DirEntries` 须 `dir_entries_free` |
| 7 | `std/math/entropy` | 278 | `EntropyError`、`entropyBackendName`、`entropyBytesRaw`/`entropyBytes`/`entropyBytesOrPanic`/`entropyU64`、`zeroSensitiveRaw` | OS 硬件熵源（Win `BCryptGenRandom` / Linux `getrandom`→`/dev/urandom` / macOS `arc4random_buf`） |
| 8 | `std/sys/ffi` | 225 | `C_INT_SIZE`/`C_SIZE_T_BYTES`/`C_CHAR_SIZE`、`dl_open`/`dl_sym`/`dl_close`/`dl_error`、`openLib`/`loadSym`/`closeLib`、`openLibResult`/`loadSymResult`、`ffi_call6`/`ffi_call_abi`/`ffi_call_abi_f64`/`ffiCall0..5`/`ffiCallAbi`/`ffiCallAbiF64`/`ffiCallInts` | Win64/macOS 动态加载可用；Linux 静态 ELF64 `dl_open` 返回 `null`；`openLibResult`/`loadSymResult` 互斥锁线程安全 |
| 9 | `std/io/fs` | 33 | `read_file`/`try_read_file`、`write_file`/`append_file`、`file_exists`/`file_size`/`try_file_size`、`remove_file`/`rename_file` | UTF-8 路径；优先 `try_read_file` 或 `std/core/result::fs_read_file` |
| 10 | `std/io/io` | 53 | 聚合 `std/io/console` 与 `std/io/fs`，提供 `readTextInto`/`writeText`/`appendText` | 返回 `Result<int, IoError>` 并由 `String` 管理缓冲 |
| 11 | `std/text/json` | 252 | `JsonBuf`（`jb_new`/`jb_as_str`/`jb_free`）、`json_find_raw`、`json_get_str`、`json_get_int` | **冻结不扩张**；`json_get_str` 成功时须 `str_free` |
| 12 | `std/math/math` | 686 | `PI`/`E`、标量运算、`isnan`/`isinf`/`floor`/`ceil`/`round`/`fmod`/`exp`/`log`/`log2`/`pow`/`sin`/`cos`/`tan`/`atan`/`atan2` | 纯 Zynx IEEE-754 双精度 FDLIBM（`pow` 最大约 `<= 13 ULP`） |
| 13 | `std/core/mem` | 178 | `alloc`/`realloc_bytes`/`copy_bytes`/`free`/`str_from_parts`/`str_free`、`zeroBytes`/`allocArray<T>`/`allocZeroed<T>`/`reallocArray<T>`/`allocBytesAligned`/`freeAligned`/`sliceFromParts<T>` | 内容未指定；OOM 统一返回 `null`；`str_free` 仅用于堆拥有串 |
| 14 | `std/net/net` | 1,270 | `TcpListener`/`TcpStream`/`UdpSocket`、`tcpConnectFd`/`tcpConnectTimeout`/`parseIpv4`、`PollFd`/`pollFds`/`pollOne`、L2 `MacAddr`/`EthHeader`/`parseMac`/`ifaceIndex`/`ifaceMacAddr`/`L2Socket` | 仅基础 C/S、TCP/UDP 与二层原语（Win 无内置原始 L2）；无 DNS/HTTP 扩张 |
| 15 | `std/core/option` | 46 | `Option<T>`、`option_is_some`/`option_is_none`/`option_unwrap_or`、`isSome`/`isNone`/`unwrapOr` | 单态化泛型可选值 |
| 16 | `std/sys/os` | 96 | `OS_*`/`ARCH_*`、`os_id`/`arch_id`、`arg_count`/`arg_get`/`arg_or`、`env_get`/`env_or`/`env_get_owned`、`run_cmd`/`exit_proc`/`panic`/`panicCode`、`linux_syscall6` | `arg_get`/`env_get` 为借用（禁 `str_free`）；`env_get_owned` 须 `str_free` |
| 17 | `std/io/path` | 61 | `path_is_abs`、`path_basename`、`path_dirname`、`path_ext`、`path_join` | `path_join` 返回堆所有权 `str` 须 `str_free` |
| 18 | `std/sync/poll` | 514 | RAII `Poller`（`isValid`/`backendName`/`add`/`modify`/`remove`/`post`/`wait`/`close`）、`PollEvent`、`POLL_READ`/`POLL_WRITE`/`POLL_ERROR`/`POLL_HUP` | Linux `epoll` / Windows `IOCP` / macOS `kqueue` |
| 19 | `std/sys/process` | 83 | `run_capture`/`run_capture_clean`/`run_cmd_capture_raw`、RAII `ProcessOutput`/`runProcessInto` | `run_capture*` 非空 `stdout`/`stderr` 须 `str_free` |
| 20 | `std/diag/prof` | 96 | `prof_reset`、`prof_begin`、`prof_end`、`prof_flush` | 生成 `ZPROF1` 追踪供 `zxprof` 消费 |
| 21 | `std/math/rand` | 494 | `RandError`、`SplitMix64`、`Rng`（`Xoshiro256**`）、`shuffleSlice`/`shuffleRaw`/`choose`、`deviceRandom*` | `Rng`/`SplitMix64` **非密码学安全**；密码学用途选 `deviceRandom*` 或 `std/math/entropy` |
| 22 | `std/core/rc` | 383 | `Rc<T>`/`Weak<T>`/`Arc<T>`/`ArcWeak<T>`、`RcBox<T>`/`ArcBox<T>`、`rcNewBox<T>`/`arcNewBox<T>`、`tryGet` | 归零调 `dropInPlace<T>`；无环检测 |
| 23 | `std/core/result` | 47 | `Result<T, E>`、`IoError`、`result_is_ok`/`result_is_err`/`result_unwrap_or`、`fs_read_file`/`fs_write_file` | 配合 `try` 传播错误并按 LIFO 清理 |
| 24 | `std/core/scope` | 19 | `let(value, transform)`、`also(value, action)`、`run(block)` | `let` 不是保留关键字 |
| 25 | `std/text/string` | 711 | `str_starts_with`/`str_ends_with`/`str_contains`/`str_trim`、`indexOf`/`strDup`/`split`/`join`/`replace`/`parseInt`/`parseFloat`/`formatFloat`、RAII `String`/`StringBuilder` | `strDup`/`join`/`replace`/`formatFloat` 返回堆串须 `str_free`；`split` 写借用切片 |
| 26 | `std/sync/sync` | 155 | `sleep_ms`、`ORDER_*`、`AtomicInt`、`Mutex`、RAII `Lock`、`WaitGroup` | 原生原子指令；`Mutex`/`WaitGroup` 为自旋原语 |
| 27 | `std/sync/thread` | 19 | `Thread`、`spawn_thread`、`join_thread` | 原生 OS 线程（`pthread` / `clone`+`futex` / `CreateThread`） |
| 28 | `std/time/time` | 271 | `clock_monotonic_ns`/`monotonicNs`、`wallClockUnixSec`/`wallClockNs`、`DateTime`/`unixToUtcDateTime`、`formatRfc3339`/`formatRfc3339Ns` | `formatRfc3339*` 返回堆串须 `str_free` |
| 29 | `std/collections/vec` | 95 | 泛型 RAII `Vec<T>`（`push`/`pop`/`get`/`set`/`len`/`is_empty`/`clear`/`asSlice`） | `pop`/`get` 返回 `Option<T>`；自动调 `dropInPlace<T>` |

> 合计：`std/*.zx` = **29 个模块 / 8,022 行**（+ `std.zm` = **30 个文件**）。

## 5. `std/` 裸 `null` 返回审计表（非破坏性策略）

底层裸指针原语保持签名不变（避免破坏编译器自举依赖与零开销 C ABI），新代码优先选用高层安全包装：

| 模块 | 接口 | 处置 | 保留原因 / 安全替代 |
| --- | --- | --- | --- |
| `std/sys/ffi` | `dl_open`、`dl_sym`、`openLib`、`loadSym` | 保留 + 新增包装 | 低层系统库加载原语；优先使用 `openLibResult` / `loadSymResult` |
| `std/core/rc` | `Rc::get`、`Arc::get` | 保留 + 新增包装 | 零开销裸指针原语；安全访问优先 `Rc::tryGet` / `Arc::tryGet`（`Option<*T>`） |
| `std/core/mem` | `alloc`、`realloc_bytes`、`allocArray`、`allocZeroed`、`reallocArray`、`allocBytesAligned` | 保留 + 标注 | `compiler_zx/` 与 `std/` 依赖的底层分配原语；`null` 表示长度 `<= 0` 或 OOM |
| `std/core/arena` | `Arena::allocBytes`、`arenaAlloc`、`arenaAllocZeroed` | 保留 + 标注 | 对应 `std/core/mem` 的 bump 分配原语；`null` 表示 `arena == null` 或长度 `<= 0` |
