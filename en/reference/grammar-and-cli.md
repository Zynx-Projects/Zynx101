# Grammar, 43 Keywords, Precedence & CLI (Zynx `v0.7.1`)

Quick reference for Zynx `v0.7.1` lexing, reserved keywords, literals, operator precedence, core EBNF, the 5 uses of `=>`, and CLI flags/exit codes for all **7 shipped tools**.

## 1. Lexing & 43 Reserved Keywords

- **Source files**: UTF-8 (CLI strips BOM on entry files; library lexer does not); CRLF treated as newline; 4 GiB max file size (`u32` spans).
- **Comments**: `//` line comments and arbitrarily nested `/* ... */` block comments.
- **Identifiers**: ASCII `[A-Za-z_][A-Za-z0-9_]*` (Unicode identifiers are not supported).

**Core keywords (28)**:

```text
import  fn      struct  enum    match   defer   return
if      else    loop    while   for     goto    break   continue
val     true    false   null    as      sizeof
int     u8      float   bool    str     void    any
```

**OOP, linking & error-propagation keywords (15)**:

```text
class       interface   pub         private     protected
virtual     override    static      this        super
new         delete      is          link        try
```

> Total: **43 reserved keywords**. No I/O keyword (`print`/`println`) is built into the compiler.

### Non-Keyword Contextual / Builtin / Attribute Identifiers

| Identifier | Kind | Notes |
| --- | --- | --- |
| `where` | Contextual bound | Parsed as `where T: Bound` immediately after generic headers (`fn`/`struct`/`enum`/`class`); usable as a regular identifier elsewhere |
| `async` / `.await` | Contextual coroutine | `async fn` declares an async function; postfix `.await` suspends. Not reserved elsewhere |
| `i8` `i16` `i32` `i64` `u16` `u32` `u64` `f32` `f64` | Builtin fixed-width types | Resolved in sema (`i64` → `int`, `f64` → `float`) |
| `extern` `export` `repr` `error` `allow` `dep` `bind` `asm` | `@` attribute names | Composed from `@` + identifier + parens (e.g., `@asm("x64") { ... }`, `@allow("copy")`) |
| `Fn` | Closure type token | Lexed as `TK_IDENT`; parsed in type position as 16B capturing closure `Fn(...) => R` |
| `let` | Normal identifier | **Not** a keyword; `std/core/scope` exports `let(value, transform)` |

## 2. Literals

| Category | Syntax & Rules |
| --- | --- |
| **Integer** | Decimal, `0b`/`0B` binary, `0o`/`0O` octal, `0x`/`0X` hex; `_` separators allowed; non-decimal bases allow full 64-bit bit patterns |
| **`INT_MIN`** | `-9223372036854775808` is accepted directly (including `match` patterns) via parser folding; bare positive `9223372036854775808` emits `E0005` unless typed as `u64` |
| **Char** | Single-quoted single-byte ASCII `'a'`, `'\n'`, `'\x41'`; defaults to `u8` (infers integer context; `i8` checks `<= 127`). Empty `''`, multi-byte `'ab'`, and non-ASCII emit `E0004` |
| **Float** | Decimal `1.5` or exponent `1e9`, `1.5e-3`; digits required after `.`; must be finite |
| **String** | Double-quoted UTF-8 supporting `\\`, `\"`, `\'`, `\n`, `\r`, `\t`, `\0`, `\xNN`, `\uXXXX`, `\u{H...}` (no raw newlines), plus raw strings `r"..."` / `r#"..."#` |
| **Bool / Null** | `true`, `false`, `null` (reserved keywords) |

> Raw strings (`r"..."`, `r#"..."#`) and Unicode escapes (`\uXXXX`, `\u{H...}`, no surrogates) are supported.

## 3. 13-Level Operator Precedence (Highest → Lowest)

| Level | Category | Operators / Forms | Associativity |
| ---: | --- | --- | --- |
| 13 | Postfix | `expr(...)` `expr[i]` `expr.field` `expr++` `expr--` `expr!!` `T::member` | Left |
| 12 | Prefix / Construct / Propagate | `-x` `!x` `~x` `*x` `&x` `++x` `--x` `try expr` `sizeof(Type)` `new T(...)` | Right |
| 11 | Cast / Type test | `expr as Type` `expr is Type` | Left |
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

Assignments (`=`, `+=`, `-=`, `*=`, `/=`, `%=`, `&=`, `|=`, `^=`, `<<=`, `>>=`) and `delete expr;` are statement-level and yield no value (chaining `a = b = c;` is invalid). Nested generic closing `>>` (e.g., `Option<Option<int>>`) splits automatically in type/type-arg context.

## 4. Core EBNF (Including `v0.7.x` Additions)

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

