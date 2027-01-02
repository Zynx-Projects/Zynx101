# Official Packages Overview (Zynx-Packages)

**Eight official deterministic `.zp` library packages** targeting **`Zynx >= 0.6.0`** (verified on **`v0.7.0`**), covering core primitives, big integers, DNS, cryptography, complex/dense matrices, HTTP/1.1, cross-platform UI, and a starter template. · **Stdlib baseline**: `std/` = **38 `.zx` modules / 13,827 lines** (49 files with `.zm`) · **Global version**: `V0.1.1`

Zynx keeps its core standard library compact (38 `.zx` modules / 13,827 lines) and ships shared byte/bit helpers, arbitrary-precision integers, DNS resolution, cryptography, dense linear algebra, HTTP/1.1, and cross-platform UI as standalone official packages in [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages), packed by `zxpkg` into 8-section `ZPX1` precompiled `.zp` archives (`ZXB1` + `ZXI1` + `ZHF1` + `ZXC1` + `ZPE1`, with optional `--with-source` `ZXA1` source embedding).

> **Upgrade notice (`v0.7.x`)**: Legacy `v0.6.0` `.zp` archives lack the `ZPE1` footer and are rejected by `zynxc 0.7.x` with `E0108`. Repack them with the current `zxpkg pack --dir <pkg> -o <out.zp>`. The optional `ZXD1` dependency section added in `v0.7.1` is backward-compatible with `v0.7.0` archives; repacking with `v0.7.1` `zxpkg pack` enables `zxpkg deps` dependency analysis.

## 1. Selection & Dependency Graph

```mermaid
flowchart TD
    Core["zx-core (0.1.0)\nbits / endian / ct / ByteBuf"]
    BigInt["zx-bigint (0.1.0)\nBigInt / primality / modpow"]
    Dns["zx-dns (0.1.1)\nRFC 1035 DNS / hosts / TCP fallback"]
    Crypto["zx-crypto (0.1.1)\nSHA / HMAC / KDF / ChaCha20-Poly1305"]
    Matrix["zx-matrix (0.2.1)\nComplex / dense Matrix / solvers"]
    Http["zx-http (0.2.1)\nHTTP/1.1 codecs / client / server"]
    Ui["zx-ui (0.1.1)\n12-module retained/immediate UI"]
    Ex["zx-example (0.1.0)\nminimal .zp template"]

    Core --> Dns
    Core --> Crypto
    Core --> Ui
    Core --> Http
    Dns --> Http
```

| Domain | Core `std/` Provides | Official `.zp` Package Adds |
| --- | --- | --- |
| Bits & bytes | `std/core/mem`: allocation, copies, raw slices | `zx-core`: unsigned 32/64-bit shifts/rotates, endian codecs, `ctEqualRaw`/`ctZeroRaw`, alloc-free int formatting, overflow-safe `ByteBuf` |
| Big integers | `std/math/math`: 64-bit `checked*`/`divCeil`/`divFloor` and FDLIBM scalars | `zx-bigint`: radix-`2^30` arbitrary-precision `BigInt`, Karatsuba, Algorithm D, Montgomery/Barrett, BPSW primality testing |
| Math & LA | `std/math/math`: scalar functions, constants, float helpers | `zx-matrix`: `Complex` and IEEE-754 `f64` dense RAII `Matrix`, factorizations, solvers |
| Networking & DNS | `std/net/net`: blocking TCP/UDP sockets and primitives | `zx-dns`: RFC 1035 codecs, compression-pointer hardening, hosts/resolv, UDP→TCP fallback; `zx-http`: HTTP/1.1 codecs, client, server |
| Randomness & security | `std/math/entropy` / `std/math/rand`: OS entropy and non-crypto PRNG | `zx-crypto`: SHA-256/512, HMAC, HKDF, PBKDF2, ChaCha20-Poly1305, strict codecs |
| User interface | `std/io/console`: stdin/stdout and unified `printf` | `zx-ui`: retained/immediate UI, Flex layout, `ARGB8888` rasterizer, native backends |

## 2. All 8 Official Packages

