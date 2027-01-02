# Error Codes (`E0001`–`E0416`) & 38-Module Stdlib Matrix (Zynx `v0.7.2`)

Reference for the 3-tier diagnostic model (with source snippets, `note:`, default `help:`, and `zynxc explain <code>`), warnings `W0108`/`W0201`–`W0204`, error codes `E0001`–`E0416`, and the **38 external `.zx` stdlib modules (13,827 lines; 49 files including `std.zm` and category `mod.zm` manifests)**. For APIs or diagnostics moved/removed since `v0.5.0`, see [Migrating from `v0.5.0` to `v0.6.0`](v05-to-v06-migration.md).

## 1. 3-Tier Diagnostic Architecture

Diagnostics emit deterministic, uncolored `error[CODE]: message` / `warning[CODE]: message` lines (with optional `--> rel-path:line:col`) and never leak absolute build-machine paths.

| Prefix | Base | Scope | Default CLI Exit | `v0.7.2` Status |
| --- | --- | --- | --- | --- |
| `E0xxx` | Decimal | `zynxc` compiler diagnostics (lex/parse/module/sema/native & WASM backends) | `1` (`2` for CLI/target) | **Shipped** (`E0001`–`E0416`) |
| `E1xxx` | Decimal | Environment & system diagnostics (missing `std/`, `std_hash`, I/O, OOM) | `3` for I/O, else `1` | Planned (existing `E0xxx` stay put) |
| `EUxxx` | Hex (`EU` + 3 uppercase hex digits) | User-defined diagnostics (`0x000`–`0xFFF`, e.g. `EU0A3`) | `1` compile-time; `panicCode` at runtime | **Shipped** (`@error("EUXXX", "msg");`, `std/sys/os::panicCode`) |
| `W0xxx` | Decimal | `zynxc` compiler warnings | Does not change exit (`0`) | **Shipped** (`W0108`, `W0201`–`W0204`) |
| `W1xxx` | Decimal | Environment & system warnings | Does not change exit (`0`) | Planned |
| `WUxxx` | Hex (`WU` + 3 uppercase hex digits) | User-defined warnings (`WU000`–`WUFFF`) | Does not change exit (`0`) | Planned |

> Runtime safety traps (slice/string bounds, div/mod-by-zero, `INT_MIN / -1`, `!!` unwrap failure) print `panic: <reason> at <rel-file>:<line>` to stderr and exit **`101`**. Library `std/sys/os::panic` and `panicCode` exit **`1`**. Neither unwinds the stack or runs `defer`/`~Class()`.

## 2. Warnings (`W0108`, `W0201`–`W0204`)

| Code | Meaning | Recommended Fix |
| --- | --- | --- |
| `W0108` | Deprecated flat `std/<name>` import path in user code (`std/` internals are exempt) | Switch to the categorized path (e.g. `std/io/console`, `std/core/mem`) |
| `W0201` | `printf` mixes `{name}` and `{}` without `%` format specifiers | Use `{name}` consistently |
| `W0203` | Unannotated local top-level declaration shadows a directly imported name | Add `@bind("local")` or qualify with `alias::name` |
| `W0204` | Postfix `!!` used under `--strict` without `@allow("unwrap")` | Handle `Option`/`Result` explicitly or add `@allow("unwrap")` |

> Escaping-`this` closure capture is now hard error **`E0254`**; copying or capturing a type with `~Class()` is now hard error **`E0248`**. Run `zynxc explain <code>` for cause and fix examples; pass `--diag=short` for single-line output.

## 3. Complete Error Code Table (`E0001`–`E0416`)

### 3.1 Lexer Errors (`lib/zynx_syntax/lexer.zx`)

| Code | Meaning |
| --- | --- |
| `E0001` | Unexpected or illegal character |
| `E0002` | Unterminated block comment `/* ...` or unterminated `@asm` block |
| `E0003` | Unterminated char/string literal, unterminated escape, or raw newline in string |
| `E0004` | Invalid escape (incl. `\xNN`), empty char `''`, multi-byte `'ab'`, or non-ASCII char literal |
| `E0005` | Invalid or overflowing 64-bit decimal/hex/binary/octal integer literal (e.g., bare `9223372036854775808`) |

