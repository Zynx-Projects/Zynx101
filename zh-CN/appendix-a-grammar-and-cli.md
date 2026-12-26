# 附录 A：形式文法、关键字、优先级与 CLI 全表

本附录完全自包含，提供 Zynx `0.5.0` 的 43 个关键字、字面量、13 级运算符优先级、核心 EBNF 文法与全部 CLI 工具速查。

---

## 1. 关键字全表（43 个保留字）

- **核心关键字（28 个）**：
  `import` `fn` `struct` `enum` `match` `defer` `return`
  `if` `else` `loop` `while` `for` `goto` `break` `continue`
  `val` `true` `false` `null` `as` `sizeof`
  `int` `u8` `float` `bool` `str` `void` `any`
- **OOP / 链接 / 错误传播关键字（15 个）**：
  `class` `interface` `pub` `private` `protected`
  `virtual` `override` `static` `this` `super`
  `new` `delete` `is` `link` `try`

**不是保留字**但具有特殊语义的名字：
- 定宽类型（语义层内建解析）：`i8` `i16` `i32` `i64` `u16` `u32` `u64` `f32` `f64`
- 属性标识符（配合 `@` 使用）：`extern` `export` `repr` `error` `allow` `dep` `bind`
- 捕获闭包类型（仅类型位置）：`Fn`
- 标准库函数名：`let` `also` `run`（`std/scope`）

---

## 2. 字面量与词法规则

| 类别 | 规则 |
| --- | --- |
| 源文件 | UTF-8（CLI 自动剥离入口 BOM）；最大 4 GiB（`u32` span） |
| 标识符 | ASCII `[A-Za-z_][A-Za-z0-9_]*` |
| 注释 | `//` 单行；`/* ... */` **任意深度嵌套**块注释；`///` 外部文档；`//!` 模块文档 |
| 整数 | 十进制、`0x`/`0X`、`0b`/`0B`、`0o`/`0O`，支持 `_` 分隔，支持直接写 `-9223372036854775808`（裸 `9223372036854775808` 仅限 `u64`） |
| 字符 | 单字节 ASCII/转义字符字面量 `'a'`、`'\n'`、`'\x41'`（默认 `u8`，支持整数期望类型推断，禁空/多字节/Unicode `'\u{...}'`） |
| 浮点 | 十进制小数（`1.5`）或指数（`1e9`、`1.5e-3`），必须有限 |
| 字符串 | 双引号 UTF-8，支持 `\\` `\"` `\'` `\n` `\r` `\t` `\0` `\xNN`，禁裸换行，无 raw string |

符号集：
```text
(  )  {  }  [  ]  ,  ;  .  ...  :  ::  =>  @
+  -  ++  --  *  /  %  ~  &  |  ^  <<  >>
=  ==  !=  <  <=  >  >=  &&  ||  !
+=  -=  *=  /=  %=  &=  |=  ^=  <<=  >>=
```

---

## 3. 完整运算符优先级表（由高到低）

| 优先级 | 类别 | 运算符 / 形式 | 结合性 |
| ---: | --- | --- | --- |
| 13 | 后缀 | `expr(...)` `expr[i]` `expr.field` `expr++` `expr--` `expr!!` `T::member` | 左 |
| 12 | 前缀 / 构造 / 传播 | `-x` `!x` `~x` `*x` `&x` `++x` `--x` `try expr` `sizeof(Type)` `new T(...)` | 右 |
| 11 | 转换 / 类型检查 | `expr as Type` `expr is Type` | 左 |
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

赋值（`=` `+=` `-=` `*=` `/=` `%=` `&=` `|=` `^=` `<<=` `>>=`）与 `delete expr;` 属于**语句层**，不产生值。

> **符号集与优先级补充**：
>
> - 后缀非空/解包运算符写作 `!!`（两个 `!` 令牌）；`0.5.0` 起支持直接写 `INT_MIN`（`-9223372036854775808`），高位于 `u64` 场景可用 `0x...` 或裸 `9223372036854775808`。
> - 字符串 `\xNN` 表示 **Unicode 标量 U+00NN 的 UTF-8 编码**（非 C 原始字节）。
> - 优先级陷阱：`a as int + b` 等价于 `(a as int) + b`；`1 << 2 + 1` 等价于 `1 << (2 + 1)`；`try x as T` 建议加括号写作 `(try x) as T`。
> - 下方 EBNF 为**核心文法速览**（完整权威文法含 `Block`、`Stmt`、`Expr`、`MatchArm`、`Lambda`、`DeferStmt` 见编译器仓库 `docs/grammar.md`）。

---

## 4. 核心 EBNF 文法速览

