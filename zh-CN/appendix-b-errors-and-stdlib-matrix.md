# 附录 B：错误码总表与标准库能力矩阵

本附录收录 Zynx `v0.5.0` 的当前诊断码表与全部 29 个 `.zx` 标准库模块（含 `std.zm` 共 30 个文件）速查矩阵（具体函数签名与示例请回到对应章节查看）。

---

## 1. 三段制诊断码架构

| 前缀 | 进制 | 作用域 | 默认 CLI 退出码 | 状态 |
| --- | --- | --- | --- | --- |
| `E0XXX` | 十进制 | `zynxc` 编译器诊断 | `1`（CLI 参数/目标错误 `2`） | 已冻结（不重编号） |
| `E1XXX` | 十进制 | 环境与系统引发诊断 | 文件 I/O `3`，其余 `1` | 规划中（新增用） |
| `EUXXX` | 十六进制（`EU000`–`EUFFF`） | 用户 `@error` 与 `panicCode` | 编译期 `1`；运行时由调用者定 | **已实施** |
| `W0XXX` | 十进制 | `zynxc` 编译器警告（与 `E0xxx` 同分区，如 `W0201`） | `0`（不阻断编译） | **已实施** |
| `W1XXX` | 十进制 | 环境与系统引发警告 | `0`（不阻断编译） | 规划中（新增用） |
| `WUXXX` | 十六进制（`WU000`–`WUFFF`） | 用户自定义警告（对齐 `EUXXX`） | `0`（不阻断编译） | 规划中 |

`E2XXX`–`E9XXX` 与 `W2XXX`–`W9XXX` 保留。诊断格式固定为 `error[CODE]: message` / `warning[CODE]: message`（可选 `--> file:line:col`），无颜色、无时间戳。

当前警告码：
- `W0201`（`printf` 在未使用 `%` 说明符时混用 `{name}` 与 `{}`，推荐统一使用 `{name}`）。
- `W0202`（**`0.2.3` 起**：逃逸闭包捕获 `this` 裸指针；栈对象销毁后调用属未定义行为）。
- `W0203`（**`0.5.0` 起**：无 `@bind` 标注函数的本地定义遮蔽直接 `import` 同名声明；`@bind("local")` 可抑制）。
- `W0204`（**`0.5.0` 起**：`--strict` 下出现裸 `!!` 解包；函数级 `@allow("unwrap")` 可豁免）。

---

## 2. 编译器错误码全表（`E0001`–`E0410`）

### 词法错误（`E00xx`）

| 码 | 含义 |
| --- | --- |
| `E0001` | 非法字符 |
| `E0002` | 未闭合块注释（支持嵌套） |
| `E0003` | 未闭合字符串或字符串内含裸换行 |
| `E0004` | 非法转义序列（含 `\xNN`） |
| `E0005` | 非法整数字面量（如非法十六进制） |

### 语法、模块与包错误（`E01xx`）

| 码 | 含义 |
| --- | --- |
| `E0100` | 期望某个 token 或声明格式错误 |
| `E0101` | 期望标识符 |
| `E0102` | 期望类型 |
| `E0103` | 期望表达式 |
| `E0104` | 期望模式 |
| `E0105` | 块 / 结构体 / 枚举 / 类 / 接口 / `match` 中意外 EOF |
| `E0106` | 非法函数或 Lambda 体 |
| `E0107` | 模块/清单：缺失或循环 `import`、未知 `.zm` 指令、找不到 `std/` |
| `E0108` | `.zp` 包损坏、截断、magic 错误或 ABI 版本不兼容 |

### 语义错误（`E02xx`）

