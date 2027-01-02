# Official Packages Overview (Zynx-Packages)

**14 official deterministic `.zp` library packages** targeting **`Zynx >= 0.7.0 <1.0.0`** (`[engines].zynx = ">=0.7.0 <1.0.0"`), covering core primitives, big integers, compression (DEFLATE/zlib/gzip), XML, serial ports, cryptography (incl. AES-GCM, X25519, Ed25519, P-256, P-384), ASN.1/X.509 certificates, dense matrices, dual-stack DNS, dual-stack TCP/UDP, TLS 1.3, HTTP/1.1 & HTTPS, cross-platform UI, and a starter template. · **Stdlib baseline**: `std/` = **38 `.zx` modules / 13,827 lines** (49 files with `.zm`) · **Global version**: `V0.1.2`

Zynx keeps its core standard library compact (38 `.zx` modules / 13,827 lines) and ships byte/bit helpers, arbitrary-precision integers, compression, XML, serial I/O, DNS, networking wrappers, cryptography, X.509, TLS 1.3, dense linear algebra, HTTP/HTTPS, and cross-platform UI as standalone official packages in [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages), packed by `zxpkg` into 8-section `ZPX1` precompiled `.zp` archives (`ZXB1` + `ZXI1` + `ZHF1` + `ZXC1` + `ZPE1`, optional `--with-source` `ZXA1` source archive, and `v0.7.1` optional `ZXD1` dependency metadata).

> **Upgrade notice (`v0.7.x`)**: Legacy `v0.6.0` `.zp` archives lack the `ZPE1` footer and are rejected by `zynxc 0.7.x` with `E0108`. Repack them with the current `zxpkg pack --dir <pkg> -o <out.zp>`. The optional `ZXD1` dependency section added in `v0.7.1` is backward-compatible with `v0.7.0` archives; repacking with `v0.7.1` `zxpkg pack` enables `zxpkg deps` dependency analysis.

## 1. Selection & Dependency Graph

```mermaid
flowchart TD
    Core["zx-core (0.1.0)\nbits / endian / CT / ByteBuf"]
    BigInt["zx-bigint (0.1.0)\nBigInt / primality / modpow"]
    Zlib["zx-zlib (0.1.0)\nDEFLATE / zlib / gzip"]
    Xml["zx-xml (0.1.0)\nXML 1.0 DOM / builder"]
    Serial["zx-serial (0.1.0)\nserial ports"]
    Dns["zx-dns (0.2.0)\nIPv4/IPv6 DNS / dual-stack"]
    Net["zx-net (0.1.0)\ndual-stack TCP/UDP / MemPipe"]
    Crypto["zx-crypto (0.2.0)\nhash / AEAD / X25519 / ECC"]
    X509["zx-x509 (0.1.0)\nDER/PEM / RSA / X.509"]
    Tls["zx-tls (0.1.0)\npure-Zynx TLS 1.3"]
    Matrix["zx-matrix (0.2.1)\nComplex / dense Matrix"]
    Http["zx-http (0.3.0)\nHTTP/1.1 & HTTPS / router / pool"]
    Ui["zx-ui (0.1.1)\n12-module retained/immediate UI"]
    Ex["zx-example (0.1.0)\nminimal .zp template"]

    Core --> Zlib
    Core --> Xml
    Core --> Serial
    Core --> Dns
    Core --> Net
    Core --> Crypto
    Core --> X509
    Core --> Tls
    Core --> Http
    Core --> Ui
    Dns --> Net
    BigInt --> X509
    Crypto --> X509
    Crypto --> Tls
    X509 --> Tls
    Net --> Tls
    Dns --> Http
    Net --> Http
    Tls --> Http
    Zlib --> Http
```

| Domain | Core `std/` Provides | Official `.zp` Package Adds |
| --- | --- | --- |
| Bits & bytes | `std/core/mem`: allocation, copies, raw slices | `zx-core`: unsigned 32/64-bit shifts/rotates, endian codecs, `ctEqualRaw`/`ctZeroRaw`, alloc-free int formatting, overflow-safe `ByteBuf` |
| Compression & XML | Not built in | `zx-zlib`: DEFLATE/zlib/gzip (multi-member, CRC32/Adler32, bomb cap); `zx-xml`: flat DOM and XML 1.0 parser/builder with DTD/XXE disabled |
| Serial ports | Not built in | `zx-serial`: Win32 `\\.\COMn`, Linux `termios2`, macOS `termios`/`IOSSIOSPEED` |
| Big integers | `std/math/math`: 64-bit `checked*`/`divCeil`/`divFloor` and FDLIBM scalars | `zx-bigint`: radix-`2^30` arbitrary-precision `BigInt`, Karatsuba, Algorithm D, Montgomery/Barrett, BPSW primality testing |
| Math & LA | `std/math/math`: scalar functions, constants, float helpers | `zx-matrix`: `Complex` and IEEE-754 `f64` dense RAII `Matrix`, factorizations, solvers |
| Networking, TLS & HTTP | `std/net/net`: lowest-level OS sockets, options, `poll`, L2 & address primitives (highest flexibility) | `zx-dns`: IPv4/IPv6 dual-stack DNS; `zx-net`: high-level ergonomic wrapper over `std/net/net` (easier to start with, less flexible than raw primitives); `zx-tls`: strict TLS 1.3; `zx-http`: HTTP/1.1 & HTTPS, gzip, `CookieJar`, connection pool & `HttpRouter` |
| Randomness, crypto & certs | `std/math/entropy` / `std/math/rand`: OS entropy and non-crypto PRNG | `zx-crypto`: SHA-256/384/512, BLAKE2b, Argon2, AES-GCM, ChaCha20-Poly1305, X25519/Ed25519/P-256/P-384; `zx-x509`: DER/PEM, RSA, system root chain verification |
| User interface | `std/io/console`: stdin/stdout and unified `printf` | `zx-ui`: retained/immediate UI, Flex layout, `ARGB8888` rasterizer, native backends |