| Package | Version | Package Deps | Scope & Capabilities | Layout | Docs |
| --- | :---: | --- | --- | --- | --- |
| `zx-core` | `0.1.0` | none | Unsigned 32/64-bit ops, endian codecs, `ctEqualRaw`/`ctZeroRaw`, `rangesOverlap`, ASCII/Hex, `formatIntInto`, `ByteBuf` | Single-file | [Overview](zx-core/index.md) · [Basics](zx-core/basics.md) · [Advanced](zx-core/advanced.md) |
| `zx-bigint` | `0.1.0` | none | Radix-`2^30` `BigInt`, Karatsuba mul, Algorithm D div, RFC 8017 OS2IP/I2OSP, Montgomery/Barrett modpow, BPSW/Miller-Rabin primality | Single-file | [Overview](zx-bigint/index.md) · [Basics](zx-bigint/basics.md) · [Advanced](zx-bigint/advanced.md) |
| `zx-dns` | `0.1.1` | `zx-core` | RFC 1035 DNS codecs, RFC 5452 validation, compression-pointer cycle protection, hosts/resolv parsing, UDP with `TC=1` TCP fallback | Single-file | [Overview](zx-dns/index.md) · [Basics](zx-dns/basics.md) · [Advanced](zx-dns/advanced.md) |
| `zx-crypto` | `0.1.1` | `zx-core` | SHA-256/512, HMAC, HKDF, PBKDF2, ChaCha20-Poly1305 AEAD, strict Hex/Base64/Base64URL, CSPRNG, constant-time compare & zeroization | Single-file | [Overview](zx-crypto/index.md) · [Basics](zx-crypto/basics.md) · [Advanced](zx-crypto/advanced.md) |
| `zx-matrix` | `0.2.1` | none | `Complex` and IEEE-754 `f64` dense RAII `Matrix` (factories, broadcasting, reductions, norms, `det`/`solveInto`/`invInto`/`luInto`/`qrInto`/`cholInto`) | Single-file | [Overview](zx-matrix/index.md) · [Basics](zx-matrix/basics.md) · [Advanced](zx-matrix/advanced.md) |
| `zx-http` | `0.2.1` | `zx-core`, `zx-dns` | Plaintext HTTP/1.1 codecs (incl. `chunked`), anti-CRLF/smuggling guards, `HttpHeaders`, blocking IPv4 client & single-threaded `HttpServer` | Single-file | [Overview](zx-http/index.md) · [Basics](zx-http/basics.md) · [Advanced](zx-http/advanced.md) |
| `zx-ui` | `0.1.1` | `zx-core` | Cross-platform UI: retained `UiContext` + immediate `ImContext`, `UiApp`, Flex layout, `DisplayList`, `ARGB8888` rasterizer, Win32/Wayland+X11/AppKit backends | Multi-module `ZXA1` | [Overview](zx-ui/index.md) · [Basics](zx-ui/basics.md) · [Advanced](zx-ui/advanced.md) |
| `zx-example` | `0.1.0` | none | Minimal `.zp` packaging and import verification template (`greeting` / `hello` / `helloTo`) | Single-file | [Overview](zx-example/index.md) · [Basics](zx-example/basics.md) · [Advanced](zx-example/advanced.md) |

> **Notes**: Every official package follows the **Overview & API / Basics / Advanced** three-page layout. `zx-crypto` and `zx-bigint` are pure-Zynx reference implementations (not independently audited); `zx-http` is plaintext IPv4 only (no TLS, but now resolves hostnames via `zx-dns`); `zx-ui` native windowing is verified on Windows, while Linux/macOS await hardware runs.

## 3. Your First 3 Minutes with Any Official Package

Using `zx-example` (`0.1.0`), walk through pack, install/verify, and run.

### Step 1: Obtain or Repack `.zp` and `SHA256SUMS`

Download `<name>-<version>.zp` from [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) Releases, or repack locally with the matching `zxpkg` (required for `v0.7.x`):

```powershell
# PowerShell (ensure the new zynxc.exe is on PATH)
zxpkg pack --dir packages/zx-example -o dist/zx-example-0.1.0.zp --zynxc zynxc --std-dir <std>
Get-FileHash dist/zx-example-0.1.0.zp -Algorithm SHA256
```

```bash
# Bash (Linux / macOS)
zxpkg pack --dir packages/zx-example -o dist/zx-example-0.1.0.zp --zynxc zynxc --std-dir <std>
sha256sum dist/zx-example-0.1.0.zp
```

> Packages `zx-dns`, `zx-crypto`, and `zx-ui` also require `zx-core.zp`; `zx-http` requires both `zx-core.zp` and `zx-dns.zp`.