### 3.2 Parser, Module & Package Errors (`parser.zx` / `module.zx` / `native/zp.zx`)

| Code | Meaning |
| --- | --- |
| `E0100` | Expected token, malformed attribute (incl. invalid `@error`/`@allow`), or bad declaration syntax |
| `E0101` | Expected identifier |
| `E0102` | Expected type (or missing `=>` after single parenthesized type) |
| `E0103` | Expected expression |
| `E0104` | Expected `match` pattern |
| `E0105` | Unexpected EOF in block / struct / enum / class / interface / `match` |
| `E0106` | Invalid function or lambda body (expected `{` or `=>`) |
| `E0107` | Module/manifest error: missing or cyclic `import`, duplicate/invalid alias (incl. `as std`), missing `std/`, `.zm` syntax or unknown directive |
| `E0108` | `.zp` package error: bad magic, truncated archive, unsupported ABI version, or `ZXA1` validation failure |

### 3.3 Semantic Errors (`sema.zx` / `async_lower.zx`)

| Code | Meaning |
| --- | --- |
| `E0200` | Undeclared variable/function/type; `printf` without importing `std/io/console`; directory prefix `std::X` |
| `E0201` | Duplicate top-level declaration, label, or local variable |
| `E0202` | Type mismatch, out-of-range literal, invalid `printf` format string, non-slice/str `for-range`, etc. |
| `E0203` | `null`, `[]`, or uncontextualized `try { ... }` missing an explicit type context |
| `E0204` | Assignment or `++`/`--` on immutable `val` |
| `E0205` | `++`/`--` requires mutable lvalue; `this` used outside a class method |
| `E0206` | Invalid call, argument count mismatch, missing `printf` arg, or ambiguous unqualified cross-module call |
| `E0207` | Unknown struct/class field, `str`/slice property, or invalid member access |
| `E0208` | Non-indexable type or invalid subscript |
| `E0210` | Invalid struct literal (unknown/missing/duplicate field, or generic struct missing type args) |
| `E0211` | Invalid enum construction (unknown enum/variant or payload arity mismatch) |
| `E0212` | Invalid type position, wrong generic arg count / non-generic / recursion limit, empty struct/enum, value recursion cycle, inheritance cycle |
| `E0213` | Non-exhaustive `match`, pattern/scrutinee mismatch, or typed pattern on non-`any` |
| `E0214` | `break`/`continue` outside loop, undeclared `goto` label, or jumping into nested scope |
| `E0215` | Multi-assign requires matching tuple |
| `E0216` | Unsupported `@extern` ABI, or generic/variadic `@extern` function |
| `E0217` | Capturing closure cannot decay to bare `fn(...) => R`, or invalid outer variable capture |
| `E0218` | Invalid `defer` position (`if`/`while`/`match`) or non-call; `goto` crossing `defer` registration |
| `E0220` | Missing `fn main` or invalid `main` signature |
| `E0222` | Recursive call to a function whose return type is still being inferred |
| `E0225` | `@export("c")` function is generic, variadic, or uses non-FFI-safe parameter/return types |
| `E0230` | Object slicing: assigning derived class value to base class value |
| `E0231` | Generic method cannot be `virtual` or `override` |
| `E0232` | Access to invisible `private` or `protected` member |
| `E0233` | `override` on non-virtual method or signature mismatch |
| `E0234` | Class fails to implement required `interface` method |
| `E0240` | `try` used outside a function returning `Result<_, E>` (and outside any `try { ... }` block) |
| `E0241` | `try` operand is not `Result<T, E>` |
| `E0242` | `try` error type does not match enclosing function or `try` block error type |
| `E0243` | Implicit variable declaration rejected under `--strict` (with edit-distance ≤ 2 suggestion) |
| `E0244` | Conservative `may-be-freed` detected double `delete` on a local class pointer |
| `E0245` | Conservative `may-be-freed` detected use after `delete` |
| `E0246` | Call or `main` unavailable because `@dep` is missing or `zynx.lock` hash check failed |
| `E0247` | `@bind("pkg")` package has no matching overload (never falls back to local or other imports) |
| **`E0248`** | **Copying or capturing a type with `~Class()` destructor without `@allow("copy")`** |
| **`E0249`** | **Generic `where` bound violation, unknown type parameter, or unknown bound name** |
| **`E0250`** | **Invalid `async`/`await` usage (`async fn main`, generic `async fn`, binding/returning void async call, untyped local, non-direct `.await`, `defer` in conditional/loop, etc.)** |
| **`E0251`** | **Invalid `@asm` architecture (must be `"x64"`, `"arm64"`, `"x86"`, or `"arm"`) or cross-arch compile (no silent skipping)** |
| **`E0252`** | **Use after move (move-only local reused after move or `dropInPlace`, or outer variable moved inside a loop)** |
| **`E0253`** | **Returning address of a local stack variable or value parameter (incl. fields/indices, branch tails, 1-hop aliases, and `async fn`)** |
| **`E0254`** | **Escaping closure captures raw `this` (promoted from warning `W0202`)** |

