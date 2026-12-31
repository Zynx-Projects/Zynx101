# Official Packages Overview (Zynx-Packages)

> **In one sentence**: Five official deterministic `.zp` library packages targeting **`Zynx >= 0.6.0` (stable)**, covering cryptography, complex/dense matrices, HTTP/1.1, cross-platform UI, and a starter template. · **Stdlib baseline**: `std/` = **29 `.zx` modules / 8,022 lines** · **Global version**: `V0.1.0`

Zynx keeps its core standard library compact (29 `.zx` modules / 8,022 lines) and ships cryptography, dense linear algebra, HTTP/1.1, and cross-platform UI as standalone official packages in [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages), packaged by the bundled `zxpkg` tool into deterministic, cross-platform, source-only `.zp` (`ZPX1` + `ZXA1`) archives.

## 1. Decision Guide: Core `std/` vs Official `.zp` Packages

When starting a new project, decide whether a capability belongs in the core standard library or an opt-in official package:

```mermaid
flowchart TD
    Start["What capability do you need?"] --> Q1{"Crypto hashes / HMAC / KDF / AEAD?"}
    Q1 -- "Yes" --> Crypto["zx-crypto (0.1.0)"]
    Q1 -- "OS entropy or PRNG only" --> StdRand["std/math/entropy and std/math/rand"]
    Q1 -- "No" --> Q2{"Complex numbers or dense matrices / LA?"}
    Q2 -- "Yes" --> Matrix["zx-matrix (0.2.0)"]
    Q2 -- "Scalar math functions only" --> StdMath["std/math/math"]
    Q2 -- "No" --> Q3{"HTTP/1.1 codecs / client / server?"}
    Q3 -- "Yes" --> Http["zx-http (0.1.0)"]
    Q3 -- "Raw TCP/UDP sockets only" --> StdNet["std/net/net"]
    Q3 -- "No" --> Q4{"Desktop GUI window / widgets / canvas?"}
    Q4 -- "Yes" --> Ui["zx-ui + zx-ui-advanced (0.1.0)"]
    Q4 -- "Terminal CLI output only" --> StdCon["std/io/console"]
    Q4 -- "Learn .zp packaging & import" --> Example["zx-example (0.1.0)"]
```

| Domain | Core `std/` Provides | Official `.zp` Package Adds |
| --- | --- | --- |
| Math & numerics | `std/math/math`: scalar functions, constants, float helpers | `zx-matrix`: `Complex` and IEEE-754 `f64` dense RAII `Matrix`, factorizations, solvers |
| Networking | `std/net/net`: blocking TCP/UDP sockets and primitives | `zx-http`: HTTP/1.1 codecs, `chunked`, anti-smuggling guards, client, single-thread server |
| Randomness & security | `std/math/entropy` / `std/math/rand`: OS entropy and non-crypto PRNG | `zx-crypto`: SHA-256/512, HMAC, HKDF, PBKDF2, ChaCha20-Poly1305, strict codecs |
| User interface | `std/io/console`: stdin/stdout and unified `printf` | `zx-ui` / `zx-ui-advanced`: retained/immediate UI, Flex layout, `ARGB8888` rasterizer, backends |

## 2. All 5 Official Packages