### Step 2: Choose an Import Path

**Option A: `zxpkg install` (Project / User / Global Scopes)**

```text
zxpkg install dist/zx-example-0.1.0.zp --project --dir my_app --sha256 <64-hex-sha256>
zxpkg verify --all --dir my_app
zxpkg list --all --dir my_app
```

(The legacy alias `zxpkg import` remains supported.) Use `zxpkg inspect <file.zp>` to inspect `ZPX1` metadata and `ZXI1` interfaces, or `zxpkg repair <damaged.zp> -o <out.zp>` to restore damaged archives via `RS-GF256`.

**Option B: Direct Loading with `zynxc -L` (Fast Iteration)**

The compiler looks up **`<spec>.zp`**, so drop the version suffix (e.g. `libs/zx-example.zp`):

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

### Step 3: Write and Run Your First Consumer

Alias hyphenated package names with `as` and call via `alias::symbol`:

```zynx
// requires-pkg: zx-example
import "std/io/console";
import "zx-example" as zx_example;

fn main() => int {
    println(zx_example::greeting());
    zx_example::hello();
    zx_example::helloTo("Zynx");
    return 0;
}
```

Output:

```text
Hello, Zynx!
Hello, Zynx!
Hello, Zynx!
```

## 4. Recommended Learning Order & Cross-Package Architectures

1. [`zx-example`](zx-example/index.md) — `.zp` packing, hashes, `zxpkg install`, and multi-module layout.
2. [`zx-core`](zx-core/index.md) — unsigned bit ops, endian codecs, constant-time helpers, and overflow-safe `ByteBuf`.
3. [`zx-bigint`](zx-bigint/index.md) — RAII big integers, Karatsuba, Montgomery/Barrett modpow, and primality testing.
4. [`zx-dns`](zx-dns/index.md) — RFC 1035 codecs, compression-pointer defense, and UDP→TCP fallback.
5. [`zx-crypto`](zx-crypto/index.md) — hashes/HMAC, KDF chains, and ChaCha20-Poly1305 AEAD.
6. [`zx-matrix`](zx-matrix/index.md) — `Complex`, dense matrix factorizations, and OLS regression.
7. [`zx-http`](zx-http/index.md) — strict HTTP/1.1 codecs, anti-CRLF/smuggling guards, and loopback REST APIs.
8. [`zx-ui`](zx-ui/index.md) — 12-module retained/immediate UI, custom canvases, and native backends.

### Cross-Package Architecture Ideas

| Architecture | Package Roles | Key Practice |
| --- | --- | --- |
| **Webhook HMAC Verifier** (`zx-http` + `zx-crypto` + `zx-core` + `zx-dns`) | `zx-http` parses requests and `X-Signature-256`; `zx-crypto` computes `hmacSha256Hex` and checks with `ctEqual` | Reuses `zx-core` constant-time compare and `ByteBuf`; `str_free` allocated hex strings |
| **Waveform / Heatmap Tool** (`zx-matrix` + `zx-ui` + `zx-core`) | `zx-matrix` computes transforms and normalized grids; `zx-ui` renders `ARGB8888` canvases and immediate widgets | Keep numeric buffers separate from UI rendering to avoid per-frame allocations |

## 5. Global Versioning (`V<MAJOR>.<MINOR>.<PATCH>`)

Individual packages carry independent SemVer versions; the monorepo compatibility version and Git release tags use root `VERSION` (currently **`V0.1.1`**) with an uppercase `V` prefix:

- **`MAJOR`**: compatible Zynx major version (`Zynx v0.x.y` → `0`, `Zynx v1.x.y` → `1`).
- **`MINOR`**: incremented on **breaking** package changes; **does not reset** when `MAJOR` bumps alone.
- **`PATCH`**: incremented on regular updates; **resets to `0` only when `MINOR` bumps**.

## 6. Migration & Next Steps

- Upgrading from `v0.6.0` to `v0.7.0` (including `.zp` repacking) → [Migrating from `v0.6.0` to `v0.7.0`](../reference/v06-to-v07-migration.md)
- Historical `v0.5.0` extractions → [Migrating from `v0.5.0` to `v0.6.0`](../reference/v05-to-v06-migration.md)
- Container & multi-module spec → [Offline `.zp` Packaging & Usage Guide](guide.md)
