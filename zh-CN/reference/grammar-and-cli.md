# 文法、43 关键字、优先级与 CLI 全表（Zynx `v0.7.1`）

汇总 Zynx `v0.7.1` 的词法、保留关键字、字面量、运算符优先级、核心 EBNF、`=>` 五种用法以及全部 **7 个随包工具** 的 CLI 参数与退出码。

## 1. 词法与 43 个保留关键字

- **源文件**：UTF-8（CLI 读取时剥离 BOM；库级 lexer 不处理）；CRLF 视为换行；单文件上限 4 GiB（`u32` span）。
- **注释**：`//` 单行注释与支持任意深度嵌套的 `/* ... */` 块注释。
- **标识符**：ASCII `[A-Za-z_][A-Za-z0-9_]*`（不支持 Unicode 标识符）。

**基础关键字（28 个）**：

```text
import  fn      struct  enum    match   defer   return
if      else    loop    while   for     goto    break   continue
val     true    false   null    as      sizeof
int     u8      float   bool    str     void    any
```

**OOP、链接与错误传播关键字（15 个）**：

```text
class       interface   pub         private     protected
virtual     override    static      this        super
new         delete      is          link        try
```

> 合计 **43 个保留字**，编译器不内置 `print` / `println` 等 I/O 关键字。

### 非关键字的上下文 / 内建 / 属性标识符

| 标识符 | 分类 | 说明 |
| --- | --- | --- |
| `where` | 上下文约束词 | 紧跟泛型声明头（`fn`/`struct`/`enum`/`class`）时解析为 `where T: Bound`；其他位置可作普通变量名 |
| `async` / `.await` | 上下文协程词 | `async fn` 声明异步函数，后缀 `.await` 挂起等待；其他位置不保留 |
| `i8` `i16` `i32` `i64` `u16` `u32` `u64` `f32` `f64` | 内建定宽数值类型 | 在语义层解析（`i64` → `int`，`f64` → `float`） |
| `extern` `export` `repr` `error` `allow` `dep` `bind` `asm` | `@` 属性名 | 由 `@` + 标识符 + 括号组成（如 `@asm("x64") { ... }`、`@allow("copy")`） |
| `Fn` | 闭包类型记号 | 词法上为 `TK_IDENT`，类型位置解析为 16B 捕获闭包 `Fn(...) => R` |
| `let` | 普通标识符 | **不是**关键字；`std/core/scope` 直接导出 `let(value, transform)` |

## 2. 字面量

| 类别 | 写法与规则 |
| --- | --- |
| **整数** | 十进制、`0b`/`0B` 二进制、`0o`/`0O` 八进制、`0x`/`0X` 十六进制，支持 `_` 分隔；位进制支持 64 位位模式 |
| **`INT_MIN`** | `-9223372036854775808` 可直接书写（含 `match` 模式），由解析器折叠；裸正十进制 `9223372036854775808` 报 `E0005`（除非 `u64` 期望类型） |
| **字符** | 单引号单字节 ASCII 字符 `'a'`、`'\n'`、`'\x41'`；默认 `u8`（可按整数期望类型推断，如 `i8` 须 `<= 127`）；空 `''`、多字节 `'ab'`、非 ASCII 报 `E0004` |
| **浮点** | 小数 `1.5` 或指数 `1e9`、`1.5e-3`，小数点后必须跟数字，须为有限值 |
| **字符串** | 双引号 UTF-8（支持 `\\` `\"` `\'` `\n` `\r` `\t` `\0` `\xNN` `\uXXXX` `\u{H...}`；禁裸换行）与 raw string `r"..."` / `r#"..."#` |
| **布尔 / 空** | `true`、`false`、`null`（均为保留关键字） |

> 完整支持双引号字符串与 raw string（`r"..."`、`r#"..."#`）以及 Unicode 转义 `\uXXXX` / `\u{H...}`（禁代理项）。

