# Migrating from `v0.5.0` to `v0.6.0`

> Complete upgrade checklist for Zynx `v0.6.0` (stable). This is the **only** page in the tutorial allowed to list removed `v0.5.0` APIs and legacy diagnostic codes for migration lookup; all other pages describe `v0.6.0` exclusively.

## 1. Extracted Stdlib Packages (Moved to Official `.zp` Packages)

`v0.6.0` trims core `std/` back to **29 `.zx` modules (8,022 lines; 30 files with `std.zm`)** by moving domain libraries to `Zynx-Packages`:

| `v0.5.0` Location | `v0.6.0` Package | Notes |
| --- | --- | --- |
| `std/crypto.zx` | [`zx-crypto`](../packages/zx-crypto/index.md) | Remains pure-Zynx Tier 1 (**not independently audited**); OS entropy and zeroing stay in `std/entropy` |
| `Complex` / `complex*` / `Matrix` in `std/math.zx` | [`zx-matrix`](../packages/zx-matrix/index.md) | Scalar math and FDLIBM transcendentals stay in `std/math` |
| `HttpRequestLine` / `parseHttpRequestLine` in `std/net.zx` | [`zx-http`](../packages/zx-http/index.md) | Core TCP/UDP/poll and L2 primitives stay in `std/net` |

## 2. Removed Legacy / Non-Generic APIs

| Removed `v0.5.0` API | Module | `v0.6.0` Replacement |
| --- | --- | --- |
| `OptionInt` / `ResultInt` / `ResultStr` | `std/result` | Generic `Option<T>` (`std/option`) / `Result<T, E>` (`std/result`) |
| `IntList` / `StrIntMap` | `std/collections` | Generic RAII `Vec<T>` (`std/vec`) / `HashMap<K, V>` (`std/collections`) |
| `IntChannel` / `chan_new` & `chan_*` helpers | `std/async` | Generic RAII `Channel<T>` (`~Channel()` drops unread elements) |
| `lastDlError()` | `std/ffi` | Mutex-serialized `openLibResult()` / `loadSymResult()` returning owned `Err(str)` (thread-safe; low-level `dl_error()` remains internal and is not thread-safe if called directly) |

## 3. `W0205` Upgraded to Default Error `E0248`

| Version | Behavior |
| --- | --- |
| `v0.5.0` | Copying or capturing a type with `~Class()` emitted warning `W0205` by default (upgraded to error only under `--strict`) |
| **`v0.6.0`** | **Default compile error `E0248`** (matching `--strict`) to eliminate accidental double-free |
| Fixes | (1) Pass/borrow via `*T` pointer; (2) share via `Rc<T>`/`Arc<T>` using explicit `share()`; (3) add **`@allow("copy")`** only when value copy is intentionally safe |

> `Rc<T>` and `Arc<T>` also have destructors: `Rc<T> b = a;` fails with `E0248`. Use `Rc<T> b = Rc<T>(a.share());`.

## 4. `zxpkg` Re-Included in Default 7-Tool Releases (Offline)

`v0.5.0` default installers shipped only 6 tools. In `v0.6.0`, `zxpkg` is repositioned as an **offline, deterministic, `lib`-only local `.zp` library tool (no network features)** and is re-included across Windows NSIS, macOS `.pkg`, Linux `.deb`/`.rpm`, and portable archives (7 tools total).

Core offline workflow:

```text
zxpkg pack --dir <pkg> -o <pkg>-0.1.0.zp
zxpkg import <pkg>-0.1.0.zp --sha256 <hex>
zxpkg verify
zxpkg list
```

## 5. TOML `.zm` Manifests & `zynx.lock` (`lock_version = 2`)

- **`.zm` manifests**: `mod_parse_zm_manifest` now accepts both legacy directives (`module`/`version`/`entry`/`std`/`dep`/`import`) and TOML mode (`name`/`version`/`entry`/`std`/`[dependencies]`; auto-detected when the first non-empty, non-comment line starts with `[` or contains `=` before `;`/`//`).
- **`zynx.lock`**: Writer emits TOML **`lock_version = 2`** (`[[package]]` with `name`/`version`/`kind`/`source`/`sha256`/`path`). Readers and `compiler_zx/module.zx` remain backwards-compatible with legacy line-style `ZYNXLOCK1`/`ZYNXLOCK2` (`dep:<alias>=<sha256>`).

## 6. Headline `v0.6.0` Additions

- **Unrestricted MSVC-style inline assembly**: `@asm("x64"|"arm64") { ... }` (`E0251` cross-arch hard error, `E0411` assembler validation, zero optimization, verbatim `zxfmt` passthrough, ARM64 `mrs`/`msr` `0x7FFF` fix).
- **Contextual `async fn` / `.await` & `std/async::Reactor`**: Still 43 keywords; supports `void` `async fn`, top-level LIFO `defer`, and `.await` in `if`/`while`/`loop` (`E0250`).
- **Generic `where T: Bound` constraints**: Contextual syntax (`Eq`, `Ord`, `Copy`, user `interface`), violating bounds emit `E0249`.
- **4-tier `-O0`–`-O3` & opt-in `ZIR` SSA prototype**: `--zir` / `--emit=zir` on x86-64 and ARM64 scalars; `opt.zx` O(1) epoch speedup cut `-O2` opt time `-23.9%` and `-O3` `-23.8%`.
- **Resource safety & weak references**: Atomic RC + per-lambda `drop_fn` for `Fn` closures, `dropInPlace<T>`, `Weak<T>`/`ArcWeak<T>`, container & `Channel<T>` element drops, `Arena::registerDrop`.
- **Mixed C ABI trampoline & `ZXA1` memory loader**: `ffi_call_abi`/`ffi_call_abi_f64` (up to 16 mixed args), `@export("c")` bare `fn`-pointer wrapper fix, in-memory `ZXA1` bundles, and `src/lib.zx` default entry.
- **Pure-Zynx format verifier**: `lib/zynx_binfmt/verify.zx` (zero Python) wired into `zxtest --binfmt-verify` / `--verify-binfmt`; `zxdoc --check-markers` skips `.git`/`target`/`tests/invalid`/`differential/invalid`.

## 7. Upgrade Checklist

- [ ] Replace `std/crypto`, `Complex`/`Matrix`, and `HttpRequestLine` imports with `zx-crypto`, `zx-matrix`, and `zx-http`.
- [ ] Replace removed legacy APIs with `Option<T>`, `Result<T, E>`, `Vec<T>`, `HashMap<K, V>`, `Channel<T>`, and `openLibResult()`/`loadSymResult()`.
- [ ] Fix every `E0248` error (borrow via `*T`, call `share()`, or mark `@allow("copy")` only when verified safe).
- [ ] Switch local `.zp` workflows to `zxpkg pack/import/verify/list` and TOML `zynx.lock` (`lock_version = 2`).
- [ ] Re-run `zxdoc --check-markers .` on repos with doc-marker CI gates.

## 8. Remaining `v0.7` / `v0.8` Roadmap Boundaries

Not yet shipped in `v0.6.0`:

- Aggregate / address-taken `ZIR` SSA lowering, LICM, dominance-based bounds-check elimination, and register-pair aggregate ABI (`v0.7`).
- Optional SSE2 / AVX2 / NEON SIMD vectorization (`v0.8`; requires explicit no-alias proof and never enables fast-math reassociation by default).
- Generic `async fn`, `.await` inside `for` loops or nested value expressions, partial `~Class()` drop tracking on cancellation, borrow-across-await checks, and work-stealing scheduling.
- DNS client, TLS, and full HTTP stack (ecosystem packages, outside core `std/`).
