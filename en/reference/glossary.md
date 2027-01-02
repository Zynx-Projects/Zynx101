# Glossary (Zynx `v0.7.2`)

> Plain-language definitions of core concepts used across the tutorial, compiler diagnostics, and standard library, mapped to the five-track curriculum.

## Basics & Toolchain

| Term | Meaning | Read More |
| --- | --- | --- |
| **Native Backend** | `zynxc` emits machine code and PE32+ / ELF64 / Mach-O binaries directly without invoking `cc`, `as`, `ld`, or `codesign`. | [02 Hello World](../get-started/02-hello-world.md) |
| **Bootstrap** | `zynxc` compiles its own source (`compiler_zx/`) through `stage0 → stage1 → stage2 == stage3` with SHA-256 fixed-point verification. | [Compiler Internals](compiler-internals.md) |
| **External `std/`** | The standard library is not embedded inside the compiler binary; it ships as 38 `.zx` modules (13,827 lines; 49 files with `std.zm` and category `mod.zm` manifests) resolved via a 5-level search order. | [18 Modules & Packages](../tour/18-modules-and-packages.md) |
| **`.zm` Manifest** | Module or project manifest (`zynx.zm`, `mod.zm`, `manifest.zm`). Supports both legacy directive syntax and TOML mode (`[dependencies]`, etc.). | [18 Modules & Packages](../tour/18-modules-and-packages.md) |
| **`zynx.lock` (`lock_version = 2`)** | Lockfile storing local dependency SHA-256 hashes (TOML `[[package]]` and legacy line-style `ZYNXLOCK1`/`ZYNXLOCK2`). `--no-dep-lock` is debug-only and warns on every build. | [02 Toolchain Workflow](../guides/02-toolchain-workflow.md) |
| **`.zp` / `ZPX1` / `ZXA1` / `ZPE1` / `ZXD1`** | Platform-independent offline precompiled package format. 8-section `ZPX1` carries `ZXB1`, `ZXI1`, `ZHF1`, `ZXC1`, and `RS-GF256` recovery section `ZPE1`; `v0.7.1` adds optional trailing `ZXD1` dependency metadata; `--with-source` optionally embeds `ZXA1` source. | [Offline `.zp` Guide](../packages/guide.md) |
| **`zxpkg`** | One of the 7 pure-Zynx tools shipped by default in `v0.7.x`: an **offline** local `.zp` library packager (`pack`, `install`, `import`, `uninstall`, `inspect`, `repair`, `verify`, `list`, `deps`; zero network features). | [01 Install](../get-started/01-install.md) |
| **`wasm32-browser` / `wasm32-wasi`** | Two WebAssembly targets in `v0.7.x` (alongside four 32-bit native targets, 10 targets total; `v0.7.1` adds 32-bit `@asm("x86"\|"arm")`) powering the browser playground and WASI execution. | [05 WASM & 32-Bit Targets](../guides/05-wasm-and-32bit.md) |
| **Deterministic Build** | Outputs exclude timestamps, randomness, PIDs, and absolute host paths (PE `TimeDateStamp = 0`; runtime traps print normalized relative paths). | [Compiler Internals](compiler-internals.md) |
| **Safety Trap (Exit `101`)** | Default runtime checks (slice/string bounds, div/mod by zero, `INT_MIN / -1`, `!!` unwrap failure) that print to stderr and exit `101`. Disabled via `--unchecked`. | [03 Error Handling](../effective/03-error-handling.md) |
| **`ZPROF1`** | Lightweight trace format emitted by `zynxc --profile <trace>` or `std/diag/prof` and consumed by `zxprof` (`summary`, `flamegraph`, `chrome`). | [Grammar & CLI](grammar-and-cli.md) |
| **DWARF v4 / DAP** | Standard debug info emitted by `-g`/`--debug` and the stdio Debug Adapter Protocol server provided by `zxdb dap`. | [03 Debugging & Diagnostics](../guides/03-debugging-and-diagnostics.md) |

## Types & Abstraction

