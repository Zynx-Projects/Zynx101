# `zx-matrix` (`0.2.1`): Advanced Practice

> **Prerequisites**: Complete [Basics Tutorial (`basics.md`)](basics.md) for `Complex`, factory functions, `defer freeMat` ownership, and `*Into` buffer reuse (full API list in [Overview & API Reference](index.md)).

---

## Step 4: Linear Solvers and LU / QR / Cholesky Decompositions

All solvers and factorizations enforce **`MATRIX_SINGULAR_EPS = 1e-12`** (scaled by `maxAbs`), shape checks, and strict aliasing rejection:

- **Pivoted LU (`luInto`)**: satisfies `P * A == L * U`;
- **Householder QR (`qrInto`)**: factors `m x n` into orthogonal `Q` (`m x m`, `Q^T * Q == I`) and upper trapezoidal/triangular `R` (`m x n`, `Q * R == M`);
- **Cholesky (`cholInto`)**: requires symmetric positive-definite input (`A == L * L^T`), rejecting asymmetric and indefinite matrices;
- Singular or zero matrices return `det() == 0.0` and `false` from `solveInto` / `invInto` / `cholInto`.

```zynx
// requires-pkg: zx-matrix
import "std/io/console";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    float eps = 1e-9;
    *zx_matrix::Matrix a = zx_matrix::fromRows("[0, 2, 1; 1, -2, -3; -1, 1, 2]");
    *zx_matrix::Matrix rhs = zx_matrix::fromRows("[7, -2; -12, 4; 7, -3]");
    *zx_matrix::Matrix x = zx_matrix::zeros(3, 2);
    *zx_matrix::Matrix inv = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix prod = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix eye3 = zx_matrix::eye(3);
    defer freeMat(a); defer freeMat(rhs); defer freeMat(x);
    defer freeMat(inv); defer freeMat(prod); defer freeMat(eye3);

    bool solveOk = zx_matrix::solveInto(a, rhs, x);
    zx_matrix::invInto(a, inv);
    zx_matrix::matMulInto(a, inv, prod);
    printf("det={} solveOk={} x00={} invOk={}\n", zx_matrix::det(a), solveOk, x.get(0, 0), prod.approxEqual(eye3, eps));

    // LU: P * A == L * U
    *zx_matrix::Matrix l = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix u = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix p = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix pa = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix lu = zx_matrix::zeros(3, 3);
    defer freeMat(l); defer freeMat(u); defer freeMat(p); defer freeMat(pa); defer freeMat(lu);
    a.luInto(l, u, p);
    zx_matrix::matMulInto(p, a, pa);
    zx_matrix::matMulInto(l, u, lu);
    printf("lu_ok={}\n", pa.approxEqual(lu, eps));

    // Householder QR: Q^T * Q == I and Q * R == M
    *zx_matrix::Matrix m = zx_matrix::fromRows("[1, -1, 4; 1, 4, -2; 1, 4, 2; 1, -1, 0]");
    *zx_matrix::Matrix q = zx_matrix::zeros(4, 4);
    *zx_matrix::Matrix r = zx_matrix::zeros(4, 3);
    *zx_matrix::Matrix qt = zx_matrix::zeros(4, 4);
    *zx_matrix::Matrix qtq = zx_matrix::zeros(4, 4);
    *zx_matrix::Matrix qr = zx_matrix::zeros(4, 3);
    *zx_matrix::Matrix eye4 = zx_matrix::eye(4);
    defer freeMat(m); defer freeMat(q); defer freeMat(r);
    defer freeMat(qt); defer freeMat(qtq); defer freeMat(qr); defer freeMat(eye4);
    m.qrInto(q, r);
    zx_matrix::transposeInto(q, qt);
    zx_matrix::matMulInto(qt, q, qtq);
    zx_matrix::matMulInto(q, r, qr);
    printf("qr_ortho={} qr_recon={}\n", qtq.approxEqual(eye4, eps), qr.approxEqual(m, eps));

    // Cholesky: accepts SPD, rejects asymmetric and indefinite
    *zx_matrix::Matrix spd = zx_matrix::fromRows("[4, 12, -16; 12, 37, -43; -16, -43, 98]");
    *zx_matrix::Matrix chL = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix chLt = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix chP = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix indef = zx_matrix::fromRows("[1, 2; 2, 1]");
    *zx_matrix::Matrix ch2 = zx_matrix::zeros(2, 2);
    *zx_matrix::Matrix sing = zx_matrix::fromRows("[1, 2, 3; 4, 5, 6; 5, 7, 9]");
    *zx_matrix::Matrix zero = zx_matrix::zeros(3, 3);
    defer freeMat(spd); defer freeMat(chL); defer freeMat(chLt); defer freeMat(chP);
    defer freeMat(indef); defer freeMat(ch2); defer freeMat(sing); defer freeMat(zero);
    spd.cholInto(chL);
    zx_matrix::transposeInto(chL, chLt);
    zx_matrix::matMulInto(chL, chLt, chP);
    printf("chol_ok={} rej_nonsym={} rej_indef={}\n", chP.approxEqual(spd, eps), !a.cholInto(chL), !indef.cholInto(ch2));
    printf("sing_det={} sing_solve={} zero_inv={}\n", sing.det(), sing.solveInto(eye3, chL), zero.inverseInto(chL));
    return 0;
}
```

Expected output:

