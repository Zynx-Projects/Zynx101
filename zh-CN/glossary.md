# 术语表（人话版速查）

[首页](../index.md) | [第 0 课：快速开始](00-quick-start.md) | [附录 A：文法与 CLI](appendix-a-grammar-and-cli.md)

遇到陌生名词时来这里查。每条只写**一句话人话解释 + 常见误解提醒 + 首次详解章节**。

---

## 基础与工具链 { #basics-and-toolchain }

- **编译器（Compiler）**{ #compiler }：把你写的 `.zx` 文本代码一次性翻译成电脑 CPU 能直接执行的程序（不是边读边跑的解释器）。详解：[第 1 课](01-first-program.md)。
- **原生二进制（Native Binary）**{ #native-binary }：翻译出来的 `.exe` / ELF / Mach-O 文件，直接交给操作系统运行，不需要装 Python/Java 虚拟机。详解：[第 1 课](01-first-program.md)。
- **标准库 `std/`**{ #std-dir }：随编译器一起发布的一堆纯 Zynx `.zx` 文件，提供 `println`、文件读写、容器等常用功能（不在编译器内核里）。详解：[第 1 课](01-first-program.md)、[第 18 课](18-modules-manifests-and-packages.md)。
- **退出码（Exit Code）**{ #exit-code }：程序结束时回给终端的一个整数，`0` 代表正常，`1` 是普通错误/编译失败，`101` 是越界/除零/`!!` 等安全陷阱。详解：[第 1 课](01-first-program.md)。
- **`PATH` 环境变量**{ #path }：操作系统查找命令时依次翻看的文件夹清单；把 `zynxc` 所在目录放进去，终端任意位置都能直接敲 `zynxc`。详解：[第 0 课](00-quick-start.md)。
- **`stage0` 种子编译器**{ #stage0 }：用来从源码重新编译出 Zynx 编译器自身的“旧版成品编译器”；普通学写程序完全用不到它。详解：[首页安装说明](../index.md#install)。
- **UTF-8 BOM**{ #bom }：某些 Windows 编辑器偷偷塞在文件最开头的 3 个隐藏字节；`zynxc` CLI 会自动剥离，但平时建议保存为无 BOM 的 UTF-8。详解：[第 1 课](01-first-program.md)。
- **作用域（Scope）**{ #scope }：一对花括号 `{ ... }` 围出的地盘，在里面创建的局部变量，离开右括号就失效或被清理。详解：[第 2 课](02-values-types-and-expressions.md)、[第 12 课](12-defer-and-raii-lifetime.md)。

---

## 类型与抽象 { #types-and-abstraction }

- **类型推断（Type Inference）**{ #type-inference }：写 `x = 42;` 或 `val n = 10;` 时编译器自己猜出 `x` 是 `int`，不用每次都写类型名。注意函数签名和复杂泛型有时仍需手写标注。详解：[第 2 课](02-values-types-and-expressions.md)。
- **定宽类型（Fixed-Width Type）**{ #fixed-width }：字节长度焊死的数字类型（如 `i32` 固定 4 字节、`u8` 固定 1 字节），跨平台和读写二进制协议时不会变样。详解：[第 3 课](03-fixed-width-and-casts.md)。
- **枚举 / 和类型（`enum` / Sum Type）**{ #enum }：表示“这几选一”的类型（例如结果要么是 `Ok(值)`，要么是 `Err(错误)`），每种情况可附带不同的数据。详解：[第 5 课](05-enums-match-and-any.md)。
- **穷尽 `match`**{ #match }：检查 `enum` 的分支语句，编译器强迫你把每一种可能都写全，漏一种就不让编过。详解：[第 5 课](05-enums-match-and-any.md)。
- **`any` 动态箱**{ #any }：能临时装进任意类型值的 24 字节“盲盒”，取出时要再检查它原本装的是什么类型。详解：[第 5 课](05-enums-match-and-any.md)。
- **`Option<T>` 与 `Result<T, E>`**{ #option-result }：分别表示“可能有值也可能没有（`Some`/`None`）”和“可能成功也可能失败并带原因（`Ok`/`Err`）”，替代空指针和异常。详解：[第 6 课](06-option-result-and-try.md)。
- **`try` 与 `!!`**{ #try-unwrap }：`try expr` 遇到错误会立刻把错往外抛给调用者；`expr!!` 表示“我赌它绝对不空/不出错，赌输就当场退出 `101`”。详解：[第 6 课](06-option-result-and-try.md)。
- **泛型（Generics）**{ #generics }：把类型当成参数 `<T>` 来写函数或容器（如 `Vec<int>`、`Vec<str>`），一套逻辑复用多种类型。详解：[第 8 课](08-generics-and-monomorphization.md)。
- **单态化（Monomorphization）**{ #monomorphization }：编译期把 `pick<T>` 按你真正用到的每种类型（`int`、`str`）各复制并特化成一份专属机器码；运行快、无运行时开销，但用太多种类会增加代码体积。详解：[第 8 课](08-generics-and-monomorphization.md)。
- **重载（Overload）**{ #overload }：允许多个同名函数靠参数类型或个数区分，编译器在调用处挑最合适的一个。详解：[第 7 课](07-functions-overloads-and-ergonomics.md)。

---

## 内存、指针与所有权 { #memory-and-ownership }

- **栈与堆（Stack & Heap）**{ #stack-heap }：栈是函数执行时自动进出的小台面（快、大小固定）；堆是手动或由容器向系统申请的大仓库（能动态变大、必须记得还）。详解：[第 9 课](09-structs-pointers-and-layout.md)、[第 14 课](14-memory-alloc-and-arena.md)。
- **裸指针（Raw Pointer `*T`）**{ #raw-pointer }：只存一个内存地址数字，不自带长度也不做越界检查；写错地址会直接崩溃（C 语义）。详解：[第 9 课](09-structs-pointers-and-layout.md)。
- **切片（Slice `[]T` / `str`）**{ #slice }：打包了“起始地址 + 元素个数（及容量）”的一段连续数据视图；下标访问会自动检查是否越界。详解：[第 10 课](10-slices-strings-and-utf8.md)。
- **胖指针（Fat Pointer）**{ #fat-pointer }：比普通 8 字节地址多带一份信息（通常 16 字节或 24 字节），比如 `str` 带 `{地址, 长度}`、闭包 `Fn` 带 `{函数地址, 环境地址}`、接口带 `{对象地址, itable}`。详解：[第 10 课](10-slices-strings-and-utf8.md)、[第 11 课](11-closures-and-scope-helpers.md)、[第 13 课](13-classes-interfaces-and-oop.md)。
- **浅拷贝（Shallow Copy）**{ #shallow-copy }：复制结构体时只把里面指针的地址数字抄了一份，两份拷贝指向**同一块内存**；改一处另一处跟着变，释放两次会崩溃。详解：[第 9 课](09-structs-pointers-and-layout.md)、[首页值语义总表](../index.md#value-semantics)。
- **悬垂指针（Dangling Pointer）**{ #dangling-pointer }：指向的内存已经被释放或随着函数返回消失了，但手里还捏着旧地址；再读写它是危险的未定义行为。详解：[第 9 课](09-structs-pointers-and-layout.md)、[第 12 课](12-defer-and-raii-lifetime.md)。
- **对齐与 `@repr(C)`**{ #alignment }：CPU 读取多字节数据时要求地址是 4/8 等倍数，结构体字段间可能塞入空白字节（填充）；加上 `@repr(C)` 表示按 C 语言规则排布以便和 C 库对接。详解：[第 9 课](09-structs-pointers-and-layout.md)、[第 20 课](20-ffi-and-c-abi.md)。
- **Move-Only（只移动、勿按值复制）**{ #move-only }：指像 `Vec`/`String`/`Arena` 这样拥有堆资源的类；目前编译器还没禁止复制，但按值拷两份会在离开作用域时重复释放崩溃，应通过 `*T` 指针借用。详解：[首页值语义总表](../index.md#value-semantics)。
- **`Arena`（内存竞技场 / 块分配器）**{ #arena }：先一口气要一大块内存，小对象往里顺序切分，不用时整块一次回收；极快但不会逐个调用元素析构函数。详解：[第 14 课](14-memory-alloc-and-arena.md)。
- **`Rc<T>` 与 `Arc<T>`（引用计数）**{ #rc-arc }：多个地方共享同一份堆数据时记录“还有几个人在用”，归零才自动释放；`Rc` 限单线程，`Arc` 支持多线程（须显式调 `.share()`，直接赋值会双重递减）。详解：[第 15 课](15-reference-counting-rc-arc.md)。

---

## 资源管理、OOP 与诊断 { #resources-oop-diagnostics }

- **LIFO（后进先出）**{ #lifo }：像叠盘子一样，最后放上去的清理任务（`defer` 或局部对象）离开作用域时最先执行。详解：[第 12 课](12-defer-and-raii-lifetime.md)。
- **`defer`**{ #defer }：把一行清理代码登记在当前花括号退出时自动执行，不管你是从末尾出去还是中途 `return`/`try` 返回。注意：`panic` 或 `101` 陷阱会直接退出、不跑 `defer`。详解：[第 12 课](12-defer-and-raii-lifetime.md)。
- **RAII（资源获取即初始化）**{ #raii }：用对象生命周期管资源——构造时拿到文件/内存，离开作用域时自动调用析构函数归还，省得漏写 `free`。详解：[第 12 课](12-defer-and-raii-lifetime.md)、[第 13 课](13-classes-interfaces-and-oop.md)。
- **析构函数（Destructor `~Class()`）**{ #destructor }：类对象销毁时自动执行的收尾函数，用来释放它申请的堆内存或关闭句柄。详解：[第 13 课](13-classes-interfaces-and-oop.md)。
- **虚表（vtable）**{ #vtable }：多态类背后藏着的一张函数地址目录表，让基类指针在运行时能找到子类重写的 `override` 方法（非多态类没有这张表）。详解：[第 13 课](13-classes-interfaces-and-oop.md)。
- **闭包（Closure / `Fn`）**{ #closure }：一段能“打包带走”外层变量的小函数；不可变捕获拷一份值，可变捕获共用一个堆盒子（注意捕获 `this` 逃逸会报 `W0202`）。详解：[第 11 课](11-closures-and-scope-helpers.md)。
- **诊断码（`E0xxx` / `W0xxx` / `EUxxx`）**{ #diagnostics }：`E0xxx` 是编译错误（必须修），`W0xxx` 是编译器警告（如 `W0201`–`W0204`），`EUxxx` 是库作者用 `@error` 定义的契约错误。详解：[第 23 课](23-diagnostics-and-capstone.md)、[附录 B](appendix-b-errors-and-stdlib-matrix.md)。
- **`try { ... }` 块表达式（`0.4.0`）**{ #try-block }：把多步可能返回 `Err` 的调用放进同一个代码块，失败只短路退出当前块并执行块内 `defer`/析构，尾值自动包为 `Ok`。详解：[第 6 课](06-option-result-and-try.md)。
- **`@dep` 与 `@bind`（`0.5.0`）**{ #dep-bind }：`@dep("pkg")` 声明硬依赖门控（缺失时函数不可用，调用报 `E0246`）；`@bind("pkg")` 提升指定包的同名解析优先级（可单独作软绑定，或 `@bind("local")` 显式走本地并抑制 `W0203`）。详解：[第 18 课](18-modules-manifests-and-packages.md)。
- **UB（未定义行为，Undefined Behavior）**{ #ub }：程序越过了语言保证的安全线（如重复释放、使用悬垂指针、数据竞争），结果可能是崩溃、算错或“看起来偶尔正常”，无法靠报错兜底。详解：[第 9 课](09-structs-pointers-and-layout.md)、[第 21 课](21-concurrency-threads-and-async.md)。
---

## `v0.6` 预览新增术语 { #v06-preview-terms }

- **`@allow("copy")`**：显式允许对含 `~Class()` 的类型执行值拷贝或闭包捕获，关闭默认错误 `E0248`。 { #allow-copy }
- **`where` 约束**：上下文泛型约束语法（`Eq`/`Ord`/`Copy`/`interface`），不增加保留关键字，违背报 `E0249`。 { #where-bound }
- **`Weak<T>` / `ArcWeak<T>`**：不增加强引用计数的弱引用句柄，通过 `upgradeBox()` 无锁升级，用于打破引用环。 { #weak-ref }
- **`ZIR`**：Zynx 扁平池块参数 SSA 中间表示（当前为 opt-in `--zir` / `--emit=zir`，覆盖 x86-64 与 ARM64 标量 `i64`/`bool`/`f64`/`void`）。 { #zir }
- **`LSRA`**：线性扫描寄存器分配（Linear Scan Register Allocation），在 `ZIR` 后端按物理寄存器池分配虚拟寄存器。 { #lsra }
- **`Poll<T>` / `Reactor`**：无栈 `async`/`await` 的轮询返回值（`Ready(T)` / `Pending`）与基于 `std/poll` 的单线程事件循环。 { #reactor }
- **`.zp` / `ZPX1` / `ZXA1`**：离线确定性库包格式（`target_id = 0` 纯源码头 + 规范化归档与 `CHECKSUMS`）。 { #zp-format }
