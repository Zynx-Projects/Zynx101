# Official Packages Overview (Zynx-Packages)

> **In one sentence**: Five official deterministic `.zp` library packages targeting **`Zynx >= 0.6.0` (stable)**, covering cryptography, complex/dense matrices, HTTP/1.1, cross-platform UI, and a minimal template. · **Stdlib baseline**: `std/` = **29 `.zx` modules / 8,022 lines**

Zynx keeps its core standard library compact (29 `.zx` modules / 8,022 lines) and ships cryptography, dense linear algebra, HTTP/1.1, and cross-platform UI as standalone official packages in [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages), distributed as deterministic cross-platform `.zp` (`ZPX1` + `ZXA1`) archives via `zxpkg`.

## 1. All 5 Official Packages

| Package | Version | Scope & Capabilities | Implicit `std/` Deps | Layout |
| --- | :---: | --- | --- | --- |
| [`zx-crypto`](zx-crypto.md) | `0.1.0` | SHA-256/512, HMAC, HKDF, PBKDF2, ChaCha20-Poly1305 AEAD, strict Hex/Base64/Base64URL, CSPRNG, constant-time compare & zeroization (un-audited) | `std/entropy`, `std/mem`, `std/result`, `std/sync` | Single-file |
| [`zx-matrix`](zx-matrix.md) | `0.2.0` | `Complex` and IEEE-754 `f64` dense RAII `Matrix` (factories, broadcasting, reductions, norms, `det`/`solveInto`/`invInto`/`luInto`/`qrInto`/`cholInto`) | `std/math`, `std/mem`, `std/result` | Single-file |
| [`zx-http`](zx-http.md) | `0.1.0` | Plaintext HTTP/1.1 codecs (incl. `chunked`), anti-CRLF/smuggling guards, `HttpHeaders`, blocking IPv4 client & single-threaded `HttpServer` | `std/mem`, `std/net`, `std/result` | Single-file |
| [`zx-ui`](zx-ui.md) | `0.1.0` | Cross-platform general-purpose UI: retained `UiContext` + immediate `ImContext`, `UiApp`, Flex layout, `DisplayList`, pure-Zynx `ARGB8888` rasterizer, 5×7 ASCII font atlas, Win32 / Wayland+X11 / AppKit backends | `std/ffi`, `std/math`, `std/mem`, `std/os`, `std/result` | Multi-module `ZXA1` |
| [`zx-example`](zx-example.md) | `0.1.0` | Minimal `.zp` packaging and import verification template (`greeting` / `hello` / `helloTo`) | `std/console` | Single-file |

## 2. Quick Import Commands

After downloading `<name>-<version>.zp` and `SHA256SUMS` (or checking `index.json`) from Releases or building locally:

### Option A: Verify & Import with `zxpkg` (Recommended)

```text
zxpkg import zx-example-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>
zxpkg verify --dir my_app
zxpkg list --dir my_app
```

### Option B: Load Directly into Memory with `zynxc -L`

The compiler looks up `<spec>.zp` (drop the version suffix, e.g. `zx-ui.zp`). Multi-module `ZXA1` archives are parsed directly in memory without unpacking:

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Packages containing `-` in their name should be imported with an alias:

```zynx
// no-compile: requires importing the corresponding official .zp package
import "zx-example" as zx_example;
```

## 3. Global Versioning (`V<MAJOR>.<MINOR>.<PATCH>`)

Individual packages carry independent SemVer numbers; the monorepo compatibility version and Git release tags use `VERSION` (currently `V0.1.0`) with an uppercase `V` prefix:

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

## 4. Items Extracted from `v0.5.0`

Crypto, matrix, and HTTP helper APIs removed from `std/` in `v0.6.0` live in the official packages above; see [Migrating from `v0.5.0` to `v0.6.0`](../reference/v05-to-v06-migration.md) for the exact replacement table.

## Next Step

- Learn `ZPX1` + `ZXA1` packaging and `manifest.zm` rules → [Offline `.zp` Packaging & Usage Guide](guide.md)
- Jump to a package page: [`zx-crypto`](zx-crypto.md) · [`zx-matrix`](zx-matrix.md) · [`zx-http`](zx-http.md) · [`zx-ui`](zx-ui.md) · [`zx-example`](zx-example.md)