## 3. 13 级运算符优先级（高 → 低）

| 优先级 | 类别 | 运算符 / 形式 | 结合性 |
| ---: | --- | --- | --- |
| 13 | 后缀 | `expr(...)` `expr[i]` `expr.field` `expr++` `expr--` `expr!!` `T::member` | 左 |
| 12 | 前缀 / 构造 / 传播 | `-x` `!x` `~x` `*x` `&x` `++x` `--x` `try expr` `sizeof(Type)` `new T(...)` | 右 |
| 11 | 转换 / 检查 | `expr as Type` `expr is Type` | 左 |
| 10 | 乘除取余 | `*` `/` `%` | 左 |
| 9 | 加减 | `+` `-` | 左 |
| 8 | 移位 | `<<` `>>` | 左 |
| 7 | 关系比较 | `<` `<=` `>` `>=` | 左 |
| 6 | 相等比较 | `==` `!=` | 左 |
| 5 | 按位与 | `&` | 左 |
| 4 | 按位异或 | `^` | 左 |
| 3 | 按位或 | `\|` | 左 |
| 2 | 逻辑与 | `&&` | 左 |
| 1 | 逻辑或 | `\|\|` | 左 |

赋值（`=` `+=` `-=` `*=` `/=` `%=` `&=` `|=` `^=` `<<=` `>>=`）与 `delete expr;` 处于语句层，不产生值（不能写 `a = b = c;`）。嵌套泛型右尖括号 `>>`（如 `Option<Option<int>>`）在类型位置自动拆分。

## 4. 核心 EBNF（含 `v0.7.x` 特性）

```ebnf
ImportDecl   := "import" ( STRING ("as" IDENT)? | "std" "::" "{" IDENT ("," IDENT)* "}" ) ";"
Program      := TopLevelItem* EOF
FnDecl       := FnAttr* Vis? "async"? "fn" IDENT TypeParams? "(" ParamList? ")"
                ( "=>" Type )? WhereClause? ( Block | "=>" Expr ";" )
FnAttr       := "@" ("dep" | "bind" | "allow") "(" STRING ")"
WhereClause  := "where" WherePred ("," WherePred)*
WherePred    := IDENT ":" IDENT ("+" IDENT)*

Type         := "int" | "u8" | "float" | "bool" | "str" | "void" | "any"
              | IDENT ("::" IDENT)? ("<" TypeList ">")?
              | "*" Type | "[" "]" Type
              | "fn"? "(" TypeList? ")" "=>" Type
              | "Fn" "(" TypeList? ")" "=>" Type
              | "(" Type "," Type ("," Type)* ")"

Stmt         := Block | LoopStmt | WhileStmt | ForCStmt | ForRangeStmt
              | LabelStmt | GotoStmt | DeferStmt | ReturnStmt
              | "break" ";" | "continue" ";" | DeleteStmt | AsmStmt
              | LetStmt | MultiAssignStmt | AssignStmt | ExprStmt

AsmStmt      := "@" "asm" "(" ("\"x64\"" | "\"arm64\"" | "\"x86\"" | "\"arm\"") ")" "{" AsmRawBody "}"
PostfixExpr  := PrimaryExpr (CallSuffix | IndexSuffix | FieldSuffix
              | "." "await" | "++" | "--" | "!" "!")*
```

> 关键说明：`alias::Type` / `alias::Type<T...>` 允许跨模块限定类型注解（`std::Type` 报 `E0200`）；`where` 约束支持 `Eq`、`Ord`、`Copy` 与用户声明 `interface`（违例报 `E0249`）；`@asm` 的 `AsmRawBody` 作为原始 `TK_ASM_BODY` token 保留，不做语法改写或优化。

## 5. `=>` 的五种用法