| 码 | 含义 |
| --- | --- |
| `E0200` | 未声明变量、函数、类型；未导入 `std/console` 使用 `printf` |
| `E0201` | 同作用域重名声明、重复标签或局部变量 |
| `E0202` | 类型不兼容、运算符/字面量越界或非法、`printf` 格式串错误 |
| `E0203` | `null` 或 `[]` 缺少显式类型上下文 |
| `E0204` | 向 `val` 赋值或执行 `++`/`--` |
| `E0205` | `++`/`--` 需要可变左值；类外使用 `this` |
| `E0206` | 非法调用、实参数量不匹配、命名参数位置错误、`printf` 缺参 |
| `E0207` | 未知字段、属性或非法成员访问 |
| `E0208` | 不可索引类型或非法下标 |
| `E0210` | 结构体字面量非法（字段缺失、重复或未知） |
| `E0211` | 枚举构造非法（未知变体或载荷数量错误） |
| `E0212` | 非法类型位置、空结构体/枚举、按值递归环、继承环、泛型类自引用 |
| `E0213` | `match` 不穷尽或模式与 scrutinee 类型不匹配 |
| `E0214` | 循环外 `break`/`continue`、非法 `goto` 目标（跳入嵌套块/未定义） |
| `E0215` | 多返回值解构非法 |
| `E0216` | 不支持的 `@extern`/`@export` ABI 或签名（含泛型/变参） |
| `E0217` | Lambda 捕获检查失败 / 捕获闭包不能转换为裸函数指针 `fn` |
| `E0218` | 非法 `defer` 位置或非调用表达式；`goto` 跨越 `defer` 注册点 |
| `E0220` | 缺少 `fn main` 或 `main` 签名非法 |
| `E0222` | 递归调用仍处于返回类型推断中的函数 |
| `E0225` | `@export("c")` 函数含非 FFI-safe 类型、泛型或变参 |
| `E0230` | 对象切片：派生类值赋给基类值变量 |
| `E0231` | 泛型方法不能标记为 `virtual` 或 `override` |
| `E0232` | 访问不可见的 `private`/`protected` 成员 |
| `E0233` | `override` 非虚方法或签名不匹配 |
| `E0234` | 类未实现接口要求的方法 |
| `E0240` | `try` 出现在非 `Result<_, E>` 返回函数中 |
| `E0241` | `try` 操作数不是 `Result<T, E>` |
| `E0242` | `try` 的错误类型与外层函数不匹配 |
| `E0243` | `--strict` 下出现隐式变量声明（附编辑距离 ≤ 2 拼写建议） |
| `E0244` | 重复 `delete` 同一类指针（`0.2.2` 直线路径；`0.2.3` 起合并 `if`/`else`/`match` 分支，不含别名） |
| `E0245` | `delete` 后解引用/访问字段/下标（`0.2.2` 直线路径；`0.2.3` 起合并 `if`/`else`/`match` 分支，不含别名） |
| `E0246` | `@dep` 依赖缺失导致的不可用函数或入口 `main` 调用（`0.5.0` 起） |
| `E0247` | `@bind` 指定包存在同名符号但无匹配重载签名（不回退，`0.5.0` 起） |

### 原生后端与链接错误（`E04xx`）

| 码 | 含义 |
| --- | --- |
| `E0400` | 输入对象文件格式非法（ELF64 / COFF / Mach-O） |
| `E0401` | 原生后端不支持的构造或外部符号、未解析符号、找不到库 |
| `E0402` | 原生后端内部不变量（未绑定标签、ARM64 分支超范围等） |
| `E0410` | 重复强符号（无 COMDAT/弱符号去重） |

> 保留与退役说明：当前 `zynxc` 不会发出 `E0006`、`E0007`、`E0109`、`E0300`–`E0399`（已退役的历史 C99 后端段）、`E0403` 等编号；未列出的空号（如 `E0209`、`E0219`、`E0221`、`E0223`–`E0229`、`E0235`–`E0239`）为保留位，永不复用。

---

## 3. 标准库能力与所有权矩阵（`std/`）