```text
det=1 solveOk=true x00=1 invOk=true
lu_ok=true
qr_ortho=true qr_recon=true
chol_ok=true rej_nonsym=true rej_indef=true
sing_det=0 sing_solve=false zero_inv=false
```

---

## Capstone Mini-Project: Ordinary Least Squares Linear Regression

Fit `y = m*x + b` to the five sample points `(1, 3.1), (2, 4.9), (3, 7.2), (4, 8.8), (5, 11.0)` via the normal equations `A^T A θ = A^T y`, then print the slope, intercept, and residual Frobenius norm `||A*θ - y||_F`.

```zynx
// requires-pkg: zx-matrix
import "std/io/console";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    // Design matrix A = [x_i, 1.0], target vector y
    *zx_matrix::Matrix a = zx_matrix::fromRows("[1, 1; 2, 1; 3, 1; 4, 1; 5, 1]");
    *zx_matrix::Matrix y = zx_matrix::fromRows("[3.1; 4.9; 7.2; 8.8; 11.0]");
    *zx_matrix::Matrix at = zx_matrix::zeros(2, 5);
    *zx_matrix::Matrix ata = zx_matrix::zeros(2, 2);
    *zx_matrix::Matrix aty = zx_matrix::zeros(2, 1);
    *zx_matrix::Matrix theta = zx_matrix::zeros(2, 1);
    *zx_matrix::Matrix pred = zx_matrix::zeros(5, 1);
    defer freeMat(a); defer freeMat(y); defer freeMat(at);
    defer freeMat(ata); defer freeMat(aty); defer freeMat(theta); defer freeMat(pred);

    zx_matrix::transposeInto(a, at);
    zx_matrix::matMulInto(at, a, ata);
    zx_matrix::matMulInto(at, y, aty);

    if !zx_matrix::solveInto(ata, aty, theta) {
        printf("regression failed: singular normal matrix\n");
        return 1;
    }
    zx_matrix::matMulInto(a, theta, pred);
    pred.subInPlace(y);
    printf("slope={} intercept={} residual_norm={}\n",
        theta.get(0, 0), theta.get(1, 0), pred.frobeniusNorm());
    return 0;
}
```

Expected output:

```text
slope=1.969999 intercept=1.09 residual_norm=0.301662
```

---

## Ownership and Common Pitfalls

- **Null-safe cleanup**: Factories (`zeros`, `ones`, `eye`, `diag`, `linspace`, `arange`, `fromRows`, `tryFromRows`) return heap `*zx_matrix::Matrix`; pair them with `defer freeMat(p)` to avoid leaks on early return or deleting `null`.
- **Move-Only (`E0248`)**: Because `zx_matrix::Matrix` defines `~Matrix()`, copying or capturing it by value raises `E0248`. Pass `*zx_matrix::Matrix` pointers across functions and containers.
- **Aliasing rejection**: `reshapeInto`, `sliceInto`, `hcatInto`, `vcatInto`, `luInto`, `qrInto`, `cholInto`, `solveInto`, and `invInto` reject output matrices that alias inputs (object pointer or backing `data`).
- **Singularity threshold `MATRIX_SINGULAR_EPS = 1e-12`**: Pivots with `absFloat(pivot) <= 1e-12 * maxAbs` are treated as singular; ill-conditioned systems (`cond >= 1e12`) may lose accuracy or report failure.
- **Silent bounds**: `get(r, c)` returns `0.0` out of bounds and `set(r, c, v)` returns `false`; check the boolean during development.
- **`rawData()` lifetime**: Borrowed pointer valid only while the owning `Matrix` stays alive; indexing is unchecked.

<details>
<summary>Internals: Row-Major Storage and 4-Row Unrolled `i-k-j` `mulInto`</summary>

`Matrix` stores elements contiguously in row-major IEEE-754 `f64` order (`data[r * cols + c]`), preserving `0.1.0` `rawData()` compatibility. `mulInto` hoists 4 rows of `A` and 4 rows of `C` outside the inner `k-j` loop so each loaded `bRow[j]` is reused across 4 FMAs, followed by a scalar tail loop for the remaining `< 4` rows.

```mermaid
flowchart LR
    A["A (m x k): rows i..i+3 load a0..a3[k]"] --> K["Inner k loop"]
    B["B (k x n): contiguous bRow[j]"] --> K
    K --> C["C (m x n): reuse bv across c0..c3[j]"]
```

</details>

---

## Graded Exercises

> For the beginner exercise (`diag` and norms), see [Basics Tutorial (`basics.md`)](basics.md).

1. **Intermediate (Normal equations via Cholesky)**: In the capstone, verify `A^T A` is SPD, compute `ata.cholInto(l)`, perform forward and back substitution for `theta`, and compare with `solveInto`.
   <details><summary>Hint</summary>Solve `L * z = A^T y` top-down, then solve `L^T * theta = z` bottom-up.</details>
2. **Challenge (Quadratic regression)**: Expand the design matrix to `[x_i^2, x_i, 1.0]` (5×3), solve for `y = a*x^2 + b*x + c`, and compare the residual norm against the linear fit.
   <details><summary>Hint</summary>Resize `at` to 3×5, `ata` to 3×3, `aty` to 3×1, and `theta` to 3×1.</details>

---

Back: [Overview & API Reference](index.md) · [Basics Tutorial (`basics.md`)](basics.md) · [Official Packages Overview](../index.md) · Next: [`zx-http` (0.2.1)](../zx-http/index.md)
