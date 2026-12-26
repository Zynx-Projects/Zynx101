# Official Packages Overview (`Zynx-Packages`)

[中文](../../zh-CN/packages/index.md) | [English](index.md)

> **Preview Notice (`v0.6.0-beta.1` + `main` preview)**: This dedicated menu documents the official standalone offline `.zp` packages extracted from `std/` and maintained separately. These packages are iterating quickly; some APIs and layouts may change before the stable release.

To keep the external `std/` directory lean (now **29 `.zx` modules / 7,452 lines**), domain libraries live in standalone official `.zp` packages that rely only on toolchain-implicit `std/*` modules and ship zero native binaries.

## Package Matrix

| Package | Version | Focus | Implicit `std/` Deps | Origin / Status |
| --- | --- | --- | --- | --- |
| [`zx-crypto`](zx-crypto.md) | `0.1.0` | Pure-Zynx Tier 1 cryptography suite (SHA-256/512, HMAC, HKDF, PBKDF2, ChaCha20-Poly1305, Hex/Base64/Base64URL, CSPRNG) | `std/entropy`, `std/mem`, `std/result`, `std/sync` | Extracted from `std/crypto.zx`; **not independently security-audited** |
| [`zx-matrix`](zx-matrix.md) | `0.2.0` | `Complex` and IEEE-754 `f64` dense RAII `Matrix` (factories, slicing/concat, broadcasting, reductions, norms, `luInto`/`qrInto`/`cholInto`/`solveInto`/`invInto`) | `std/math`, `std/mem`, `std/result` | Extracted from `std/math.zx` (`Complex`/`Matrix`) and expanded |
| [`zx-http`](zx-http.md) | `0.1.0` | Plaintext HTTP/1.1 codec (incl. `chunked`), `HttpHeaders`, blocking IPv4 client, and single-threaded `HttpServer` | `std/mem`, `std/net`, `std/result` | Replaces removed `std/net::HttpRequestLine`; no TLS/DNS/IPv6 |
| [`zx-example`](zx-example.md) | `0.1.0` | Minimal sample library (`greeting`/`hello`/`helloTo`) for validating `.zp` pack/import flows | `std/console` | Starter template |

## Quick Import

Import a built `.zp` package into a consumer project (see the [Offline `.zp` Guide](guide.md) for packing and verification):

```text
# 1. Verify SHA-256 and record in deps/<name>/ + zynx.lock (lock_version = 2)
zxpkg import dist/zx-matrix-0.2.0.zp --dir <project> --sha256 <sha256>
zxpkg verify --dir <project>
zxpkg list --dir <project>

# 2. Or load directly via zynxc -L <dir> as <spec>.zp (alias packages containing '-')
zynxc build --std-dir <std> -L <lib-dir> main.zx -o app
```

Import with an alias (qualified types such as `zx_matrix::Matrix` / `zx_matrix::Complex` require `Zynx >= 0.6.0-beta.1`):

```zynx
// no-compile
import "zx-matrix" as zx_matrix;
import "std/console";

fn main() => int {
    *zx_matrix::Matrix a = zx_matrix::eye(3);
    defer delete a;
    printf("trace=%.1f\n", zx_matrix::trace(a));
    return 0;
}
```

## Menu Guide

- [`zx-crypto` 0.1.0](zx-crypto.md): hashes, MACs, KDFs, AEAD, encodings, and security caveats
- [`zx-matrix` 0.2.0](zx-matrix.md): complex numbers, dense matrices, decompositions, and memory layout
- [`zx-http` 0.1.0](zx-http.md): HTTP/1.1 codec, client, single-threaded server, and security boundaries
- [`zx-example` 0.1.0](zx-example.md): minimal starter package template
- [Offline `.zp` Guide](guide.md): `ZPX1`/`ZXA1` structure, deterministic rebuilds, `zxpkg`, and Windows tips
