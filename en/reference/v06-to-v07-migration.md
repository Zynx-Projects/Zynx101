# Migrating from `v0.6.0` to `v0.7.0`

> Upgrading from `v0.5.0` to `v0.6.0`? See the historical [Migrating from `v0.5.0` to `v0.6.0`](v05-to-v06-migration.md) guide. This page covers `v0.6.0 → v0.7.0` (formal release).

## 1. Categorized Standard Library (Scheme A2)

`std/` moved from flat paths into 10 category directories (**38 `.zx` modules / 13,827 lines / 49 files with `.zm`**). Legacy flat imports still resolve read-only with **`W0108`** deprecation warnings.

| Old Path (`W0108`) | New Path |
| --- | --- |
| `std/mem`, `std/arena`, `std/rc`, `std/option`, `std/result`, `std/scope` | `std/core/<name>` |
| `std/vec`, `std/collections` | `std/collections/<name>` (adds `sort`) |
| `std/string`, `std/json` | `std/text/<name>` (adds `regex`, `charset`, `i18n`) |
| `std/io`, `std/console`, `std/fs`, `std/dir`, `std/path` | `std/io/<name>` |
| `std/os`, `std/process`, `std/ffi` | `std/sys/<name>` (adds `sys`, `wasm_rt`) |
| `std/net` | `std/net/net` (adds IPv4/IPv6/CIDR/MAC) |
| `std/thread`, `std/sync`, `std/async`, `std/poll` | `std/sync/<name>` |
| `std/time` | `std/time/time` (adds `tzdata`) |
| `std/math`, `std/rand`, `std/entropy` | `std/math/<name>` (`math` adds `checked*`/`divCeil`/`divFloor`) |
| `std/dbg`, `std/prof` | `std/diag/<name>` |

Rust + C dual imports (`import std::{...};`, `import "std/core";`, `mod.zm` re-exports) and `--no-prelude` (opt out of implicit `std/core/{mem,option,result}`) are also supported.

## 2. Ownership, Move Semantics & Diagnostics

| Area | `v0.6.0` | `v0.7.0` | Action |
| --- | --- | --- | --- |
| Escaping closure capturing `this` | `W0202` warning | **`E0254` hard error** | Copy needed fields into locals before capturing |
| Single move of a destructor type (`String b = a;`) | Failed with `E0248` | Allowed (guarded by `drop_flag`); reuse fails with **`E0252`** | Use `*T` to borrow or `Rc`/`Arc` to share |
| Returning address of a local (`&local`) | Not uniformly rejected | **`E0253` hard error** | Return the value or allocate on the heap |
| Diagnostics & tool prefixes | Single-line | Source snippets + `^` + `note:` + default `help:` + `zynxc explain <code>` + `--diag=short`; all 7 tools emit `<tool>: error:` | Pass `--diag=short` for single-line CI parsing |

## 3. Breaking Package Format Upgrade (`ZPX1` + `ZPE1`)

Starting in `v0.7.0`, `.zp` packages use the 8-section `ZPX1` precompiled format (`ZXB1` + `ZXI1` + `ZHF1` + `ZXC1` + `ZPE1` with `RS-GF256` recovery). **Old `v0.6.0` `.zp` files fail with `E0108`** and must be repacked:

```text
zxpkg pack --dir <pkg_dir> -o <name>-<ver>.zp --with-source --recovery 5
```

`zxpkg` also adds `install`/`uninstall` (Project/User/Global scopes), `inspect`, and `repair`.

## 4. New Targets & Math Helpers

