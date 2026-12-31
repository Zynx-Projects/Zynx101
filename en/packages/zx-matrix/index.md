# `zx-matrix` (`0.2.1`): Overview & API Reference

> **Package metadata**: Version `0.2.1` · Requires **`Zynx >= 0.6.0`** (verified on `v0.8.0-alpha.1`) · Layout: single-file `.zp` · Implicit `std/` deps: `std/math/math`, `std/core/mem`, `std/core/result`

`zx-matrix` provides double-precision `Complex` numbers and row-major IEEE-754 `f64` dense RAII `Matrix` storage (scalar math helpers and transcendentals stay in `std/math/math`; see [14 Collections, JSON & Scalar Math](../../tour/14-collections-json-and-math.md)). Plotting and dynamic script evaluation are out of scope.

## Key Conventions & Diagnostic Boundaries

- **Explicit qualification**: Always qualify types as `zx_matrix::Matrix` and `zx_matrix::Complex` to keep call sites unambiguous.
- **Unqualified named-argument boundary (`E0100`)**: In `zynxc 0.8.0-alpha.1`, calls with named arguments (`linspace(..., count: 5)`, `sumInto(..., axis: 0)`, `meanInto(..., axis: 1)`) must be called unqualified (e.g., `linspace(0.0, 1.0, count: 5)`). Adding a module prefix (such as `zx_matrix::linspace(..., count: 5)`) triggers syntax error `E0100` (see [Errors & Stdlib Reference](../../reference/errors-and-stdlib.md)).
- **Singularity threshold `MATRIX_SINGULAR_EPS`**: Defaults to `1e-12`, scaled by `maxAbs` (`absFloat(pivot) <= 1e-12 * maxAbs`). Singular or zero matrices return `det() == 0.0` and `false` from `solveInto` / `invInto` / `cholInto`.

## Prerequisites and Two Import Paths

- `Zynx >= 0.6.0` toolchain installed (`zynxc` and `std/`).
- `zx-matrix-0.2.1.zp` (or local `zx-matrix.zp` inside your package directory).

**Option 1: `zxpkg import`** (verifies SHA-256; recommended for applications):

```text
zxpkg import zx-matrix-0.2.1.zp --dir my_app --sha256 <64-hex-sha256>
```

**Option 2: `zynxc -L <pkg-dir>`** (recommended for local experiments and testing):

```text
zynxc build main.zx --std-dir <std-dir> -L <dir-containing-zx-matrix.zp> -o app.exe
```

For container format details (`ZPX1` + `ZXA1`) and lockfiles, see [Offline `.zp` Packaging & Usage Guide](../guide.md).

## Full API Overview

| Area | API |
| --- | --- |
| **Constant** | `MATRIX_SINGULAR_EPS` (`1e-12`) |
| **`Complex`** | `complexNew`, `complexAdd`, `complexSub`, `complexMul`, `complexDiv`, `complexConj`, `complexAbsSq`, `complexAbs` |
| **Constructors & factories** | `Matrix(r, c)`, `zeros`, `ones`, `eye`, `diag`, `linspace(a, b, count:)`, `arange(start, step, stop)`, `fromRows`, `tryFromRows` |
| **Inspection** | `rows`, `cols`, `isSquare`, `get`, `set`, `fill`, `setIdentity`, `swapRows`, `copyFrom`, `approxEqual`, `rawData` |
| **Shape & concat** | `reshapeInto`, `sliceInto`, `hcatInto`, `vcatInto`, `transposeFrom`, `transposeInto` |
| **Element-wise & broadcast** | `scale`, `addScalar`, `addInPlace`, `subInPlace`, `hadamardInPlace`, `elemDivInPlace`, `elemPowIntInPlace`, `elemSqrtInPlace`, `addRowVecInPlace`, `addColVecInPlace` |
| **Reductions, norms, vectors** | `sum`/`sumAll`/`sumAxisInto`/`sumInto(..., axis:)`, `mean`/`meanAll`/`meanAxisInto`/`meanInto(..., axis:)`, `minVal`, `maxVal`, `norm`/`frobeniusNorm`, `norm1`, `normInf`, `dot`, `crossInto`, `outerInto` |
| **Multiply, solve, factor** | `mulInto`/`matMulInto`, `trace`, `det`, `luInto`, `qrInto`, `cholInto`, `solveInto`, `inverseInto`/`invInto` |

## Reading Roadmap

| Page | Coverage | Best for |
| --- | --- | --- |
| **1. [`basics.md`](basics.md)** | Steps 1–3: `Complex` ops, constructors & `tryFromRows`, shape/slice/concat, element-wise & zero-safe division, broadcasting, axis reductions, norms, vector ops, basic pitfalls, and beginner exercise | First steps with `zx-matrix` |
| **2. [`advanced.md`](advanced.md)** | Step 4 & Capstone: `det`/`solveInto`/`invInto`/LU/QR/Cholesky, singular & zero matrices, OLS Linear Regression, ownership & aliasing pitfalls, 4-row unrolled `i-k-j` `mulInto` internals, intermediate & challenge exercises | Linear solvers, factorizations, and performance |

- Related docs: [Official Packages Overview](../index.md) · [Offline `.zp` Packaging & Usage Guide](../guide.md) · [Migrating from `v0.5.0` to `v0.6.0`](../../reference/v05-to-v06-migration.md)
- Start here: [Basics Tutorial (`basics.md`)](basics.md)
