# Appendix B: Complete Error Codes and Stdlib Matrix

Quick-reference table for Zynx `v0.5.0` diagnostic codes and all 29 `.zx` `std/` modules (30 files including `std.zm`). See chapters for full signatures and examples.

---

## 1. Three-Tier Diagnostic Code Scheme

| Prefix | Radix | Scope | Default Exit Code | Status |
| --- | --- | --- | --- | --- |
| `E0XXX` | Decimal | `zynxc` compiler diagnostics | `1` (usage/target `2`) | Frozen |
| `E1XXX` | Decimal | Environment / system diagnostics | File I/O `3`, else `1` | Planned |
| `EUXXX` | Hex (`EU000`–`EUFFF`) | User `@error` and `panicCode` | Compile `1`; runtime user-defined | **Implemented** |
| `W0XXX` | Decimal | `zynxc` compiler warnings (mirrors `E0xxx` ranges, e.g. `W0201`) | `0` (non-fatal) | **Implemented** |
| `W1XXX` | Decimal | Environment / system warnings | `0` (non-fatal) | Planned |
| `WUXXX` | Hex (`WU000`–`WUFFF`) | User-defined warnings (mirrors `EUXXX`) | `0` (non-fatal) | Planned |

Format: `error[CODE]: message` / `warning[CODE]: message` (optional `--> file:line:col`). `E2XXX`–`E9XXX` and `W2XXX`–`W9XXX` reserved.

Current warning codes:
- `W0201` (mixing `{name}` and `{}` in `printf` without `%` format specifiers; prefer `{name}`).
- `W0202` (**`0.2.3+`**: escaping closure captures raw `this` pointer; calling after object destruction is UB).
- `W0203` (**`0.5.0+`**: unannotated local definition shadows a direct `import`; suppress with `@bind("local")`).
- `W0204` (**`0.5.0+`**: bare `!!` under `--strict`; exempt with function-level `@allow("unwrap")`).

---

## 2. Compiler Error Codes (`E0001`–`E0410`)

### Lexer (`E00xx`)
| Code | Meaning |
| --- | --- |
| `E0001` | Unexpected character |
| `E0002` | Unterminated block comment (nesting supported) |
| `E0003` | Unterminated string or raw newline inside string |
| `E0004` | Invalid escape sequence (including `\xNN`) |
| `E0005` | Invalid integer literal (e.g., invalid hex) |

### Parser, Modules & Packages (`E01xx`)
| Code | Meaning |
| --- | --- |
| `E0100` | Expected token or malformed declaration |
| `E0101` | Expected identifier |
| `E0102` | Expected type |
| `E0103` | Expected expression |
| `E0104` | Expected pattern |
| `E0105` | Unexpected EOF in block/struct/enum/class/interface/`match` |
| `E0106` | Invalid function or lambda body |
| `E0107` | Module/manifest error: missing or cyclic `import`, unknown `.zm` directive, missing `std/` |
| `E0108` | Corrupt/truncated `.zp` package, bad magic, or incompatible ABI version |