### 3.4 Native Backend, WASM, 32-Bit & Inline Asm Errors (`compiler_zx/native/*` / `zir.zx`)

| Code | Meaning |
| --- | --- |
| `E0400` | Invalid input object file (ELF64 / COFF / Mach-O ARM64) |
| `E0401` | Unsupported native primitive, external symbol, or unresolved symbol on the target backend |
| `E0402` | Internal native backend invariant (unbound label, ARM64 branch out of range) or `ZIR` verifier failure |
| `E0410` | Duplicate strong symbol in linker |
| **`E0411`** | **Inline assembler validator error (unknown mnemonic/directive, invalid register/addressing/operands/imm range, duplicate/undefined local label, backend arch mismatch)** |
| **`E0412`** | **Unsupported construct or flag on target (e.g. `goto`, `--zir`, `-g`, `--emit=obj`, `--lib=static|dynamic` on WASM)** |
| **`E0413`** | **`@extern("wasm")` or `@export("wasm")` signature uses a type that cannot map to a WASM value type** |
| **`E0414`** | **Duplicate WASM import/export name or empty import module name** |
| **`E0415`** | **Invalid WASM memory setting (stack exceeds initial memory or total exceeds 4 GiB)** |
| **`E0416`** | **Object or static data exceeds 32-bit target address limit (4 GiB)** |

> Unassigned gaps (`E0209`, `E0219`, `E0221`, `E0223`–`E0224`, `E0226`–`E0229`, `E0235`–`E0239`, `E03xx`, `E0403`–`E0409`) are reserved.

## 4. External Stdlib 38-Module Matrix (13,827 `.zx` Lines / 49 Files with `.zm`)

As of `v0.7.0`, `std/` is organized into 10 category directories (`core`, `collections`, `text`, `io`, `sys`, `net`, `sync`, `time`, `math`, `diag`) totaling **38 `.zx` files / 13,827 physical lines** (**49 files** including `std.zm` and category `mod.zm` manifests). Notable additions include `collections/sort`, `sys/sys`, `sys/wasm_rt`, IPv4/IPv6/CIDR/MAC in `net/net` (expanded in `v0.7.1` with option and `tcpConnectAddr` helpers), `time/tzdata`, `text/regex`, `text/charset`, `text/i18n`, and overflow-safe helpers in `math/math` (`checkedAdd`/`Sub`/`Mul`/`Div`/`Rem`/`Neg`/`Abs`, `divCeil`/`divFloor`). The table below retains the core tutorial module summary (run `zxdoc` on `std/` for the full API reference):