```ebnf
Program        := TopLevelItem* EOF
TopLevelItem   := ImportDecl | LinkDecl | ErrorAttrDecl
                | ExternFnDecl | ExportFnDecl | FnDecl
                | StructDecl | EnumDecl | ClassDecl | InterfaceDecl
                | GlobalVarDecl

ErrorAttrDecl  := "@" "error" "(" STRING "," STRING ")" ";"
ExternFnDecl   := "@" "extern" "(" STRING ")" ("link" STRING)? "fn" IDENT
                  "(" ParamList? ")" ("=>" Type)? ";"
ExportFnDecl   := "@" "export" "(" STRING ")" "pub" FnDecl
FnDecl         := Vis? "fn" IDENT TypeParams? "(" ParamList? ")"
                  ("=>" Type (Block | "=>" Expr ";") | Block | "=>" Expr ";")
Param          := "..."? "this"? Type IDENT ("=" Expr)?
StructDecl     := ("@" "repr" "(" "C" ")")? Vis? "struct" IDENT TypeParams? "{" FieldDecl* "}"
EnumDecl       := Vis? "enum" IDENT TypeParams? "{" (EnumVariant ",")* EnumVariant? "}"
ClassDecl      := Vis? "class" IDENT TypeParams? (":" Type ("," Type)*)? "{" ClassMember* "}"
InterfaceDecl  := Vis? "interface" IDENT (":" Type ("," Type)*)? "{" InterfaceMethod* "}"

Type           := "int" | "u8" | "float" | "bool" | "str" | "void" | "any"
                | IDENT ("<" TypeList ">")? | "*" Type | "[" "]" Type
                | "fn"? "(" TypeList? ")" "=>" Type
                | "Fn" "(" TypeList? ")" "=>" Type
                | "(" Type "," Type ("," Type)* ")"

LetStmtNoSemi  := "val" "(" IDENT ("," IDENT)+ ")" "=" Expr
                | "val" Type IDENT "=" Expr
                | "val" IDENT "=" Expr
                | Type IDENT "=" Expr
Arg            := (IDENT ":")? Expr
Pattern        := "_" | Type IDENT | IDENT ("(" IDENT ")")? | Literal
```

### `=>` 符号 5 种用途
1. 函数返回类型：`fn add(int a, int b) => int { ... }`
2. 单表达式函数体：`fn double(int x) => int => x * 2;`
3. 函数 / 闭包类型：`fn(int) => int`、`Fn(int) => int`
4. Lambda 表达式：`(int x) => int => x * k`
5. `match` 分支：`Some(v) => v,`

---

## 5. CLI 命令与退出码全表

### `zynxc`
```text
zynxc lex   <file.zx>
zynxc parse <file.zx>
zynxc build [--std-dir <dir>] [--target windows-x64|linux-x64|macos-arm64]
            [-g|--debug] [--timings] [--profile <trace>] [--strict] [--unchecked] [--no-dep-lock]
            [--emit=obj|--lib=static|--lib=dynamic|--lib=zp]
            [--emit-header <path.h>] [-L <dir>] [-l <lib>] <file.zx|file.zm> [-o <out>]
zynxc run   [--std-dir <dir>] [--target <host-only>] [--no-dep-lock]  # 传入非本机目标会报错并以退出码 2 退出；当前不转发程序参数
# 附注：`--skip-stage0-hash`、`--stage0` 属于自举脚本 scripts/bootstrap_selfhosted.* 参数，非 zynxc 用户 CLI。
            [-g|--debug] [--timings] [-L <dir>] [-l <lib>] <file.zx|file.zm>
zynxc --help | --version
```

- 源码参数必须带 `.zx` 或 `.zm` 后缀。
- `zynxc run` 仅运行本机目标，不支持 `--strict` / `--unchecked`，也不转发用户 `argv`。
- 退出码：`0` 成功 / `1` 诊断错误 / `2` 用法或目标错误 / `3` 读写失败 / `101` 运行时安全陷阱。

### 配套工具（含编译器共 7 个）

- `zxtest --zynxc <bin> --std-dir <dir> --root <dir> [--fixed-point]`
```text
zxfmt <file|dir>... | zxfmt --write [-r|--recursive] <file|dir>... | zxfmt --check [-r|--recursive] <file|dir>... | zxfmt --verify <file|dir>...
zxdoc <file|dir> -o <out_dir> [--format md|txt|html] [--all]
zxdoc <file|dir> --symbol <name> [--format txt|md|html]
zxdoc --check <file|dir> | --deny-missing <file|dir> | --check-markers <file|dir>
zxdb  inspect <bin> | symbols <bin> | addr2line <bin> <hex> | run <bin> [--break <sym>] | dap
zxprof chrome <trace> | flamegraph <trace> | summary <trace>
# zxpkg 默认不随安装包分发（无官方包服务器），源码树可自举构建使用：
zxpkg init <name> [--dir <dir>]
zxpkg build [--dir <dir>] [--zynxc <bin>] [--std-dir <dir>]
zxpkg pack <entry.zx> -o <out.zp> [--zynxc <bin>] [--std-dir <dir>] [--lock <file>]
zxpkg lock [--dir <dir>] [--lock <file>]
zxpkg verify [--dir <dir>] [--lock <file>]
```
---

## `v0.6` 预览补充：上下文语法与新 CLI 选项 { #v06-preview-cli }

- **上下文语法（保留关键字总数仍为 43）**：`where T: Bound`（泛型约束）、`async fn` 与后缀 `.await`（无栈状态机协程）。
- **新增 CLI 选项**：
  - `-O0` / `-O1` / `-O2`（`-O`）/ `-O3`：四级优化管线（默认 `-O0`；`-g` 强制 `-O0`）。
  - `--zir`：启用 opt-in `ZIR` 标量 SSA 优化与 LSRA 发射（支持 x86-64 与 ARM64，覆盖 `i64`/`bool`/`f64`/`void`；不支持的函数自动回退直降路径）。
  - `--emit=zir`：输出优化与 LSRA 后的 `ZIR` 文本表示。
  - `--allow("copy")` 对应属性写法 `@allow("copy")`。