| Package | Version | Scope & Capabilities | Implicit `std/` Deps | Layout | Docs |
| --- | :---: | --- | --- | --- | --- |
| `zx-example` | `0.1.0` | Minimal `.zp` packaging and import verification template (`greeting` / `hello` / `helloTo`) | `std/io/console` | Single-file | [Overview](zx-example/index.md) · [Basics](zx-example/basics.md) · [Advanced](zx-example/advanced.md) |
| `zx-crypto` | `0.1.0` | SHA-256/512, HMAC, HKDF, PBKDF2, ChaCha20-Poly1305 AEAD, strict Hex/Base64/Base64URL, CSPRNG, constant-time compare & zeroization | `std/math/entropy`, `std/core/mem`, `std/core/result`, `std/sync/sync` | Single-file | [Overview](zx-crypto/index.md) · [Basics](zx-crypto/basics.md) · [Advanced](zx-crypto/advanced.md) |
| `zx-matrix` | `0.2.0` | `Complex` and IEEE-754 `f64` dense RAII `Matrix` (factories, broadcasting, reductions, norms, `det`/`solveInto`/`invInto`/`luInto`/`qrInto`/`cholInto`) | `std/math/math`, `std/core/mem`, `std/core/result` | Single-file | [Overview](zx-matrix/index.md) · [Basics](zx-matrix/basics.md) · [Advanced](zx-matrix/advanced.md) |
| `zx-http` | `0.1.0` | Plaintext HTTP/1.1 codecs (incl. `chunked`), anti-CRLF/smuggling guards, `HttpHeaders`, blocking IPv4 client & single-threaded `HttpServer` | `std/core/mem`, `std/net/net`, `std/core/result` | Single-file | [Overview](zx-http/index.md) · [Basics](zx-http/basics.md) · [Advanced](zx-http/advanced.md) |
| `zx-ui` | `0.1.0` | Cross-platform UI: retained `UiContext` + immediate `ImContext`, `UiApp`, Flex layout, `DisplayList`, `ARGB8888` software rasterizer, 5×7 ASCII font, Win32 / Wayland+X11 / AppKit backends | `std/sys/ffi`, `std/math/math`, `std/core/mem`, `std/sys/os`, `std/core/result` | Multi-module `ZXA1` | [Overview](zx-ui/index.md) · [Basics](zx-ui/basics.md) · [Advanced](zx-ui/advanced.md) |

> **Notes**: Every official package shares the same **Overview & API / Basics / Advanced** three-page layout. `zx-crypto` is a pure-Zynx reference implementation (not independently audited); `zx-http` is plaintext IPv4 only (no TLS/DNS); `zx-ui` native windowing is verified on Windows, while Linux/macOS await hardware runs.

## 3. Your First 3 Minutes with Any Official Package

Using the minimal `zx-example` (`0.1.0`) package, walk through fetch, verify, load, and run.

### Step 1: Obtain `.zp` and `SHA256SUMS`

Download `<name>-<version>.zp` and `SHA256SUMS` (or inspect `index.json`) from [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) Releases, or build locally from the repo root:

```powershell
# PowerShell (in Zynx-Packages root)
pwsh -NoProfile -File scripts/build.ps1 -Package zx-example
Get-FileHash dist/zx-example-0.1.0.zp -Algorithm SHA256
```

```bash
# Bash (Linux / macOS)
bash scripts/build.sh --package zx-example
sha256sum dist/zx-example-0.1.0.zp
```

> `ZPX1` headers record the packing compiler version `comp_ver`. Re-packing locally with a different `zxpkg` minor version changes the outer SHA-256, so always pass the 64-hex SHA-256 that **matches the exact `.zp` file** you are importing.

### Step 2: Choose an Import Path

**Option A: Verify & Unpack with `zxpkg import` (Recommended for Projects)**

```text
zxpkg import dist/zx-example-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>
zxpkg verify --dir my_app
zxpkg list --dir my_app
```

`zxpkg` atomically unpacks into `my_app/deps/zx-example/` and updates `my_app/zynx.zm` plus TOML `my_app/zynx.lock` (`lock_version = 2`):

```text
zxpkg: imported zx-example 0.1.0 -> deps/zx-example (sha256 <hash>)
zxpkg: verified 1 package(s) in my_app/zynx.lock
zx-example 0.1.0 local deps/zx-example ok
```

**Option B: Direct In-Memory Loading with `zynxc -L` (Fast Iteration)**

The compiler looks up **`<spec>.zp`**, so drop the version suffix by copying or renaming `zx-example-0.1.0.zp` to `libs/zx-example.zp`. Both single-file packages and multi-module `ZXA1` archives (like `zx-ui`) are parsed directly in memory with zero unpacking:

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

### Step 3: Write and Run Your First Consumer

Packages with `-` in their name should be imported with an `as` alias (such as `zx_example`) for qualified calls. Save as `my_app/src/main.zx`:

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