### Semantic Analysis (`E02xx`)
| Code | Meaning |
| --- | --- |
| `E0200` | Undeclared identifier/function/type; `printf` without `import "std/console";` |
| `E0201` | Duplicate declaration/label/local in same scope |
| `E0202` | Incompatible types, out-of-range literal, bad operator or `printf` format string |
| `E0203` | `null` or `[]` missing explicit type context |
| `E0204` | Assignment or `++`/`--` on immutable `val` |
| `E0205` | `++`/`--` needs mutable lvalue; `this` outside class |
| `E0206` | Invalid call, arity/named-arg mismatch, missing `printf` arg |
| `E0207` | Unknown field/attribute or invalid member access |
| `E0208` | Non-indexable type or invalid subscript |
| `E0210` | Invalid struct literal (missing/duplicate/unknown field) |
| `E0211` | Invalid enum constructor (unknown variant or wrong payload arity) |
| `E0212` | Invalid type position, empty struct/enum, value recursion cycle, generic class self-ref |
| `E0213` | Non-exhaustive `match` or mismatched pattern |
| `E0214` | `break`/`continue` outside loop, or invalid `goto` target |
| `E0215` | Invalid tuple destructuring |
| `E0216` | Unsupported `@extern`/`@export` ABI or signature (generics/variadics) |
| `E0217` | Closure capture failure / closure cannot convert to bare `fn` |
| `E0218` | Invalid `defer` position/expr; `goto` crossing `defer` |
| `E0220` | Missing or invalid `fn main` signature |
| `E0222` | Recursive call during return-type inference |
| `E0225` | `@export("c")` contains non-FFI-safe type, generic, or variadic |
| `E0230` | Object slicing (derived value assigned to base value) |
| `E0231` | Generic method marked `virtual`/`override` |
| `E0232` | Access to inaccessible `private`/`protected` member |
| `E0233` | Invalid `override` |
| `E0234` | Unimplemented interface method |
| `E0240` | `try` outside a function returning `Result<_, E>` |
| `E0241` | `try` operand is not `Result<T, E>` |
| `E0242` | `try` error type mismatch |
| `E0243` | Implicit declaration forbidden under `--strict` (with typo suggestions) |
| `E0244` | Double `delete` (`0.2.2` straight-line; `0.2.3+` merges `if`/`else`/`match` branches; no alias tracking) |
| `E0245` | Use/deref/field/index after `delete` (`0.2.2` straight-line; `0.2.3+` merges `if`/`else`/`match` branches; no alias tracking) |
| `E0246` | Call to unavailable `@dep` function or unavailable `main` (`0.5.0+`) |
| `E0247` | `@bind` target module has symbol name but no matching overload (no fallback, `0.5.0+`) |

### Native Backend & Linker (`E04xx`)
| Code | Meaning |
| --- | --- |
| `E0400` | Invalid input object format (ELF64 / COFF / Mach-O) |
| `E0401` | Unsupported construct, unresolved external symbol, or missing library |
| `E0402` | Internal backend invariant failure |
| `E0410` | Duplicate strong symbol (no COMDAT/weak deduplication) |

---

## 3. Standard Library Matrix (`std/`)

