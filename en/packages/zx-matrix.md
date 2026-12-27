# `zx-matrix` (`0.2.0`)

> **Package metadata**: Version `0.2.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: single-file `.zp` · Implicit `std/` deps: `std/math`, `std/mem`, `std/result`

`Complex` numbers and row-major IEEE-754 `f64` dense RAII `Matrix` library (migrated and expanded from the former `Complex`/`Matrix` types in `std/math.zx`; scalar math remains in `std/math`). Plotting and dynamic script evaluation are out of scope.

Qualify types explicitly as **`zx_matrix::Matrix`** and **`zx_matrix::Complex`** for unambiguous code.

## 1. Importing

```text
zxpkg import zx-matrix-0.2.0.zp --dir my_app --sha256 <64-hex-sha256>
```

```zynx
// no-compile: requires importing zx-matrix (0.2.0)
import "zx-matrix" as zx_matrix;
```

## 2. Threshold Constant and `Complex`

- **`MATRIX_SINGULAR_EPS` (`1e-12`)**: relative pivot threshold; pivots with `math::absFloat(pivot) <= MATRIX_SINGULAR_EPS * maxAbs` are treated as singular / numerically zero.
- **`Complex`**: `complexNew(re, im)`, `complexAdd`, `complexSub`, `complexMul`, `complexDiv`, `complexConj`, `complexAbsSq`, `complexAbs`.

## 3. `Matrix` API Summary

| Area | API | Notes |
| --- | --- | --- |
| **Factories** | `Matrix(rows, cols)`, `zeros`, `ones`, `eye`, `diag`, `linspace(a, b, count: n)`, `arange(start, step, stop)`, `fromRows`, `tryFromRows` | Factories return heap `*zx_matrix::Matrix` (free with `delete`); `tryFromRows` rejects jagged rows and unclosed brackets |
| **Shape & concat** | `reshapeInto`, `sliceInto`, `hcatInto`, `vcatInto`, `transposeFrom` / `transposeInto`, `swapRows` | `*Into` methods reject invalid output aliasing |
| **Element-wise & broadcast** | `elemSqrtInPlace`, `elemPowIntInPlace`, `hadamardInPlace`, `elemDivInPlace`, `addScalar`, `addRowVecInPlace`, `addColVecInPlace` | `elemDivInPlace` returns `false` without mutating on division by zero |
| **Reductions, norms, vectors** | `sum` / `sumInto(..., axis: 0\|1)`, `mean` / `meanInto(..., axis: 0\|1)`, `minVal`, `maxVal`, `norm` / `frobeniusNorm`, `norm1`, `normInf`, `dot`, `crossInto`, `outerInto` | Supports named arguments `axis:` and `count:` |
| **Multiplication** | `mulInto(&a, &b)`, `matMulInto(a, b, out)` | 4-row unrolled `i-k-j` row-major kernel keeping `0.1.0` `rawData()` layout |
| **Decompositions & solve** | `trace`, `det`, `luInto(l, u, p)`, `qrInto(q, r)`, `cholInto(l)`, `solveInto(b, x)`, `invInto` / `inverseInto` | Pivoted LU (`P*A == L*U`), Householder QR (`Q*R == M`), SPD Cholesky (`A == L*L^T`); rejects singular, zero, and aliased outputs |

## 4. Minimal Usage Example

```zynx
// no-compile: requires official package zx-matrix (0.2.0)
import "std/console";
import "std/result";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    zx_matrix::Complex z = zx_matrix::complexNew(3.0, 4.0);
    printf("|z|={}\n", zx_matrix::complexAbs(z)); // 5.0

    *zx_matrix::Matrix a = zx_matrix::fromRows("[0, 2, 1; 1, -2, -3; -1, 1, 2]");
    *zx_matrix::Matrix rhs = zx_matrix::fromRows("[7, -2; -12, 4; 7, -3]");
    *zx_matrix::Matrix x = zx_matrix::zeros(3, 2);
    *zx_matrix::Matrix l = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix u = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix p = zx_matrix::zeros(3, 3);
    defer freeMat(a);
    defer freeMat(rhs);
    defer freeMat(x);
    defer freeMat(l);
    defer freeMat(u);
    defer freeMat(p);

    if zx_matrix::solveInto(a, rhs, x) && a.luInto(l, u, p) {
        printf("det={} x00={}\n", zx_matrix::det(a), x.get(0, 0)); // det=1.0 x00=1.0
        return 0;
    }
    return 1;
}
```
