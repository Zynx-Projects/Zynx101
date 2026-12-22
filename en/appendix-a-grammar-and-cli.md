# Appendix A: Grammar, Keywords, Precedence and CLI Reference

[← Chapter 24](24-toolchain-style-and-docs.md) | [Home](../README.en.md) | [Appendix B →](appendix-b-errors-and-stdlib-matrix.md)

This appendix is completely self-contained, collecting Zynx `0.2.3`'s 43 keywords, lexical rules, 13-level precedence table, core EBNF grammar, and CLI tool syntax.

---

## 1. All 43 Reserved Keywords

- **Core (28)**:
  `import` `fn` `struct` `enum` `match` `defer` `return`
  `if` `else` `loop` `while` `for` `goto` `break` `continue`
  `val` `true` `false` `null` `as` `sizeof`
  `int` `u8` `float` `bool` `str` `void` `any`
- **OOP / Link / Error propagation (15)**:
  `class` `interface` `pub` `private` `protected`
  `virtual` `override` `static` `this` `super`
  `new` `delete` `is` `link` `try`

**Non-keyword** special identifiers:
- Fixed-width numeric types (resolved in `sema`): `i8` `i16` `i32` `i64` `u16` `u32` `u64` `f32` `f64`
- Attribute names (after `@`): `extern` `export` `repr` `error`
- Capturing closure type (type position only): `Fn`
- Library helpers: `let` `also` `run` (`std/scope`)

---

## 2. Lexical Rules & Symbols

| Category | Rule |
| --- | --- |
| Source | UTF-8 (CLI strips entry BOM); max 4 GiB (`u32` spans) |
| Identifiers | ASCII `[A-Za-z_][A-Za-z0-9_]*` |
| Comments | `//`, arbitrarily **nested** `/* ... */`, `///`, `//!` |
| Integers | Decimal or `0x`/`0X`, `_` allowed, `0 ..= i64::MAX` (no `0b`/`0o`) |
| Floats | Decimal (`1.5`) or exponent (`1e9`, `1.5e-3`), must be finite |
| Strings | Double-quoted UTF-8, `\\` `\"` `\'` `\n` `\r` `\t` `\0` `\xNN`, no raw newlines / `'a'` / raw strings |

```text
(  )  {  }  [  ]  ,  ;  .  ...  :  ::  =>  @
+  -  ++  --  *  /  %  ~  &  |  ^  <<  >>
=  ==  !=  <  <=  >  >=  &&  ||  !
+=  -=  *=  /=  %=  &=  |=  ^=  <<=  >>=
```

---

## 3. Full Operator Precedence Table (High → Low)

| Prec | Category | Operators / Forms | Assoc |
| ---: | --- | --- | --- |
| 13 | Postfix | `expr(...)` `expr[i]` `expr.field` `expr++` `expr--` `expr!!` `T::member` | Left |
| 12 | Prefix / ctor / `try` | `-x` `!x` `~x` `*x` `&x` `++x` `--x` `try expr` `sizeof(Type)` `new T(...)` | Right |
| 11 | Cast / type test | `expr as Type` `expr is Type` | Left |
| 10 | Multiplicative | `*` `/` `%` | Left |
| 9 | Additive | `+` `-` | Left |
| 8 | Shift | `<<` `>>` | Left |
| 7 | Relational | `<` `<=` `>` `>=` | Left |
| 6 | Equality | `==` `!=` | Left |
| 5 | Bitwise AND | `&` | Left |
| 4 | Bitwise XOR | `^` | Left |
| 3 | Bitwise OR | `\|` | Left |
| 2 | Logical AND | `&&` | Left |
| 1 | Logical OR | `\|\|` | Left |

Assignments (`=` `+=` `-=` `*=` `/=` `%=` `&=` `|=` `^=` `<<=` `>>=`) and `delete expr;` are statements, not expressions.

---

## 4. Core EBNF Summary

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

### 5 Uses of `=>`
1. Return type: `fn add(int a, int b) => int { ... }`
2. Single-expression body: `fn double(int x) => int => x * 2;`
3. Function/closure type: `fn(int) => int`, `Fn(int) => int`
4. Lambda: `(int x) => int => x * k`
5. `match` arm: `Some(v) => v,`

---

## 5. CLI Reference & Exit Codes

```text
zynxc lex   <file.zx>
zynxc parse <file.zx>
zynxc build [--std-dir <dir>] [--target windows-x64|linux-x64|macos-arm64]
            [-g|--debug] [--timings] [--profile <trace>] [--strict] [--unchecked]
            [--emit=obj|--lib=static|--lib=dynamic|--lib=zp]
            [--emit-header <path.h>] [-L <dir>] [-l <lib>] <file.zx|file.zm> [-o <out>]
zynxc run   [--std-dir <dir>] [--target <host-only>]  # rejects cross-targets with exit code 2; does not forward argv yet
# Note: `--skip-stage0-hash` / `--stage0` belong to scripts/bootstrap_selfhosted.*, not `zynxc`.
            [-g|--debug] [--timings] [-L <dir>] [-l <lib>] <file.zx|file.zm>
zynxc --help | --version
```

Exit codes: `0` success / `1` diagnostic error / `2` usage or unsupported target / `3` I/O failure / `101` runtime safety trap.

```text
zxfmt <file.zx> | zxfmt --write <file.zx> | zxfmt --check <file.zx>
zxdoc <file|dir> -o <out_dir> [--format md|txt|html] [--all]
zxdoc <file|dir> --symbol <name> [--format txt|md|html]
zxdoc --check <file|dir> | --deny-missing <file|dir> | --check-markers <file|dir>
zxdb  inspect <bin> | symbols <bin> | addr2line <bin> <hex> | run <bin> [--break <sym>] | dap
zxprof chrome <trace> | flamegraph <trace> | summary <trace>
zxpkg init <name> [--dir <dir>]
zxpkg build [--dir <dir>] [--zynxc <bin>] [--std-dir <dir>]
zxpkg pack <entry.zx> -o <out.zp> [--zynxc <bin>] [--std-dir <dir>] [--lock <file>]
zxpkg verify [--lock <file>]
```

---

[← Chapter 24](24-toolchain-style-and-docs.md) | [Home](../README.en.md) | [Appendix B: Complete Error Codes and Stdlib Matrix →](appendix-b-errors-and-stdlib-matrix.md)

## Core Grammar Summary Note & Additional Symbols

- The EBNF above is a **core grammar summary** (see the compiler repo's `docs/grammar.md` for full `Block`/`Stmt`/`Expr`/`MatchArm`/`Lambda`/`DeferStmt` rules).
- Symbols include postfix unwrap `!!` (two `!` tokens). Decimal integer literals cap at `i64::MAX` (write `INT_MIN` as `-9223372036854775807 - 1`, and high-bit `u64` via `0x...`). `\xNN` encodes Unicode scalar `U+00NN` as UTF-8 (not a raw C byte).
- Precedence traps: `1 << 2 + 1` parses as `1 << (2 + 1)`; `a as int + b` parses as `(a as int) + b`; write `(try x) as T` explicitly.
- Companion tools (7 total including `zynxc`): `zxtest`, `zxfmt`, `zxdoc`, `zxdb`, `zxprof`, `zxpkg`.
