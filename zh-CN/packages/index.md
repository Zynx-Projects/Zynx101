# 官方库总览（`Zynx-Packages`）

[中文](index.md) | [English](../../en/packages/index.md)

> **预览版说明（`v0.6.0-beta.1` + `main` 预演）**：本专属菜单介绍从 `std/` 拆出及独立维护的官方离线 `.zp` 包。各包目前处于快速迭代期，正式版发布前部分 API 或包结构仍可能调整。

为了保持编译器外置 `std/` 精简（现已缩减为 **29 个 `.zx` 模块、7,452 行**），领域库统一迁至独立官方包仓库（离线 `.zp` 包形式分发），仅依赖工具链隐式提供的 `std/*` 原语，不打包任何平台二进制。

## 官方包一览

| 包名 | 版本 | 定位 | 隐式 `std/` 依赖 | 来源 / 状态 |
| --- | --- | --- | --- | --- |
| [`zx-crypto`](zx-crypto.md) | `0.1.0` | 纯 Zynx Tier 1 密码学套件（SHA-256/512、HMAC、HKDF、PBKDF2、ChaCha20-Poly1305、Hex/Base64/Base64URL、CSPRNG） | `std/entropy`, `std/mem`, `std/result`, `std/sync` | 迁自 `std/crypto.zx`；**未经独立第三方安全审计** |
| [`zx-matrix`](zx-matrix.md) | `0.2.0` | `Complex` 与 IEEE-754 `f64` 稠密 RAII `Matrix`（工厂、变形、广播、归约、范数、`luInto`/`qrInto`/`cholInto`/`solveInto`/`invInto`） | `std/math`, `std/mem`, `std/result` | 迁自 `std/math.zx`（`Complex`/`Matrix`）并大幅扩展 |
| [`zx-http`](zx-http.md) | `0.1.0` | 明文 HTTP/1.1 编解码（含 `chunked`）、`HttpHeaders`、阻塞式 IPv4 客户端与单线程 `HttpServer` | `std/mem`, `std/net`, `std/result` | 取代已移除的 `std/net::HttpRequestLine`；不含 TLS/DNS/IPv6 |
| [`zx-example`](zx-example.md) | `0.1.0` | 最小示例库包（`greeting`/`hello`/`helloTo`），用于校验 `.zp` 打包与导入链路 | `std/console` | 示例模板 |

## 快速导入体验

在消费者项目中导入已构建的 `.zp` 包（完整构建与校验见[离线 `.zp` 使用指南](guide.md)）：

```text
# 1. 通过 zxpkg 校验 SHA-256 并写入 deps/<name>/ 与 zynx.lock (lock_version = 2)
zxpkg import dist/zx-matrix-0.2.0.zp --dir <project> --sha256 <sha256>
zxpkg verify --dir <project>
zxpkg list --dir <project>

# 2. 或通过 zynxc -L <dir> 直接按 <spec>.zp 加载（包名含 '-' 时使用 as 别名）
zynxc build --std-dir <std> -L <lib-dir> main.zx -o app
```

在源码中使用包别名导入（使用 `zx_matrix::Matrix` / `zx_matrix::Complex` 等限定类型需 `Zynx >= 0.6.0-beta.1`）：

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

## 菜单导览

- [`zx-crypto` 0.1.0](zx-crypto.md)：哈希、MAC、KDF、AEAD、编码与安全边界
- [`zx-matrix` 0.2.0](zx-matrix.md)：复数、稠密矩阵、线性代数分解与性能布局
- [`zx-http` 0.1.0](zx-http.md)：HTTP/1.1 编解码、客户端、单线程服务端与安全边界
- [`zx-example` 0.1.0](zx-example.md)：最小官方包模板
- [离线 `.zp` 使用指南](guide.md)：`ZPX1`/`ZXA1` 结构、确定性重打包、`zxpkg` 与 Windows 构建提示