| 模块 | 核心类型 / 函数 | 资源释放 / 所有权 | Windows x64 / Linux x64 / macOS ARM64 |
| --- | --- | --- | --- |
| `std/console` | `print`/`println`/`eprint`/`eprintln`/`printf`/`read_line_checked`/`input` | `read_line*` 返回 owned `str`（`str_free`） | 全三端 |
| `std/mem` | `alloc`/`realloc_bytes`/`copy_bytes`/`free`/`str_free`/`zeroBytes`/`allocArray<T>`/`allocZeroed<T>`/`reallocArray<T>`/`allocBytesAligned`/`freeAligned`/`sliceFromParts<T>` | 调用方 `free`（对齐版用 `freeAligned`）；**`0.2.3` 起**三端分配失败均返回 `null`（`0.2.2` Linux `mmap` 失败可能返回无效地址） | 全三端 |
| `std/arena` | `Arena(blockSize)`/`allocBytes`/`reset`/`bytesUsed`/`arenaAlloc<T>`/`arenaAllocZeroed<T>` | `~Arena()` 整块释放 | 全三端 |
| `std/rc` | `RcBox<T>`/`ArcBox<T>`/`rcNewBox`/`arcNewBox`/`Rc<T>`/`Arc<T>`（含 `0.5.0` `tryGet()`） | 计数归零自动 `free`（无弱引用） | 全三端 |
| `std/option` | `Option<T>`/`isSome`/`isNone`/`unwrapOr`（兼容 `option_*`） | 值语义 | 全三端 |
| `std/result` | `Result<T, E>`/`IoError`/`fs_read_file`/`fs_write_file`（兼容 `OptionInt`/`ResultInt`/`ResultStr`） | 值语义 | 全三端 |
| `std/scope` | `let`/`also`/`run` | 纯转发 | 全三端 |
| `std/string` | `String`/`StringBuilder`/`str_starts_with`/`str_ends_with`/`str_contains`/`str_trim` | `String`/`StringBuilder` 自动 RAII | 全三端 |
| `std/vec` | `Vec<T>`（`push`/`pop`/`get`/`set`/`len`/`is_empty`/`clear`） | 自动 RAII | 全三端 |
| `std/collections` | `Deque<T>`/`RingBuf<T>`/`BitSet`/`HashMap<K, V>`/`hashInt`/`eqInt`/`hashStr`/`eqStr`（旧 `IntList`/`StrIntMap` 弃用） | 自动 RAII | 全三端 |
| `std/json` | `JsonBuf`/`jb_*`/`json_find_raw`/`json_get_str`/`json_get_int` | `JsonBuf` 需 `jb_free` | 全三端 |
| `std/math` | `PI`/`E`/`abs*`/`min*`/`max*`/`clamp*`/`sqrtFloat`/`powInt`/`Complex`/`Matrix` | `Matrix` 自动 RAII | 全三端 |
| `std/fs` | `read_file`/`write_file`/`append_file`/`file_exists`/`file_size`/`remove_file`/`rename_file`/`try_read_file`/`try_file_size` | `read_file`/`try_read_file` 返回 owned `str` | 全三端 |
| `std/io` | 重导出 `console` + `fs`；`readTextInto`/`writeText`/`appendText` | `readTextInto` 写入 RAII `String` | 全三端 |
| `std/dir` | `is_dir`/`is_file`/`is_symlink`/`mkdir`/`rmdir`/`dir_open`/`dir_next`/`read_dir`/`dir_list`/`mkdir_all`/`remove_dir_all`/`getcwd`/`chdir` | `DirEntries` 需 `dir_entries_free` | 全三端 |
| `std/path` | `path_is_abs`/`path_basename`/`path_dirname`/`path_ext`/`path_join` | `path_join`（双非空）返回 owned `str` | 全三端 |
| `std/os` | `OS_*`/`ARCH_*`/`arg_count`/`arg_get`/`env_get`/`arg_or`/`env_or`/`os_id`/`arch_id`/`run_cmd`/`exit_proc`/`panic`/`panicCode` | `arg_get`/`env_get` 为**借用**（**已知缺陷：Windows 下 `env_get` 每次调用内部会分配并泄漏**）；`panic`/`panicCode` **不展开栈** | 全三端 |
| `std/process` | `run_capture`/`run_capture_clean`/`proc_run`/`ProcessOutput`/`runProcessInto` | `ProcessOutput` 自动 RAII；`run_capture` 需 `str_free` | 全三端 |
| `std/time` | `clock_monotonic_ns()` | 值语义 | 全三端 |
| `std/sync` | `sleep_ms`/`AtomicInt`/`Mutex`/`WaitGroup`/`ORDER_*`/`atomicNew`/`atomicLoad`/`atomicStore`/`atomicFetchAdd`/`atomicCompareExchange`/`Lock` | `Lock` 自动 RAII | 全三端 |
| `std/thread` | `Thread`/`spawn_thread`/`join_thread` | 显式 `join_thread` | Win64 `CreateThread` / Linux `clone(0x250F00)` / macOS `pthread` |
| `std/async` | `IntChannel`/`chan_*`/`Executor`/`exec_*`（当前仅特化 `IntChannel`，无泛型 `Channel<T>`） | 需 `chan_free`/`exec_free` | 全三端 |
| `std/ffi` | `C_INT_SIZE`/`C_SIZE_T_BYTES`/`C_CHAR_SIZE`/`dl_open`/`dl_sym`/`dl_close`/`dl_error`/`lastDlError`/`openLibResult`/`loadSymResult`/`ffi_call6`/`openLib`/`loadSym`/`closeLib`/`ffiCall0..5` | 显式 `closeLib`；`dl_error()` 为**非线程安全**全局静态槽 | Win64/macOS 完整；Linux 静态 ELF64 `dl_open` 返回 `null` 并经 `dl_error()` 给出原因 |
| `std/net` | `AF_INET`/`SOCK_STREAM`/`SOCK_DGRAM`/`IPPROTO_*`/`netInit`/`encodeSockAddrV4`/`TcpStream`/`TcpListener`/`tcpConnectFd`/`UdpSocket`/`HttpRequestLine`/`parseHttpRequestLine` | RAII 自动 `close()` | Win64 `ws2_32` / Linux `linux_syscall6` / macOS `libSystem` |
| `std/prof` | `prof_reset`/`prof_begin`/`prof_end`/`prof_flush` | 全局缓冲 | 全三端 |
| `std/dbg` | `DBG_MAX_MEM_IO`/`DbgRunResult`/`dbg_validate_range`/`dbg_read_checked`/`dbg_write_checked`/`dbg_launch_child`/`dbg_platform_backend_name` | 仅 `zxdb` 使用 | 全三端 |
| `std/entropy` | OS 硬件熵源与内存清零原语（`0.4.0` 从 `std/crypto` 拆分） | 供 `std/rand` 等复用 | Win64 `bcrypt.dll` / Linux `getrandom`+`/dev/urandom` / macOS `arc4random_buf` |
| `std/crypto` | `CryptoError`、OS CSPRNG（`randomBytes`/`randomBytesOrPanic`/`randomU64`/`randomHex`/`rngBackendName`）、`ctEqual`/`secureZero`、严格 `hex*`/`base64*`/`base64Url*NoPad`、SHA-256/512（一次性 + 流式 RAII `Sha256`/`Sha512`）、HMAC-SHA256/512、HKDF-SHA256、PBKDF2-HMAC-SHA256、ChaCha20-Poly1305（RFC 8439 + `SealRandomNonce`） | **deprecated (v0.6)，计划 v0.7 迁出**；纯 Zynx Tier 1（未经独立安全审计）；`[]u8` 主推零分配（`*Hex` 返回 owned `str` 须 `str_free`） | 全三端 |
| `std/rand` | `RandError`、`SplitMix64`、`Rng`（`Xoshiro256**`：`rngFromSeed`/`rngFromState`/`rngFromDevice`/`rngFromOs`/`nextU64`/`nextBool`/`nextFloat`/`nextFloatRange`/`nextIntBound`/`nextIntRange`/`fillBytes`/`jump`）、`shuffleSlice`/`shuffleRaw`/`choose`、`deviceEntropySource`/`deviceRandomBytes`/`deviceRandomBytesOrPanic`/`deviceRandomU64`/`deviceRandomIntRange`、全局 `randU64`/`randBool`/`randFloat`/`randIntBound`/`randIntRange` | `Rng`/`SplitMix64` **非密码学安全**，禁用于密钥/令牌/nonce/口令；`deviceRandom*` 直通 `std/crypto` OS 硬件熵源且无弱 PRNG 回退；暂不含正态分布 | 全三端 |