> Notes: `alias::Type` / `alias::Type<T...>` qualifies types across modules (`std::Type` emits `E0200`); `where` supports `Eq`, `Ord`, `Copy`, and user `interface` bounds (`E0249` on failure); `@asm` preserves `AsmRawBody` as raw `TK_ASM_BODY` text with zero rewriting or optimization.

## 5. Five Uses of `=>`

| Context | Example | Meaning |
| --- | --- | --- |
| Function return type | `fn add(int a, int b) => int { ... }` | Separates parameter list from return type |
| Expression-body function | `fn double(int x) => int => x * 2;` | Implicit return (or omit type: `fn double(int x) => x * 2;`) |
| Function / closure type | `fn(int) => int` / `Fn(int) => int` | Separates type params from return type |
| Lambda expression | `(int x) => int => x * k` | Separates lambda signature from body |
| `match` arm | `Some(v) => v,` | Separates pattern from arm result |

## 6. CLI Reference for All 7 Shipped Tools

`v0.7.1` ships all **7 pure-Zynx tools** by default (all print `0.7.1` on `--version`).

### 6.1 `zynxc` (Native & WASM Compiler / Runner)

```text
zynxc lex     <file.zx>
zynxc parse   <file.zx>
zynxc explain <code>
zynxc build   <file.zx|file.zm> [options] [-o <out>]
zynxc run     <file.zx|file.zm> [options]
zynxc --help | -h | --version | -V
```

| Flag | `build` | `run` | Description |
| --- | :---: | :---: | --- |
| `--std-dir <dir>` | Yes | Yes | Level-1 `std/` directory override |
| `--target <triple>` | Yes | Host only | 10 targets: `windows-x64`, `linux-x64`, `linux-arm64`, `macos-arm64`, `linux-x86`, `windows-x86`, `linux-arm`, `windows-arm`, `wasm32-browser` (`wasm32`/`wasm`), `wasm32-wasi` (`wasi`) |
| `-O0` / `-O1` / `-O` (`-O2`) / `-O3` | Yes | Yes | Optimization level (default `-O0`; `-g` forces `-O0`) |
| `--diag=short` | Yes | Yes | Single-line compact diagnostic format (default includes source snippet, `note:`, and `help:`) |
| `--no-prelude` | Yes | Yes | Disable auto-imported `std/core/{mem,option,result}` prelude |
| `--no-import-opt` | Yes | Yes | Disable conservative `std/*/mod.zm` umbrella pruning for executables |
| `--import-plan` | Yes | Yes | Print 3-stage import plan, pruned nodes, and cache stats |
| `--no-system-pkgs` | Yes | Yes | Disable User/Global system `.zp` lookup (same as `ZYNX_NO_SYSTEM_PKGS=1`) |
| `--reproducible` | Yes | No | Zero PE32+/COFF timestamps for byte-identical builds |
| `--fp-contract=off\|fast` | Yes | Yes | Control ARM64 NEON fused multiply-add (default `off` strict IEEE-754; `fast` permits `fmadd`/`fmla.2d`) |
| `--page-size 4096\|16384\|65536` | Yes | Yes | Configure `linux-arm64` ELF64 page alignment (default `65536`) |
| `--target-cpu <name>` / `--target-feature <list>` | Yes | Yes | Select target CPU and optional instruction features |
| `--wasm-stack-size <bytes>` | Yes | Yes | Configure WASM shadow stack size |
| `--wasm-initial-memory <pages>` | Yes | Yes | Initial WASM linear memory in 64 KiB pages |
| `--wasm-max-memory <pages>` | Yes | Yes | Max WASM linear memory in 64 KiB pages (up to 65536) |
| `--wasm-reactor` | Yes | No | Emit a WASM reactor module (init only, no `exit`) |
| `--zir` | Yes | Yes | Enable opt-in ZIR scalar SSA backend |
| `--emit=zir` | Yes | No | Emit textual ZIR dump (default suffix `.zir`) |
| `-g` / `--debug` | Yes | Yes | Emit DWARF v4 debug info (forces `-O0`) |
| `--strict` | Yes | No | Disallow implicit variable declarations (`E0243`); warn `W0204` on unannotated `!!` |
| `--unchecked` | Yes | No | Disable bounds, div/mod-by-zero, `INT_MIN / -1`, and `!!` runtime checks |
| `--no-dep-lock` | Yes | Yes | Disable `@dep` `zynx.lock` hash check (warns every build; never use in CI/release) |
| `--timings` | Yes | Yes | Print `load+parse`/`sema`/`opt`/`codegen`/`emit`/`total` to stderr |
| `--profile <trace.zprof>` | Yes | No | Write `ZPROF1` compile trace for `zxprof` |
| `--emit=obj` | Yes | No | Emit object file (`.obj` / `.o`); `main` optional |
| `--lib=static` (alias `--lib`) | Yes | No | Emit static archive (`.lib` / `.a`); `main` optional |
| `--lib=dynamic` (alias `--lib=shared`) | Yes | No | Emit shared library (`.dll` / `.so` / `.dylib`); `main` optional |
| `--lib=zp` (alias `--emit=zp`) | Yes | No | Emit 8-section `ZPX1` `.zp` package (`std/*` treated as implicit toolchain deps) |
| `--emit-header <path.h>` | Yes | No | Emit matching C header file |
| `-L <dir>` / `-L<dir>` | Yes | Yes | Add library and `.zp` search directory |
| `-l <lib>` / `-l<lib>` | Yes | Yes | Link external library name |