| Module | Core APIs | Ownership / Release | Platforms |
| --- | --- | --- | --- |
| `std/console` | `print`/`println`/`eprint`/`eprintln`/`printf`/`read_line_checked`/`input` | `read_line*` owned (`str_free`) | All 3 |
| `std/mem` | `alloc`/`realloc_bytes`/`copy_bytes`/`free`/`str_free`/`zeroBytes`/`allocArray<T>`/`allocZeroed<T>`/`reallocArray<T>`/`allocBytesAligned`/`freeAligned`/`sliceFromParts<T>` | Manual `free` (`freeAligned` for aligned); **`0.2.3+`** returns `null` on all 3 targets (`0.2.2` Linux `mmap` failure could return invalid addr) | All 3 |
| `std/arena` | `Arena(blockSize)`/`allocBytes`/`reset`/`bytesUsed`/`arenaAlloc<T>`/`arenaAllocZeroed<T>` | `~Arena()` bulk free | All 3 |
| `std/rc` | `RcBox<T>`/`ArcBox<T>`/`rcNewBox`/`arcNewBox`/`Rc<T>`/`Arc<T>` (`tryGet()` since `0.5.0`) | Refcount drop (no weak refs) | All 3 |
| `std/option` | `Option<T>`/`isSome`/`isNone`/`unwrapOr` (compat `option_*`) | Value | All 3 |
| `std/result` | `Result<T, E>`/`IoError`/`fs_read_file`/`fs_write_file` (compat `OptionInt`/`ResultInt`/`ResultStr`) | Value | All 3 |
| `std/scope` | `let`/`also`/`run` | Forwarding | All 3 |
| `std/string` | `String`/`StringBuilder`/`str_starts_with`/`str_ends_with`/`str_contains`/`str_trim` | RAII | All 3 |
| `std/vec` | `Vec<T>` (`push`/`pop`/`get`/`set`/`len`/`is_empty`/`clear`) | RAII | All 3 |
| `std/collections` | `Deque<T>`/`RingBuf<T>`/`BitSet`/`HashMap<K, V>`/`hashInt`/`eqInt`/`hashStr`/`eqStr` (legacy `IntList`/`StrIntMap`) | RAII | All 3 |
| `std/json` | `JsonBuf`/`jb_*`/`json_find_raw`/`json_get_str`/`json_get_int` | `jb_free` | All 3 |
| `std/math` | `PI`/`E`/`abs*`/`min*`/`max*`/`clamp*`/`sqrtFloat`/`powInt`/`Complex`/`Matrix` | `Matrix` RAII | All 3 |
| `std/fs` | `read_file`/`write_file`/`append_file`/`file_exists`/`file_size`/`remove_file`/`rename_file`/`try_read_file`/`try_file_size` | `read_file*` owned | All 3 |
| `std/io` | Re-exports `console`+`fs`; `readTextInto`/`writeText`/`appendText` | Writes RAII `String` | All 3 |
| `std/dir` | `is_dir`/`is_file`/`is_symlink`/`mkdir`/`rmdir`/`dir_open`/`dir_next`/`read_dir`/`dir_list`/`mkdir_all`/`remove_dir_all`/`getcwd`/`chdir` | `dir_entries_free` | All 3 |
| `std/path` | `path_is_abs`/`path_basename`/`path_dirname`/`path_ext`/`path_join` | `path_join` (both non-empty) owned | All 3 |
| `std/os` | `OS_*`/`ARCH_*`/`arg_count`/`arg_get`/`env_get`/`arg_or`/`env_or`/`os_id`/`arch_id`/`run_cmd`/`exit_proc`/`panic`/`panicCode` | `arg_get`/`env_get` **borrowed** (known issue: Windows `env_get` allocates & leaks per call); `panic`/`panicCode` do **not** unwind | All 3 |
| `std/process` | `run_capture`/`run_capture_clean`/`proc_run`/`ProcessOutput`/`runProcessInto` | `ProcessOutput` RAII; `run_capture` `str_free` | All 3 |
| `std/time` | `clock_monotonic_ns()` | Value | All 3 |
| `std/sync` | `sleep_ms`/`AtomicInt`/`Mutex`/`WaitGroup`/`ORDER_*`/`atomicNew`/`Load`/`Store`/`FetchAdd`/`CompareExchange`/`Lock` | `Lock` RAII | All 3 |
| `std/thread` | `Thread`/`spawn_thread`/`join_thread` | Explicit `join_thread` | Win64 / Linux `clone(0x250F00)` / macOS `pthread` |
| `std/async` | `IntChannel`/`chan_*`/`Executor`/`exec_*` (`IntChannel` only; no generic `Channel<T>`) | `chan_free`/`exec_free` | All 3 |
| `std/ffi` | `C_INT_SIZE`/`C_SIZE_T_BYTES`/`C_CHAR_SIZE`/`dl_open`/`dl_sym`/`dl_close`/`dl_error`/`lastDlError`/`openLibResult`/`loadSymResult`/`ffi_call6`/`openLib`/`loadSym`/`closeLib`/`ffiCall0..5` | `closeLib`; `dl_error()` is a **non-thread-safe** global static slot | Win64 & macOS full; Linux static `dl_open` returns `null` with reason in `dl_error()` |
| `std/net` | `AF_INET`/`SOCK_STREAM`/`SOCK_DGRAM`/`IPPROTO_*`/`netInit`/`encodeSockAddrV4`/`TcpStream`/`TcpListener`/`tcpConnectFd`/`UdpSocket`/`HttpRequestLine`/`parseHttpRequestLine` | RAII `close()` | Win64 `ws2_32` / Linux `linux_syscall6` / macOS `libSystem` |
| `std/prof` | `prof_reset`/`prof_begin`/`prof_end`/`prof_flush` | Global buffer | All 3 |
| `std/dbg` | `DBG_MAX_MEM_IO`/`DbgRunResult`/`dbg_validate_range`/`dbg_read_checked`/`dbg_write_checked`/`dbg_launch_child`/`dbg_platform_backend_name` | `zxdb` only | All 3 |
| `std/entropy` | OS hardware entropy & memory zeroing primitives (split from `std/crypto` in `0.4.0`) | Shared by `std/rand` etc. | Win64 `bcrypt.dll` / Linux `getrandom`+`/dev/urandom` / macOS `arc4random_buf` |
| `std/crypto` | `CryptoError`, OS CSPRNG (`randomBytes`/`randomBytesOrPanic`/`randomU64`/`randomHex`/`rngBackendName`), `ctEqual`/`secureZero`, strict `hex*`/`base64*`/`base64Url*NoPad`, SHA-256/512 (one-shot + streaming RAII `Sha256`/`Sha512`), HMAC-SHA256/512, HKDF-SHA256, PBKDF2-HMAC-SHA256, ChaCha20-Poly1305 (RFC 8439 + `SealRandomNonce`) | **Deprecated (v0.6), extraction planned v0.7**; pure-Zynx Tier 1 (unaudited); `[]u8` primary (`*Hex` returns owned `str` requiring `str_free`) | All 3 |
| `std/rand` | `RandError`, `SplitMix64`, `Rng` (`Xoshiro256**`: `rngFromSeed`/`rngFromState`/`rngFromDevice`/`rngFromOs`/`nextU64`/`nextBool`/`nextFloat`/`nextFloatRange`/`nextIntBound`/`nextIntRange`/`fillBytes`/`jump`), `shuffleSlice`/`shuffleRaw`/`choose`, `deviceEntropySource`/`deviceRandomBytes`/`deviceRandomBytesOrPanic`/`deviceRandomU64`/`deviceRandomIntRange`, global `randU64`/`randBool`/`randFloat`/`randIntBound`/`randIntRange` | `Rng`/`SplitMix64` are **non-cryptographic** (never use for keys/tokens/nonces/passwords); `deviceRandom*` delegates directly to `std/crypto` OS entropy with no weak-PRNG fallback; no Gaussian helper yet | All 3 |