| 场景 | 示例 | 含义 |
| --- | --- | --- |
| 函数返回类型 | `fn add(int a, int b) => int { ... }` | 分隔参数列表与返回类型 |
| 单表达式函数体 | `fn double(int x) => int => x * 2;` | 隐式返回（可省略返回类型写 `fn double(int x) => x * 2;`） |
| 函数 / 闭包类型 | `fn(int) => int` / `Fn(int) => int` | 分隔函数类型参数与返回类型 |
| Lambda 表达式 | `(int x) => int => x * k` | 分隔 Lambda 签名与体 |
| `match` 分支 | `Some(v) => v,` | 分隔模式与分支结果 |

## 6. 全部 7 个随包工具 CLI 参考

`v0.7.1` 默认随包分发全部 **7 个纯 Zynx 工具**（`--version` 均输出 `0.7.1`）。

### 6.1 `zynxc`（原生与 WASM 编译器 / 运行器）

```text
zynxc lex     <file.zx>
zynxc parse   <file.zx>
zynxc explain <code>
zynxc build   <file.zx|file.zm> [options] [-o <out>]
zynxc run     <file.zx|file.zm> [options]
zynxc --help | -h | --version | -V
```

| 选项 | `build` | `run` | 说明 |
| --- | :---: | :---: | --- |
| `--std-dir <dir>` | 是 | 是 | 第 1 级标准库目录覆盖 |
| `--target <triple>` | 是 | 兼容宿主 | 10 个目标：`windows-x64`、`linux-x64`、`linux-arm64`、`macos-arm64`、`linux-x86`、`windows-x86`、`linux-arm`、`windows-arm`、`wasm32-browser`（别名 `wasm32`/`wasm`）、`wasm32-wasi`（别名 `wasi`） |
| `-O0` / `-O1` / `-O` (`-O2`) / `-O3` | 是 | 是 | 优化等级（默认 `-O0`；`-g` 强制降级为 `-O0`） |
| `--diag=short` | 是 | 是 | 单行简版诊断输出（默认输出源码片段、`note:` 与 `help:`） |
| `--no-prelude` | 是 | 是 | 关闭自动导入 `std/core/{mem,option,result}` prelude |
| `--no-import-opt` | 是 | 是 | 关闭可执行文件默认开启的 `std/*/mod.zm` 保守裁剪 |
| `--import-plan` | 是 | 是 | 打印三阶段导入规划、裁剪节点与缓存统计 |
| `--no-system-pkgs` | 是 | 是 | 禁用 User/Global 系统级 `.zp` 查找（等价 `ZYNX_NO_SYSTEM_PKGS=1`） |
| `--reproducible` | 是 | 否 | PE32+/COFF 时间戳归零，保证字节级复现 |
| `--fp-contract=off\|fast` | 是 | 是 | 控制 ARM64 NEON 浮点乘加融合（默认 `off` 严格 IEEE-754，`fast` 允许 `fmadd`/`fmla.2d`） |
| `--page-size 4096\|16384\|65536` | 是 | 是 | 设置 `linux-arm64` ELF64 页对齐（默认 `65536`） |
| `--target-cpu <name>` / `--target-feature <list>` | 是 | 是 | 指定目标 CPU 与可选指令特性（如 ARM64 NEON/扩展特性） |
| `--wasm-stack-size <bytes>` | 是 | 是 | 设置 WASM 影子栈大小 |
| `--wasm-initial-memory <pages>` | 是 | 是 | 设置 WASM 初始线性内存页数（64 KiB/页） |
| `--wasm-max-memory <pages>` | 是 | 是 | 设置 WASM 最大线性内存页数（上限 65536 页） |
| `--wasm-reactor` | 是 | 否 | 生成仅初始化不调用 `exit` 的 WASM reactor 模块 |
| `--zir` | 是 | 是 | 启用 opt-in ZIR 标量 SSA 后端 |
| `--emit=zir` | 是 | 否 | 输出 ZIR 文本转储（默认后缀 `.zir`） |
| `-g` / `--debug` | 是 | 是 | 生成 DWARF v4 调试信息（强制 `-O0`） |
| `--strict` | 是 | 否 | 禁止隐式变量声明（报 `E0243`）并对未豁免 `!!` 发 `W0204` |
| `--unchecked` | 是 | 否 | 关闭切片/字符串越界、除零、`INT_MIN / -1` 与 `!!` 运行时检查 |
| `--no-dep-lock` | 是 | 是 | 跳过 `@dep` 的 `zynx.lock` 哈希校验（每次打印警告，禁用于 CI/发布） |
| `--timings` | 是 | 是 | 向 stderr 打印 `load+parse`/`sema`/`opt`/`codegen`/`emit`/`total` 耗时 |
| `--profile <trace.zprof>` | 是 | 否 | 写出 `ZPROF1` 编译追踪文件（供 `zxprof` 分析） |
| `--emit=obj` | 是 | 否 | 输出目标文件（`.obj` / `.o`），允许无 `main` |
| `--lib=static`（别名 `--lib`） | 是 | 否 | 输出静态库（`.lib` / `.a`），允许无 `main` |
| `--lib=dynamic`（别名 `--lib=shared`） | 是 | 否 | 输出动态库（`.dll` / `.so` / `.dylib`），允许无 `main` |
| `--lib=zp`（别名 `--emit=zp`） | 是 | 否 | 输出 8 节 `ZPX1` `.zp` 包（`std/*` 作隐式工具链依赖不打入载荷） |
| `--emit-header <path.h>` | 是 | 否 | 生成对应 C 头文件 |
| `-L <dir>` / `-L<dir>` | 是 | 是 | 添加库与 `.zp` 包查找目录 |
| `-l <lib>` / `-l<lib>` | 是 | 是 | 链接外部库名 |