| # | Module | Lines | Key Types & Functions | Notes / Platform Boundaries |
| ---: | --- | ---: | --- | --- |
| 1 | `std/core/arena` | 204 | `Arena` (`allocBytes`/`registerDrop`/`reset`/`bytesUsed`), `arenaAlloc<T>`, `arenaAllocZeroed<T>` | Chunked bump allocator; LIFO drop callbacks on `reset()`/`~Arena()` |
| 2 | `std/core/mem` | 263 | `alloc`/`realloc_bytes`/`copy_bytes`/`free`/`str_from_parts`/`str_free`, `allocArray<T>`/`allocZeroed<T>`/`reallocArray<T>`/`allocBytesAligned` | Overflow/OOM returns `null`; `reallocArray` preserves original ptr on failure |
| 3 | `std/core/option` | 46 | `Option<T>`, `isSome`/`isNone`/`unwrapOr` | Monomorphized generic option |
| 4 | `std/core/rc` | 383 | `Rc<T>`/`Weak<T>`/`Arc<T>`/`ArcWeak<T>`, `rcNewBox<T>`/`arcNewBox<T>`, `tryGet` | Drops via `dropInPlace<T>` at count 0; no cycle collector |
| 5 | `std/core/result` | 47 | `Result<T, E>`, `IoError`, `fs_read_file`/`fs_write_file` | Integrates with `try` for LIFO cleanup |
| 6 | `std/core/scope` | 19 | `let(value, transform)`, `also(value, action)`, `run(block)` | `let` is not a reserved keyword |
| 7 | `std/collections/collections` | 506 | `Deque<T>`, `RingBuf<T>`, `BitSet`, `HashMap<K, V>` | Generic RAII containers calling `dropInPlace<T>` |
| 8 | `std/collections/sort` | 574 | Zero-destructor generic sorting helpers | Added in `v0.7.0`; WASM compatible |
| 9 | `std/collections/vec` | 95 | `Vec<T>` (`push`/`pop`/`get`/`set`/`len`/`clear`/`asSlice`) | Drops elements via `dropInPlace<T>` |
| 10 | `std/text/charset` | 483 | Charset detection & transcoding (UTF-8 / ASCII / common encodings) | Added in `v0.7.0` |
| 11 | `std/text/charset_tables` | 226 | Charset mapping lookup tables | Internal companion to `std/text/charset` |
| 12 | `std/text/i18n` | 445 | BCP 47 tags & plural rules (`pluralCategory`) | Added in `v0.7.0`; `INT_MIN` magnitude fixed |
| 13 | `std/text/i18n_data` | 98 | Localization & plural rule data tables | Internal companion to `std/text/i18n` |
| 14 | `std/text/json` | 259 | `JsonBuf`, `json_find_raw`, `json_get_str`, `json_get_int` | **Frozen**; `json_get_int` negative boundary fixed |
| 15 | `std/text/regex` | 938 | Linear-time Thompson NFA regex matcher | Added in `v0.7.0`, immune to catastrophic backtracking |
| 16 | `std/text/string` | 731 | String split/search/replace/parse + RAII `String`/`StringBuilder` | Distinguish borrowed slices from heap-owned strings |
| 17 | `std/io/console` | 578 | `print`/`println`/`eprint`/`eprintln`, `read_line*`/`input`, `printf` | Unified `{name}`/`{}`/`%spec` |
| 18 | `std/io/dir` | 258 | Directory walk/create/remove, `getcwd`/`chdir` | No symlink following; free `DirEntries` |
| 19 | `std/io/fs` | 33 | `read_file`/`try_read_file`, `write_file`/`append_file`, `file_exists`/`file_size` | UTF-8 paths; prefer `try_read_file` |
| 20 | `std/io/io` | 53 | Re-exports `console`/`fs` + `readTextInto`/`writeText`/`appendText` | Returns `Result<int, IoError>` |
| 21 | `std/io/path` | 61 | `path_is_abs`/`path_basename`/`path_dirname`/`path_ext`/`path_join` | `path_join` returns heap-owned `str` |
| 22 | `std/sys/ffi` | 225 | `dl_*`, `openLibResult`/`loadSymResult`, `ffi_call_abi`/`ffi_call_abi_f64` | Unavailable on static Linux ELF and WASM |
| 23 | `std/sys/os` | 101 | `OS_*`/`ARCH_*`, `os_id`/`arch_id`, `arg_*`/`env_*`, `run_cmd`/`panic`/`panicCode` | `OS_WASM=4`, `OS_WASI=5`, `ARCH_WASM32=5` |
| 24 | `std/sys/process` | 83 | `run_capture*`/`run_cmd_capture_raw`, RAII `ProcessOutput`/`runProcessInto` | Native OS targets only |
| 25 | `std/sys/sys` | 840 | Cross-platform system info & 32/64-bit OS structs (`SYSTEM_INFO`/`Elf32_auxv_t`) | Added in `v0.7.0` |
| 26 | `std/sys/wasm_rt` | 45 | WASM host adapter (auto-loaded on WASM targets) | Added in `v0.7.0` |
| 27 | `std/net/net` | 2,381 | Raw `TcpListener`/`TcpStream`/`UdpSocket`, IPv4/IPv6/CIDR/MAC, `PollFd`, `L2Socket` | Lowest-level primitives (no hidden buffering/helpers); use `zx-net` for apps |
| 28 | `std/sync/async` | 365 | `Poll<T>`, `Waker`, `YieldOnce`, `Reactor`, `Channel<T>`, `Executor` | Backs `async fn`/`.await` |
| 29 | `std/sync/poll` | 529 | RAII `Poller`, `PollEvent` (Linux `epoll` / Win `IOCP` / macOS `kqueue`) | Native OS targets only |
| 30 | `std/sync/sync` | 155 | `sleep_ms`, `AtomicInt`, `Mutex`, RAII `Lock`, `WaitGroup` | Native atomics & spin-wait primitives |
| 31 | `std/sync/thread` | 19 | `Thread`, `spawn_thread`, `join_thread` | Native OS threads (Linux x86 uses `clone`/`futex`) |
| 32 | `std/time/time` | 1,189 | `monotonicNs`/`wallClock*`, `Duration`/`DateTime`/`TimeZone`/RFC3339/ISO | TZif & time zones added in `v0.7.0` |
| 33 | `std/time/tzdata` | 238 | TZif timezone parser helper | Added in `v0.7.0` |
| 34 | `std/math/entropy` | 292 | OS hardware entropy & `zeroSensitiveRaw` | `BCryptGenRandom` / `getrandom` / `arc4random_buf` |
| 35 | `std/math/math` | 809 | FDLIBM scalar/transcendental + **`INT_MIN`/`INT_MAX`/`checked*`/`divCeil`/`divFloor`** | Overflow-safe helpers added in `v0.7.0` |
| 36 | `std/math/rand` | 492 | `SplitMix64`, `Rng` (`Xoshiro256**`), `shuffle*`/`choose`/`deviceRandom*` | `Rng` is **NOT** cryptographic |
| 37 | `std/diag/dbg` | 112 | `dbg_validate_range`/`dbg_read_checked`/`dbg_write_checked`/`dbg_launch_child` | Isolated primitives for `zxdb` |
| 38 | `std/diag/prof` | 96 | `prof_reset`/`prof_begin`/`prof_end`/`prof_flush` | Emits `ZPROF1` trace for `zxprof` |