> **Exit codes**: `0` success · `1` lex/parse/module/sema/codegen error · `2` CLI usage or unsupported host/target · `3` file read/write failure (runtime safety traps exit **`101`**). `run` executes a temp binary, deletes it afterward, and forwards program arguments via `zynxc run app.zx -- <args...>`.

### 6.2 `zxtest` (Native Test Runner)

```text
zxtest [--root <dir>] [--std-dir <dir>] [--zynxc <path>] [--opt] [--binfmt-verify] [--fixed-point]
zxtest --verify-binfmt [-q] [--allow-no-gnu-stack] [--allow-no-aslr] <file>...
zxtest doc | --docs-only
```

- `--opt`: include optimizer test passes.
- `--binfmt-verify`: run pure-Zynx `lib/zynx_binfmt/verify.zx` (zero Python) on generated artifacts (ELF64, PE32+ ASLR/`.reloc`, COFF64, Mach-O SHA-256 signature, static archives, `ZPX1`/`ZXA1` `.zp`).
- `--verify-binfmt <file>...`: standalone verification of any binary or `.zp` (`-q`/`--quiet`; `--allow-no-gnu-stack` / `--allow-no-aslr` relax those hardening checks).
- `--fixed-point`: run 3-stage self-hosting fixed-point verification.

### 6.3 `zxfmt` (Lossless CST Formatter)

```text
zxfmt <path...>                     # Format and print to stdout
zxfmt --write (-w) <path...>        # Format in-place
zxfmt --check (-c) <path...>        # Check formatting (0=clean, 1=diff)
zxfmt --verify <path...>            # Verify lossless CST, idempotence, and comments
zxfmt --recursive (-r) <dir...>     # Recursively process .zx files (skips symlinks)
```

> `@asm` blocks (`TK_ASM_BODY` and enclosing braces) pass through byte-for-byte verbatim.

### 6.4 `zxdoc` (Doc Extractor & Marker Checker)

```text
zxdoc <file|dir> -o <out_dir> [--format md|txt|html] [--all]
zxdoc <file|dir> --symbol <name> [--format txt|md|html]    # alias --fn
zxdoc --check <file|dir>
zxdoc --deny-missing <file|dir>
zxdoc --check-markers <file|dir>
```

> Recursive directory walks skip `.git`, `target`, `tests/invalid`, and `differential/invalid` so negative lex fixtures do not trigger false failures.

### 6.5 `zxdb` (DWARF v4 Debugger & DAP)

```text
zxdb inspect <binary>               # Inspect headers, DWARF types, functions, frames & lines
zxdb symbols <binary>               # List function symbols and address ranges
zxdb addr2line <binary> <hex_addr>  # Resolve address to function and file:line:col
zxdb run <binary> [--break <sym>]   # Launch binary with DWARF breakpoint resolution
zxdb dap                            # Start Debug Adapter Protocol server over stdio
zxdb --help | --version
```

### 6.6 `zxprof` (`ZPROF1` Profiler)

```text
zxprof chrome <trace.zprof> [-o out.json] [--binary <bin>]
zxprof flamegraph <trace.zprof> [-o out.folded] [--binary <bin>]
zxprof summary <trace.zprof> [--binary <bin>]
zxprof --help | --version
```

### 6.7 `zxpkg` (Offline `.zp` Local Library Tool — No Network)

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

- `pack`: `lib`-only; emits an 8-section `ZPX1` precompiled package (`ZXB1` + `ZXI1` + `ZHF1` + `ZXC1` + `ZPE1`), defaulting to `-O2` and `--recovery 5`; `--with-source` also embeds compressed `ZXA1` source.
- `install` / `import`: verifies SHA-256 (with optional `--sha256 <hex>` / `--auto-repair`), blocks path traversal and symlinks, supports Project / User / Global scopes, and updates `zynx.zm` and TOML `zynx.lock` (`lock_version = 2`).
- `inspect` / `repair`: inspects `ZPX1` metadata and `ZXI1` public interface, or repairs damaged `.zp` archives using `RS-GF256` recovery records.
- `verify` / `list`: validate/list installed packages and lockfiles (pass `--all` to cover all three scopes).