> **退出码**：`0` 成功 · `1` 词法/语法/模块/语义/代码生成错误 · `2` CLI 用法错误或不支持的主机/目标 · `3` 文件读写失败（运行期安全陷阱为 **`101`**）。`run` 写入临时文件运行后删除，并支持 `zynxc run app.zx -- <args...>` 向程序透传命令行参数。

### 6.2 `zxtest`（原生测试运行器）

```text
zxtest [--root <dir>] [--std-dir <dir>] [--zynxc <path>] [--opt] [--binfmt-verify] [--fixed-point]
zxtest --verify-binfmt [-q] [--allow-no-gnu-stack] [--allow-no-aslr] <file>...
zxtest doc | --docs-only
```

- `--opt`：加跑优化管线测试。
- `--binfmt-verify`：调用纯 Zynx `lib/zynx_binfmt/verify.zx`（零 Python）校验生成产物格式（ELF64、PE32+ ASLR/`.reloc`、COFF64、Mach-O SHA-256 签名、静态库、`ZPX1`/`ZXA1` `.zp`）。
- `--verify-binfmt <file>...`：独立校验任意二进制或 `.zp` 文件（`-q`/`--quiet` 静默输出；`--allow-no-gnu-stack` / `--allow-no-aslr` 放宽对应安全检查）。
- `--fixed-point`：执行 3 阶段自举不动点校验。

### 6.3 `zxfmt`（无损 CST 格式化器）

```text
zxfmt <path...>                     # 格式化并输出到 stdout
zxfmt --write (-w) <path...>        # 原地格式化
zxfmt --check (-c) <path...>        # 检查格式（0=已规范，1=有差异）
zxfmt --verify <path...>            # 校验无损 CST、幂等性与注释保留
zxfmt --recursive (-r) <dir...>     # 递归处理目录内全部 .zx（跳过符号链接）
```

> `@asm` 块（`TK_ASM_BODY` 及配套花括号）按原样逐字节透传，绝不重排或改写汇编文本。

### 6.4 `zxdoc`（文档提取与标记检查器）