## 2. All 14 Official Packages

| Package | Version | Package Deps | Scope & Capabilities | Layout | Docs |
| --- | :---: | --- | --- | --- | --- |
| `zx-core` | `0.1.0` | none | Unsigned 32/64-bit ops, endian codecs, `ctEqualRaw`/`ctZeroRaw`, `rangesOverlap`, ASCII/Hex, `formatIntInto`, `ByteBuf` | Single-file | [Overview](zx-core/index.md) · [Basics](zx-core/basics.md) · [Advanced](zx-core/advanced.md) |
| `zx-bigint` | `0.1.0` | none | Radix-`2^30` `BigInt`, Karatsuba mul, Algorithm D div, RFC 8017 OS2IP/I2OSP, Montgomery/Barrett modpow, BPSW/Miller-Rabin primality | Single-file | [Overview](zx-bigint/index.md) · [Basics](zx-bigint/basics.md) · [Advanced](zx-bigint/advanced.md) |
| `zx-zlib` | `0.1.0` | `zx-core` | RFC 1950/1951/1952 DEFLATE, zlib, gzip (multi-member, CRC32/Adler32, `64 MiB` default cap) | Multi-module `ZXA1` | [Overview & API](zx-zlib/index.md) |
| `zx-xml` | `0.1.0` | `zx-core` | Safe XML 1.0: flat-arena DOM, path queries, `XmlBuilder`, DTD/external entities disabled by default | Multi-module `ZXA1` | [Overview & API](zx-xml/index.md) |
| `zx-serial` | `0.1.0` | `zx-core` | Cross-platform serial ports (Win32 `kernel32`, Linux `termios2`, macOS `termios`/`IOSSIOSPEED`), port listing, `readLine`/`readUntil` | Multi-module `ZXA1` | [Overview & API](zx-serial/index.md) |
| `zx-dns` | `0.2.0` | `zx-core` | RFC 1035/5452 DNS (A + AAAA + dual-stack `resolveHost`), compression-pointer protection, hosts/resolv, UDP→TCP fallback | Single-file | [Overview](zx-dns/index.md) · [Basics](zx-dns/basics.md) · [Advanced](zx-dns/advanced.md) |
| `zx-net` | `0.1.0` | `zx-core`, `zx-dns` | Dual-stack TCP/UDP (`"host:port"` / `"[::1]:port"`), `NetStream`/`NetListener`/`NetUdp`, `ByteTransport`, `MemPipe` | Multi-module `ZXA1` | [Overview & API](zx-net/index.md) |
| `zx-crypto` | `0.2.0` | `zx-core` | SHA-256/384/512, BLAKE2b, HMAC/HKDF, PBKDF2, Argon2, AES-128/256-GCM, ChaCha20-Poly1305, X25519, Ed25519, P-256/P-384, CSPRNG | Multi-module `ZXA1` | [Overview](zx-crypto/index.md) · [Basics](zx-crypto/basics.md) · [Advanced](zx-crypto/advanced.md) |
| `zx-x509` | `0.1.0` | `zx-core`, `zx-bigint`, `zx-crypto` | Strict ASN.1 DER/PEM, RSA PKCS#1 v1.5/PSS, X.509 v3 chain verification, RFC 6125 DNS/IP SAN, `TrustStore` | Multi-module `ZXA1` | [Overview & API](zx-x509/index.md) |
| `zx-tls` | `0.1.0` | `zx-core`, `zx-crypto`, `zx-x509`, `zx-net` | Strict TLS 1.3 (RFC 8446) client & minimal server, 3 suites, `x25519`/`P-256`/`P-384` + HRR, `KeyUpdate`, `close_notify` | Multi-module `ZXA1` | [Overview & API](zx-tls/index.md) |
| `zx-matrix` | `0.2.1` | none | `Complex` and IEEE-754 `f64` dense RAII `Matrix` (factories, broadcasting, reductions, norms, `det`/`solveInto`/`invInto`/`luInto`/`qrInto`/`cholInto`) | Single-file | [Overview](zx-matrix/index.md) · [Basics](zx-matrix/basics.md) · [Advanced](zx-matrix/advanced.md) |
| `zx-http` | `0.3.0` | `zx-core`, `zx-dns`, `zx-net`, `zx-tls`, `zx-zlib` | HTTP/1.1 & HTTPS (TLS 1.3) client/server, auto `gzip`/`deflate`, safe redirects, IPv6 URLs, `CookieJar`, `HttpConnPool`, `HttpRouter` | Multi-module `ZXA1` | [Overview](zx-http/index.md) · [Basics](zx-http/basics.md) · [Advanced](zx-http/advanced.md) |
| `zx-ui` | `0.1.1` | `zx-core` | Cross-platform UI: retained `UiContext` + immediate `ImContext`, `UiApp`, Flex layout, `DisplayList`, `ARGB8888` rasterizer, Win32/Wayland+X11/AppKit backends | Multi-module `ZXA1` | [Overview](zx-ui/index.md) · [Basics](zx-ui/basics.md) · [Advanced](zx-ui/advanced.md) |
| `zx-example` | `0.1.0` | none | Minimal `.zp` packaging and import verification template (`greeting` / `hello` / `helloTo`) | Single-file | [Overview](zx-example/index.md) · [Basics](zx-example/basics.md) · [Advanced](zx-example/advanced.md) |

