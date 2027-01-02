# FAQ (Zynx `v0.7.1`)

Straight answers to the design trade-offs and runtime quirks people run into most often with Zynx `v0.7.1`.

## Why does Zynx have no borrow checker?

Zynx prioritizes a small, self-hosted, fast compiler with a C-like mental model over lifetime annotations and whole-program borrow checking. In return, it ships practical low-friction guardrails: Move-Only checking by default for `~Class()` types (`E0248`), conservative branch-merged `may-be-freed` `delete` diagnostics (`E0244`/`E0245`), escaping-`this` errors (`E0254`), use-after-move checks (`E0252`), return-local-address checks (`E0253`), atomic RC + `drop_fn` on `Fn` closures, and default-on runtime safety traps (exit `101`). See [02 Ownership & Value Semantics](../effective/02-ownership-and-borrowing.md).

## Why keep 43 reserved keywords and make `where`, `async`, and `.await` contextual?

To protect backwards compatibility: existing identifiers (`let`, `where`, `async`, `await`) never turn into sudden syntax errors. `where` activates only after generic headers, `async` only before `fn`, and `.await` only in postfix member position. See [Grammar & CLI](grammar-and-cli.md).

## Why are `crypto`, `http`, and `matrix` not in `std/`?

To keep core `std/` compact and auditable (38 `.zx` modules / 13,827 lines; 49 files with `std.zm` and category `mod.zm` manifests) without slowing bootstrap or tying domain libraries to compiler releases. Cryptography, complex/matrix math, HTTP, and DNS live in official packages (`zx-core`, `zx-bigint`, `zx-dns`, `zx-crypto`, `zx-matrix`, `zx-http`, `zx-ui`, `zx-example`), while `std/` focuses on cross-platform fundamentals (`std/math/entropy`, TCP/UDP/L2 `std/net/net`, FDLIBM scalar `std/math/math`). See [Official Packages](../packages/index.md).

## Why does `dl_open` return `null` on Linux static ELF64?

By default `zynxc` emits **static ELF64 binaries** on Linux x64 with zero dynamic linker dependency (no `libc.so` or `ld-linux`), so there is no in-process `dlopen`. `std/sys/ffi::dl_open` therefore returns `null` and `openLibResult` returns a clear explanation. Use `std/sys/os::linux_syscall6` for kernel syscalls or `ffi_call6`/`ffi_call_abi` for in-process function pointers. See [Errors & Stdlib](errors-and-stdlib.md).

## Why does `ZIR` never fold floating-point operations?

IEEE-754 arithmetic is sensitive to `NaN` payloads, `-0.0` sign bits, subnormals, and rounding modes. Compile-time decimal round-tripping or algebraic rewrites (like `x + 0.0` or `x * 0.0`) can silently alter `-0.0` or hide `NaN`. Both `opt.zx` and `zir.zx` therefore **forbid float folding and algebraic simplification** (`opt.zx` only propagates verbatim `EX_FLOAT` literal text) so semantics remain identical across optimization levels. See [Compiler Internals](compiler-internals.md).

## When should I use `@asm` vs `ffi_call_abi` vs `linux_syscall6`?

| Task | Best Choice | Why |
| --- | --- | --- |
| Invoke a Linux kernel syscall from a static ELF64 binary | `std/sys/os::linux_syscall6` | Works with no dynamic linker using the single canonical stdlib declaration |
| Call an external C function pointer across Win64 / SysV / AAPCS64 (up to 16 mixed int/ptr/`f64` args) | `std/sys/ffi::ffi_call_abi` / `ffi_call_abi_f64` | Handles per-platform GPR/FP register pools and stack spillover |
| Read hardware counters (`cntvct_el0`, `rdtsc`), privileged ops, or hand-tune hot code | `@asm("x64"|"arm64"|"x86"|"arm") { ... }` | Emits machine code in source order with no optimization, trading away portability (`E0251` cross-arch) |

See [04 C ABI & `@asm` Safety Boundaries](../effective/04-interop-and-unsafe.md).

## Why does `panic` exit `1` or `101` without running `defer`?

Zynx has **no exceptions or stack unwinding**:

- Library `std/sys/os::panic(msg)` and `panicCode(code, msg)` print to stderr and exit **`1`**.
- Compiler-generated safety traps (bounds, div/mod-by-zero, `INT_MIN / -1`, `!!` unwrap failure) print `panic: <reason> at <rel-file>:<line>` (plus optional frame-pointer hex backtrace when `ZYNX_BACKTRACE=1`) and exit **`101`**.

Neither runs `defer` or `~Class()`. For recoverable errors that need deterministic LIFO cleanup, use `Result<T, E>` + `try` (or `try { ... }`). See [03 Error Handling](../effective/03-error-handling.md).

## Why did `import "std/io"` skip some submodules? How do I turn that off?

Starting in `v0.7.1`, executable builds run a 3-stage non-recursive import planner that conservatively prunes unused `std/*/mod.zm` umbrella submodules by default. Pass `--import-plan` to inspect what was pruned, or `--no-import-opt` to disable pruning (it is already disabled for `.zp` and `--lib=*` builds).

## Why did `zxpkg install` block an installation?

In `v0.7.1`, `zxpkg install`/`import` reads `ZXD1` dependency metadata (falling back to `ZXB1`/`ZXA1` on older packages) and rolls back if a required dependency is missing or fails its SemVer 2.0 range (optional `@dep`/`@bind` entries only warn). Run `zxpkg deps --tree --optimize` to see what is missing, or pass `--no-deps-check` to override explicitly.

## Why is `zxpkg` offline-only?

Until a hosted registry exists, keeping package tooling strictly offline, deterministic, and auditable (zero network code, zero TLS/HTTP stack inside the toolchain, no hidden fetches) fits Zynx's zero-dependency philosophy. `zxpkg pack/import/verify/list` operates purely on local `ZPX1`/`ZXA1` `.zp` archives with SHA-256 verification (anti-Zip-Slip, symlink rejection, full `CHECKSUMS` checks).

## Is `zx-crypto` audited?

**No.** `zx-crypto` is a pure-Zynx Tier 1 implementation (backed by `std/math/entropy` OS hardware entropy and zeroing) and has **not undergone an independent third-party cryptographic security audit**. Use it for learning, prototypes, and low-risk tooling; for regulated or high-stakes production workloads, call an audited system or mature library via `std/sys/ffi`. See [`zx-crypto`](../packages/zx-crypto/index.md).
