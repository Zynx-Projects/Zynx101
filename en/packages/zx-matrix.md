# `zx-matrix` (0.2.0): Complex Numbers & Dense Matrices

[Overview](index.md) | [中文](../../zh-CN/packages/zx-matrix.md)

`zx-matrix` extracts `Complex` and `Matrix` from `std/math.zx` and expands them in `0.2.0` into a pure-Zynx dense matrix library covering factories, slicing/concatenation, broadcasting, reductions, norms, and linear-algebra decompositions. Plotting (`zx-plot`) and dynamic script execution are intentionally out of scope.

## Implicit `std/` Dependencies

- `std/math` (scalar helpers and FDLIBM transcendentals)
- `std/mem`, `std/result`

## Layout & Compatibility

- Retains row-major IEEE-754 `f64` (`float`) storage for `0.1.0` `rawData()` compatibility and cache-friendly 4-row unrolled `i-k-j` matrix multiplication.
- `Complex` and `Matrix` have been removed from `std/math.zx`; qualifying consumer types as **`zx_matrix::Matrix`** and **`zx_matrix::Complex`** is recommended (`Zynx >= 0.6.0-beta.1`).
- Relative singularity threshold: `MATRIX_SINGULAR_EPS = 1e-12` (pivots with `|pivot| <= MATRIX_SINGULAR_EPS * maxAbs` are treated as singular).

## Public API Summary

| Group | Key Symbols | Notes |
| --- | --- | --- |
| Complex | `Complex`, `complexNew`/`complexAdd`/`complexSub`/`complexMul`/`complexDiv`/`complexConj`/`complexAbsSq`/`complexAbs` | Plain value struct with zero hidden heap allocation |
| Factories | `zeros`/`ones`/`eye`/`diag`/`linspace`/`arange`/`tryFromRows`/`fromRows` | Dense RAII `Matrix` constructors and row-literal parsing |
| Shape & concat | `reshapeInto`/`sliceInto`/`hcatInto`/`vcatInto`/`swapRows` | Explicit destination buffers |
| Element-wise / broadcast / ops | Element-wise, broadcast, `crossInto`/`outerInto`, `transposeInto`/`matMulInto` | Allocation-free `*Into` contracts |
| Reductions & norms | `sum`/`sumInto`, `mean`/`meanInto`, `norm` (Frobenius), `trace` | Scalar or axis-based reductions |
| Linear algebra | `det`, `solveInto`, `invInto`, `luInto`, `qrInto`, `cholInto` | Uses `MATRIX_SINGULAR_EPS` |

## Example

```zynx
// no-compile
import "zx-matrix" as zx_matrix;
import "std/console";

fn main() => int {
    *zx_matrix::Matrix a = zx_matrix::fromRows("2 1; 1 3");
    *zx_matrix::Matrix b = zx_matrix::fromRows("1; 2");
    *zx_matrix::Matrix x = zx_matrix::zeros(2, 1);
    defer delete a;
    defer delete b;
    defer delete x;
    if !zx_matrix::solveInto(a, b, x) {
        return 1;
    }
    printf("det=%.1f x0=%.3f\n", zx_matrix::det(a), x.get(0, 0));
    return 0;
}
```

- Scalar math and FDLIBM accuracy remain documented in [Chapter 17](../17-math-complex-and-matrix.md).