| Term | Meaning | Read More |
| --- | --- | --- |
| **Value Semantics** | Data lives inline by default and copies byte-for-byte on assignment/call (no implicit copy constructors and no GC). | [02 Ownership & Value Semantics](../effective/02-ownership-and-borrowing.md) |
| **Fixed-Width Numeric Types** | Non-keyword builtin types resolved in sema: `i8`, `i16`, `i32`, `u16`, `u32`, `u64`, `f32` (`i64` aliases `int`, `f64` aliases `float`). | [03 Fixed-Width & Casts](../tour/03-fixed-width-and-casts.md) |
| **Monomorphization** | Compile-time specialization generating separate code for each concrete type argument of generic `fn<T>`, `struct<T>`, `enum<T>`, and `class<T>`. | [10 Generics & `where`](../tour/10-generics-and-where.md) |
| **`where` Bound** | Contextual constraint clause (e.g., `where T: Ord + Copy` or a user `interface`) that does not consume any of the 43 reserved keywords. Checked at monomorphization; violations emit **`E0249`**. | [10 Generics & `where`](../tour/10-generics-and-where.md) |
| **`Option<T>` / `Result<T, E>`** | Generic enums: `Option<T>` holds `Some(T)` or `None`; `Result<T, E>` holds `Ok(T)` or recoverable `Err(E)`. | [09 `Option`/`Result` & `try`](../tour/09-option-result-and-try.md) |
| **`try` / `try { ... }`** | Error propagation operator and short-circuiting block expression for `Result<T, E>`; runs scoped `defer`/destructors in LIFO order before yielding `Err`. | [09 `Option`/`Result` & `try`](../tour/09-option-result-and-try.md) |
| **Exhaustiveness Check** | `match` must cover every enum variant, all 5 boxed types for `any`, or include a `_` wildcard (`E0213` otherwise). | [08 Enums, `match` & `any`](../tour/08-enums-match-and-any.md) |
| **Extension Function (`this` Receiver)** | Top-level function whose first parameter is marked `this` (e.g., `fn normSq(this Vec2 v)`), enabling static `v.normSq()` syntax with zero vtable overhead. | [06 Structs & Methods](../tour/06-structs-and-methods.md) |
| **`Fn(...) => R` Closure** | 16-byte fat pointer `{code_ptr, env_ptr}` capable of capturing outer locals; environments use atomic RC and per-lambda `drop_fn`. | [11 Closures & `std/core/scope`](../tour/11-closures-and-scope.md) |
| **`alias::Type` Qualified Type** | Module-qualified type annotation (`alias::Type` / `alias::Type<T...>`). `std` is a directory prefix only; writing `std::Type` emits `E0200`. | [18 Modules & Packages](../tour/18-modules-and-packages.md) |

## Memory, Pointers & Ownership

| Term | Meaning | Read More |
| --- | --- | --- |
| **Borrowed vs Heap-Owned `str`** | `str` is just `{ptr, len}` with no ownership tag. Literals, `arg_get`, `env_get`, and `String.view()` are borrowed (never `str_free`). `read_file`, `try_read_file`, `env_get_owned`, and `json_get_str` (on success) are heap-owned (must `str_free`). | [07 Slices & Strings](../tour/07-slices-and-strings.md) |
| **Move-Only (`E0248`)** | Copying or capturing any type with a `~Class()` destructor by value fails by default with **`E0248`** to prevent accidental double-free. | [02 Ownership & Value Semantics](../effective/02-ownership-and-borrowing.md) |
| **`@allow("copy")`** | Opt-out attribute permitting intentional value copy/capture of a destructor type (bypassing `E0248`). Separately, function-level `@allow("unwrap")` suppresses `W0204` under `--strict`. | [13 Classes & Interfaces](../tour/13-classes-and-interfaces.md) |
| **`dropInPlace<T>(*T)`** | Compiler intrinsic that runs destructors in place; used recursively by `Vec<T>`, `Deque<T>`, `RingBuf<T>`, `HashMap<K, V>`, `Channel<T>`, `Rc<T>`, and `Arc<T>`. | [16 Allocators & `Arena`](../tour/16-allocators-and-arena.md) |
| **`Arena::registerDrop`** | Registers a destructor callback on an `Arena` bump allocator to run in LIFO order on `reset()` or `~Arena()`. | [16 Allocators & `Arena`](../tour/16-allocators-and-arena.md) |
| **`Rc<T>` / `Arc<T>`** | Library-level reference-counted smart pointers (single-thread / atomic). Share explicitly via `share()`; calls `dropInPlace<T>` at zero strong count. No cycle collector. | [17 `Rc`/`Arc` & `Weak`](../tour/17-rc-arc-and-weak.md) |
| **`Weak<T>` / `ArcWeak<T>`** | Non-owning weak handles created via `downgrade()`; promoted via `upgradeBox()` (lock-free CAS on `ArcWeak`). | [17 `Rc`/`Arc` & `Weak`](../tour/17-rc-arc-and-weak.md) |
| **`@repr(C)`** | Struct layout attribute enforcing C natural alignment for ABI interop (`sizeof` reports exact byte size). | [15 Pointers & Layout](../tour/15-pointers-and-layout.md) |
| **`may-be-freed` Check** | Conservative compile-time check tracking `delete` on local class pointers across straight-line paths and `if`/`else`/`match` merges (`E0244` double delete, `E0245` use after delete; no alias tracking). | [15 Pointers & Layout](../tour/15-pointers-and-layout.md) |