> **Notes**: `zx-crypto`, `zx-bigint`, `zx-x509`, and `zx-tls` are pure-Zynx reference implementations (**not independently audited**; constant-time helpers express source-level intent only). `zx-http 0.3.0` HTTPS supports TLS 1.3 only (no TLS 1.2 fallback). `zx-ui` is verified on real Windows x64 and macOS ARM64 hardware; Linux Wayland/X11 awaits a live desktop compositor test. The 6 newly added packages currently ship concise Overview & API pages (full `basics`/`advanced` walkthroughs can follow later).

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

> Packages `zx-dns`, `zx-crypto`, `zx-zlib`, `zx-xml`, `zx-serial`, and `zx-ui` require `zx-core.zp`; `zx-http` (`0.3.0`) requires `zx-core`, `zx-bigint`, `zx-crypto`, `zx-x509`, `zx-dns`, `zx-net`, `zx-tls`, and `zx-zlib` (use `v0.7.1` `zxpkg deps` to check dependency completeness).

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
4. [`zx-dns`](zx-dns/index.md) — RFC 1035/5452 codecs, AAAA dual-stack lookups, and UDP→TCP fallback.
5. [`zx-crypto`](zx-crypto/index.md) — hashes/HMAC, KDFs, AES-GCM, ChaCha20-Poly1305, and X25519/Ed25519/P-256/P-384.
6. [`zx-matrix`](zx-matrix/index.md) — `Complex`, dense matrix factorizations, and OLS regression.
7. [`zx-http`](zx-http/index.md) — HTTP/1.1 & HTTPS (TLS 1.3), auto-gzip, `CookieJar`, connection pooling, and `HttpRouter`.
8. [`zx-ui`](zx-ui/index.md) — 12-module retained/immediate UI, custom canvases, and native backends.
9. New `V0.1.2` foundation & protocol packages: [`zx-zlib`](zx-zlib/index.md), [`zx-xml`](zx-xml/index.md), [`zx-serial`](zx-serial/index.md), [`zx-net`](zx-net/index.md), [`zx-x509`](zx-x509/index.md), and [`zx-tls`](zx-tls/index.md).

### Cross-Package Architecture Ideas

| Architecture | Package Roles | Key Practice |
| --- | --- | --- |
| **Webhook HMAC Verifier** (`zx-http` + `zx-crypto` + `zx-core` + `zx-dns`) | `zx-http` parses requests and `X-Signature-256`; `zx-crypto` computes `hmacSha256Hex` and checks with `ctEqual` | Reuses `zx-core` constant-time compare and `ByteBuf`; `str_free` allocated hex strings |
| **Waveform / Heatmap Tool** (`zx-matrix` + `zx-ui` + `zx-core`) | `zx-matrix` computes transforms and normalized grids; `zx-ui` renders `ARGB8888` canvases and immediate widgets | Keep numeric buffers separate from UI rendering to avoid per-frame allocations |

## 5. Global Versioning (`V<MAJOR>.<MINOR>.<PATCH>`)

Individual packages carry independent SemVer versions; the monorepo compatibility version and Git release tags use root `VERSION` (currently **`V0.1.2`**) with an uppercase `V` prefix:

- **`MAJOR`**: compatible Zynx major version (`Zynx v0.x.y` → `0`, `Zynx v1.x.y` → `1`).
- **`MINOR`**: incremented on **breaking** package changes; **does not reset** when `MAJOR` bumps alone.
- **`PATCH`**: incremented on regular updates; **resets to `0` only when `MINOR` bumps**.

## 6. Migration & Next Steps

- Upgrading from `v0.6.0` to `v0.7.0` (including `.zp` repacking) → [Migrating from `v0.6.0` to `v0.7.0`](../reference/v06-to-v07-migration.md)
- Historical `v0.5.0` extractions → [Migrating from `v0.5.0` to `v0.6.0`](../reference/v05-to-v06-migration.md)
- Container & multi-module spec → [Offline `.zp` Packaging & Usage Guide](guide.md)