```text
zxdoc <file|dir> -o <out_dir> [--format md|txt|html] [--all]
zxdoc <file|dir> --symbol <name> [--format txt|md|html]    # 别名 --fn
zxdoc --check <file|dir>
zxdoc --deny-missing <file|dir>
zxdoc --check-markers <file|dir>
```

> 递归扫描目录时自动跳过 `.git`、`target`、`tests/invalid` 与 `differential/invalid` 子目录（避免有意设计的负例夹具误报）。

### 6.5 `zxdb`（DWARF v4 调试器与 DAP）

```text
zxdb inspect <binary>               # 检查二进制头、DWARF 类型/函数/栈帧/行号
zxdb symbols <binary>               # 列出函数符号与地址范围
zxdb addr2line <binary> <hex_addr>  # 地址反查函数与 file:line:col
zxdb run <binary> [--break <sym>]   # 按 DWARF 断点启动二进制
zxdb dap                            # 在 stdio 上启动 DAP 服务端
zxdb --help | --version
```

### 6.6 `zxprof`（`ZPROF1` 性能分析器）

```text
zxprof chrome <trace.zprof> [-o out.json] [--binary <bin>]
zxprof flamegraph <trace.zprof> [-o out.folded] [--binary <bin>]
zxprof summary <trace.zprof> [--binary <bin>]
zxprof --help | --version
```

### 6.7 `zxpkg`（离线 `.zp` 本地库包工具，无网络功能）

```text
zxpkg pack [<entry.zx>] [--dir <dir>] [-o <out.zp>] [-L <dir>...] [-O0|-O1|-O2|-O3] [--with-source] [--recovery <1..10>] [--zynxc <bin>] [--std-dir <dir>] [--lock <file>]
zxpkg install <file.zp> [--project|--user|--global|--scope <s>] [--dir <dir>] [--sha256 <hex>] [--auto-repair] [--no-deps-check]
zxpkg import <file.zp> [--project|--user|--global|--scope <s>] [--dir <dir>] [--sha256 <hex>] [--auto-repair] [--no-deps-check]
zxpkg uninstall <name> [--project|--user|--global|--scope <s>] [--dir <dir>]
zxpkg deps [<name|file.zp>] [--project|--user|--global|--all|--scope <s>] [--dir <dir>] [--lock <file>] [--tree] [--optimize] [--json] [--include-std] [--no-system-pkgs] [--strict] [--check]
zxpkg inspect <file.zp>
zxpkg repair <damaged.zp> [-o <out.zp>]
zxpkg verify [--project|--user|--global|--all|--scope <s>] [--dir <dir>] [--lock <file>] [--no-deps-check] [--strict]
zxpkg list [--project|--user|--global|--all|--scope <s>] [--dir <dir>] [--lock <file>]
zxpkg init <name> [--dir <dir>]
zxpkg build [--dir <dir>] [--zynxc <bin>] [--std-dir <dir>]
zxpkg lock [--dir <dir>] [--lock <file>]
zxpkg --help | --version
```

- `pack`：仅面向 `lib`，输出 8 节 `ZPX1` 预编译包（`ZXB1` + `ZXI1` + `ZHF1` + `ZXC1` + `ZPE1`），默认 `-O2` 优化、`--recovery 5`；`--with-source` 额外嵌入压缩 `ZXA1` 源码。
- `install` / `import`：校验 SHA-256（含可选 `--sha256 <hex>` / `--auto-repair`）、防路径穿越、拒绝符号链接，支持 Project / User / Global 三作用域安装并更新 `zynx.zm` 与 TOML `zynx.lock`（`lock_version = 2`）。
- `inspect` / `repair`：检查 `ZPX1` 元数据与 `ZXI1` 公开接口，或利用 `RS-GF256` 恢复记录修复受损 `.zp`。
- `verify` / `list`：校验/列出已安装包与锁文件（传 `--all` 覆盖全部三作用域）。