- **WebAssembly**: `wasm32-browser` / `wasm32-wasi`, `std/sys/wasm_rt`, and browser `playground/`; adds `E0412`–`E0415`.
- **32-bit targets**: `windows-x86`, `linux-x86`, `linux-arm`, `windows-arm`; adds `E0416`.
- **Checked math**: `INT_MIN` / `INT_MAX`, `checkedAdd`/`Sub`/`Mul`/`Div`/`Rem`/`Neg`/`Abs`, `divCeil`/`checkedDivCeil`, and `divFloor`/`checkedDivFloor` in `std/math/math`.
- **Reproducible builds**: PE32+/COFF default to current wall-clock timestamp; pass `--reproducible` for byte-identical outputs.
- **String literals**: adds multiline raw strings `r"..."`/`r#"..."#` and `\uXXXX`/`\u{H...}`.
- **Internal ABI v2 & ARM64 flags**: register-passing ABI v2 across all four 64-bit targets, plus `--fp-contract=off|fast`, `--page-size 4096|16384|65536`, `--target-cpu`, `--target-feature`, and `zynxc run -- <args...>` forwarding.
- **Library-mode, DWARF, `zxfmt` & `ZXB1` fixes**: `--emit=obj`/`--lib=static|dynamic` prune unused implicit prelude and emit self-contained exit-`101` `panic_loc` stubs; x64/ARM64/Thumb-2 emit function-header DWARF lines; `zxfmt` fixes spacing for `} else`, `Option<*T>`, `*(expr)`, `-(expr)`, `*[]T`, `fn(...)`, and `>>`; `ZXB1` preserves `EX_ENUM` module qualifiers (`zx-crypto`, etc.).

## 5. `v0.7.0 → v0.7.1` Fixes & Additions

- **3-stage non-recursive import planner (`--no-import-opt` / `--import-plan`)**: upgrades module/alias/visited lookups to O(1) hash indexes with path and lock-hash caches; conservatively prunes unused `std/*/mod.zm` umbrella submodules by default for executables; restores transitive prelude pruning in library builds (preventing `E0402` from `std/core/result` pulling in `std/io/fs`); suppresses `W0108` for `std/`-internal imports.
- **`ZXD1` dependency metadata & `zxpkg deps`**: adds non-critical `ZPX1` Section 3 TLV `ZXD1` (`tag = 1`, backward-compatible with `v0.7.0`); adds `zxpkg deps` with SemVer 2.0 range matching and blocks/rolls back `install`/`import` on missing required dependencies (optional ones warn; override with `--no-deps-check`).
- **32-bit `@asm("x86"|"arm")` & `linux-arm` updates**: `@asm("x86")` ran live on WOW64 `windows-x86`; `linux-x86`/`linux-arm`/`windows-arm` `@asm` cross-builds pass structural and DWARF checks; `linux-arm` expands with `clone`/`futex` threads, `run_capture`, `ffi`/`dl`, OOP RTTI, `Result` `main`, `try`/`defer`, and 64-bit float casts (pending ARMv7 hardware/QEMU execution).
- **`std/net/net` & runtime fixes**: adds IPv6 sockets and common option helpers plus 8-byte 32-bit Linux `timeval`; fixes `xrt_rename_file` returning `false` after a successful rename on Windows x64 and Linux x64, `R9` aliasing in ARM32/Thumb-2 `copy_mem`, and `E0401` module attribution on x64/ARM64.

## 6. `v0.7.1 → v0.7.2`: Strict `std/net/net` vs `zx-net` Boundary (Breaking)

- **Breaking cleanup**: `v0.7.2` restricts `std/net/net.zx` strictly to lowest-level primitives (`2,685 → 2,381` lines), drops `TcpStream`'s hidden line-buffer state and `std/time/time` import, and removes 15 high-level convenience APIs:
  - `TcpStream.{sendAllRaw,sendAll,sendAllTimeout,recvSome,recvExact,readLine,localPort}`
  - `TcpListener.{bind,bindWithBacklog,acceptStream,localPort}`
  - `UdpSocket.{bindStr,localPort}`
  - Top-level `tcpConnectSocketAddr` and `tcpConnectAddr`
- **How to migrate**: For fast app networking, switch to `Zynx-Packages/packages/zx-net` (`NetStream`, `NetListener`, `NetUdp`, `Endpoint`; `engines.zynx = ">=0.7.1 <1.0.0"`; more convenient, less raw flexibility than `std/net/net`). For custom protocols, raw `fd`/L2 frames, or zero-buffer control, keep using `std/net/net` (`bindAndListen`/`acceptFd`/`send`/`recv`/`pollOne`/`getSocketLocalAddr`/`tcpConnectTimeout`/`tcpConnectV6Timeout`).
- **Guard & SemVer note**: Adds `scripts/check_net_boundary.py` (144-symbol low-level allowlist). Under SemVer 2.0.0 `0.y.z` rules, removing public APIs nominally recommends `0.8.0`; shipped as `v0.7.2` per maintainer override.