---

## 4. 值语义与 Move-Only 速查

完整的拷贝/赋值/元素析构/env 释放契约见 [首页「值语义与 Move-Only 类型总表」](../index.md#value-semantics)。高频诊断速查：

- `E0202`：多义大类（类型不匹配、字面量越界、`printf` 格式错等），以消息文本为准。
- `E0214`：循环外 `break`/`continue` 或非法 `goto` 目标。
- `E0217`：捕获闭包传给裸函数指针 `fn(...) => R`（改用 `Fn(...) => R`）。
- `E0243`：`--strict` 模式下存在隐式变量声明（显式写类型名或 `val`）。
---

## `v0.6` 预览补充：错误码 `E0248`–`E0250` 与拆包矩阵 { #v06-preview-matrix }

| 诊断码 | 默认级别 | 说明 |
| --- | --- | --- |
| `E0248` | Error | 拷贝或捕获带 `~Class()` 析构函数的类型未标 `@allow("copy")`（原 `W0205` 已升级） |
| `E0249` | Error | 泛型实参违反上下文 `where T: Bound` 约束 |
| `E0250` | Error | 不支持的 `async fn` / `.await` 位置（含 `async fn main`、泛型 `async fn`、函数外 `.await`、嵌套 `defer`、绑定/非 void 返回 `void` 异步调用） |

### 标准库拆包变动（当前 `std/`：**29 个 `.zx` 模块 / 7,452 行**）

| 原位置（`v0.5.0`） | 现位置（`v0.6` 预览） | 说明 |
| --- | --- | --- |
| `std/crypto.zx` | 官方包 [`zx-crypto`](packages/zx-crypto.md) `0.1.0` | OS 熵源与清零保留在 `std/entropy` |
| `std/math.zx`（`Complex` / `Matrix`） | 官方包 [`zx-matrix`](packages/zx-matrix.md) `0.2.0` | 标量与 FDLIBM 超越函数留在 `std/math` |
| `std/net.zx`（`HttpRequestLine` / `parseHttpRequestLine`） | 官方包 [`zx-http`](packages/zx-http.md) `0.1.0` | TCP/UDP/二层原语留在 `std/net`；新增 `std/poll` |