---

## 4. Reserved / Retired Codes & Value Semantics

- **Reserved / retired codes**: Current `zynxc` does **not** emit `E0006`, `E0007`, `E0109`, `E0300`–`E0399` (retired C99 backend), or `E0403`. Gaps (`E0209`, `E0219`, `E0221`, `E0223`–`E0229`, `E0235`–`E0239`) are reserved and never reused.
- See [Value Semantics & Move-Only Types on the home page](../index.en.md#value-semantics-move-only-types) for ownership and element-drop contracts.
---

## `v0.6` Preview Supplement: `E0248`–`E0250` & Extraction Matrix { #v06-preview-matrix }

| Code | Default | Meaning |
| --- | --- | --- |
| `E0248` | Error | Copying or capturing a `~Class()` type without `@allow("copy")` (upgraded from `W0205`) |
| `E0249` | Error | Generic argument violates a contextual `where T: Bound` constraint |
| `E0250` | Error | Unsupported `async fn` / `.await` position (`async fn main`, generic `async fn`, `.await` outside `async fn`, nested `defer`, binding/returning a `void` async call) |

### Standard Library Extraction (`std/` now: **29 `.zx` modules / 7,452 lines**)

| Former Location (`v0.5.0`) | New Location (`v0.6` preview) | Notes |
| --- | --- | --- |
| `std/crypto.zx` | [`zx-crypto`](packages/zx-crypto.md) `0.1.0` | OS CSPRNG and zeroing remain in `std/entropy` |
| `std/math.zx` (`Complex` / `Matrix`) | [`zx-matrix`](packages/zx-matrix.md) `0.2.0` | Scalars and FDLIBM transcendentals remain in `std/math` |
| `std/net.zx` (`HttpRequestLine` / `parseHttpRequestLine`) | [`zx-http`](packages/zx-http.md) `0.1.0` | TCP/UDP/L2 primitives remain in `std/net`; `std/poll` added |