Compile and run:

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
./my_app/app
```

Expected output:

```text
Hello, Zynx!
Hello, Zynx!
Hello, Zynx!
```

**Try it**: Change `zx_example::helloTo("Zynx")` to `zx_example::helloTo("Package")`, or drop the `zx_example::` prefix on `greeting()` to see how unqualified lookup behaves when no names collide.

## 4. Recommended Learning Order & Cross-Package Architectures

Follow this order so each page adds one new engineering pattern on top of the last:

1. [`zx-example`](zx-example/index.md) ([Basics](zx-example/basics.md) · [Advanced](zx-example/advanced.md)) — `.zp` packing, dual hashes, `zxpkg import`, regression tests, and multi-module layout.
2. [`zx-crypto`](zx-crypto/index.md) ([Basics](zx-crypto/basics.md) · [Advanced](zx-crypto/advanced.md)) — hashes/encodings/HMAC, `Result<T, CryptoError>`, KDF chain, and AEAD envelope encryption.
3. [`zx-matrix`](zx-matrix/index.md) ([Basics](zx-matrix/basics.md) · [Advanced](zx-matrix/advanced.md)) — `Complex`, factories, broadcasting/reductions, LU/QR/Cholesky, and OLS linear regression.
4. [`zx-http`](zx-http/index.md) ([Basics](zx-http/basics.md) · [Advanced](zx-http/advanced.md)) — strict HTTP/1.1 codecs, anti-CRLF/smuggling guards, and multi-threaded loopback REST server.
5. [`zx-ui`](zx-ui/index.md) ([Basics](zx-ui/basics.md) · [Advanced](zx-ui/advanced.md)) — 12-module `ZXA1` retained/immediate dual-mode UI, custom canvas, and native backends.

### Cross-Package Architecture Ideas

| Architecture | Package Roles | Key Practice |
| --- | --- | --- |
| **Webhook HMAC Verifier** (`zx-http` + `zx-crypto`) | `zx-http` parses HTTP/1.1 requests and `X-Signature-256`; `zx-crypto` computes `hmacSha256Hex` over the raw body and checks via `ctEqual` | Enforce header anti-CRLF and body size guards first; `str_free` allocated hex strings; loopback-test valid and tampered payloads on `127.0.0.1` |
| **Waveform / Heatmap Tool** (`zx-matrix` + `zx-ui` / `zx-ui-advanced`) | `zx-matrix` computes transforms and normalized grids; `zx-ui-advanced` paints `ARGB8888` pixels onto a custom canvas driven by immediate-mode sliders | Separate data buffers from rendering: expose read-only slices to the UI and avoid re-allocating matrices per frame |

## 5. Global Versioning (`V<MAJOR>.<MINOR>.<PATCH>`)

Individual packages carry independent SemVer versions; the monorepo compatibility version and Git release tags use root `VERSION` (currently **`V0.1.0`**) with an uppercase `V` prefix:

- **`MAJOR`**: compatible Zynx major version (`Zynx v0.x.y` → `0`, `Zynx v1.x.y` → `1`).
- **`MINOR`**: incremented on **breaking** package changes; **does not reset** when `MAJOR` bumps alone.
- **`PATCH`**: incremented on regular updates; **resets to `0` only when `MINOR` bumps**.

| Change | Example | Valid? |
| --- | --- | :---: |
| Regular update | `V0.0.0` → `V0.0.1` | Valid |
| Breaking update | `V0.0.5` → `V0.1.0` | Valid |
| Zynx major bump only | `V0.1.3` → `V1.1.3` | Valid |
| Zynx major bump + breaking change | `V0.1.3` → `V1.2.0` | Valid |
| Resetting `MINOR` on `MAJOR` bump | `V0.1.3` → `V1.0.0` | Invalid |
| Non-zero `PATCH` after `MINOR` bump | `V0.1.3` → `V0.2.1` | Invalid |
| Lowercase `v` / prerelease / leading zero | `v0.0.0` / `V0.0.0-rc.1` / `V0.01.0` | Invalid |

## 6. Items Extracted from `v0.5.0` & Next Steps

Cryptography (formerly `std/crypto.zx`), complex/matrix types (formerly `std/math/math.zx`), and HTTP request-line helpers (formerly `std/net/net.zx`) moved into the official packages above; see [Migrating from `v0.5.0` to `v0.6.0`](../reference/v05-to-v06-migration.md) for the exact replacement table.

- **First hands-on tutorial**: Author, pack, verify, and test your first `.zp` → [`zx-example` Tutorial](zx-example/index.md)
- **Container & multi-module guide**: `ZPX1` + `ZXA1` spec and `zx-hello-multi` walkthrough → [Offline `.zp` Packaging & Usage Guide](guide.md)