## Concurrency, Low-Level, Optimization & Diagnostics

| Term | Meaning | Read More |
| --- | --- | --- |
| **`Poll<T>` / `Waker` / `Reactor`** | Stackless async primitives in `std/sync/async`: `Poll<T>` is `Ready(T) | Pending`; `Reactor` wraps `std/sync/poll::Poller` (`epoll` / `IOCP` / `kqueue`). | [20 Concurrency & `async`](../tour/20-concurrency-and-async.md) |
| **Contextual `async fn` / `.await`** | Zero-new-keyword stackless coroutine sugar lowered by `async_lower.zx` into `<name>__Future` and `<name>__poll`; unsupported positions emit **`E0250`**. | [20 Concurrency & `async`](../tour/20-concurrency-and-async.md) |
| **`Channel<T>`** | Generic thread-safe channel in `std/sync/async`; drops unread elements via `dropInPlace<T>` on destruction. | [20 Concurrency & `async`](../tour/20-concurrency-and-async.md) |
| **`ZIR`** | Zynx Intermediate Representation: flat-pool block-parameter SSA IR (`--zir`, `--emit=zir`), currently an opt-in scalar prototype. | [Compiler Internals](compiler-internals.md) |
| **LSRA** | Linear Scan Register Allocation. ZIR allocates across 6 Win64 / 4 SysV / 9 ARM64 (`X19`–`X27`) registers; `mini-LSRA` promotes hot loops in the default backend. | [05 Performance & `-O0..-O3`](../effective/05-performance-and-opt.md) |
| **`@asm("x64"\|"arm64"\|"x86"\|"arm") { ... }`** | Unrestricted MSVC-style raw inline assembly block with direct local/param/global/fn references and zero optimization. Cross-arch rejected with **`E0251`**; encoding errors emit **`E0411`**. | [22 FFI & `@asm`](../tour/22-ffi-and-inline-asm.md) |
| **`ffi_call_abi`** | Mixed C ABI trampoline (`ffi_call_abi`, `ffi_call_abi_f64`, and camelCase wrappers) supporting up to 16 mixed int/pointer/`f64` arguments across Win64, SysV AMD64, and AAPCS64. | [22 FFI & `@asm`](../tour/22-ffi-and-inline-asm.md) |
| **`@dep` / `@bind`** | Function-level dependency gate and priority binding: missing/unverified dep emits `E0246`, `@bind` overload miss emits `E0247`, unannotated shadowing emits `W0203`. | [18 Modules & Packages](../tour/18-modules-and-packages.md) |
| **`@error("EUXXX", "msg")`** | Top-level compile-time user diagnostic attribute requiring `EU` + 3 uppercase hex digits (e.g., `EU0A3`). | [Errors & Stdlib](errors-and-stdlib.md) |
| **`E0248`–`E0254` / `E0411`–`E0416`** | Headline semantic and backend diagnostics: `E0248` Move-Only; `E0249` `where` bound; `E0250` `async`/`await`; `E0251` `@asm` arch; `E0252` use-after-move; `E0253` return local address; `E0254` escaping `this`; `E0411` inline assembler; `E0412`–`E0416` WASM and 32-bit backend limits. | [Errors & Stdlib](errors-and-stdlib.md) |
| **`defer` / RAII** | `defer` runs in LIFO order on scope exit, `return`, and `try` short-circuit, interleaved with `~Class()` destructors. Skipped on `panic` and exit-`101` traps. | [12 `defer` & RAII](../tour/12-defer-and-raii.md) |
| **3-Tier Diagnostic Codes** | `E0xxx`/`W0xxx` (compiler), `E1xxx`/`W1xxx` (environment/system, planned), `EUxxx`/`WUxxx` (user-defined; `EUxxx` shipped). | [Errors & Stdlib](errors-and-stdlib.md) |