> Total: `std/**/*.zx` = **38 modules / 13,827 lines** (**49 files** including `std.zm` and 10 category `mod.zm` manifests).

## 5. `std/` Raw-`null` Return Audit Table (Non-Breaking Policy)

Low-level raw-pointer primitives preserve their signatures for compiler bootstrap stability and C ABI compatibility; prefer the safe wrappers in new code:

| Module | Interface | Disposition | Rationale / Safe Alternative |
| --- | --- | --- | --- |
| `std/sys/ffi` | `dl_open`, `dl_sym`, `openLib`, `loadSym` | Kept + wrapped | Low-level dynamic loader primitives; prefer `openLibResult` / `loadSymResult` |
| `std/core/rc` | `Rc::get`, `Arc::get` | Kept + wrapped | Direct raw pointer access; prefer `Rc::tryGet` / `Arc::tryGet` (`Option<*T>`) |
| `std/core/mem` | `alloc`, `realloc_bytes`, `allocArray`, `allocZeroed`, `reallocArray`, `allocBytesAligned` | Kept + documented | Foundational allocators used by `compiler_zx/` and `std/`; `null` signals `len <= 0` or OOM |
| `std/core/arena` | `Arena::allocBytes`, `arenaAlloc`, `arenaAllocZeroed` | Kept + documented | Bump-allocator equivalents of `std/core/mem`; `null` signals `arena == null` or `len <= 0` |
