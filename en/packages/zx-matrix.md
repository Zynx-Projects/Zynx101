# `zx-matrix` (`0.2.0`) Hands-On Tutorial

> **Package metadata**: Version `0.2.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: single-file `.zp` · Implicit `std/` deps: `std/math`, `std/mem`, `std/result`

`zx-matrix` provides double-precision `Complex` numbers and row-major IEEE-754 `f64` dense RAII `Matrix` storage (scalar math helpers stay in `std/math`). Plotting and dynamic script evaluation are out of scope.

**Qualify types explicitly as `zx_matrix::Matrix` and `zx_matrix::Complex`** to keep call sites unambiguous.

## Prerequisites and Two Import Paths

- `Zynx >= 0.6.0` toolchain installed (`zynxc` and `std/`).
- `zx-matrix-0.2.0.zp` (or local `zx-matrix.zp` inside your package directory).

**Option 1: `zxpkg import`** (verifies SHA-256; recommended for applications):

```text
zxpkg import zx-matrix-0.2.0.zp --dir my_app --sha256 <64-hex-sha256>
```

**Option 2: `zynxc -L <pkg-dir>`** (recommended for local experiments and testing):

```text
zynxc build main.zx --std-dir <std-dir> -L <dir-containing-zx-matrix.zp> -o app.exe
```

> **Named-argument note**: In `zynxc 0.6.0`, calls with named arguments (`linspace(..., count: 5)`, `sumInto(..., axis: 0)`, `meanInto(..., axis: 1)`) must be called unqualified (e.g., `linspace(0.0, 1.0, count: 5)`).

---

## Step 1: `Complex` Arithmetic, Conjugate, and Magnitude

`zx_matrix::Complex` is a plain value struct (`re`, `im`) supporting arithmetic, conjugate `complexConj`, squared magnitude `complexAbsSq`, and Euclidean magnitude `complexAbs`.

```zynx
// requires-pkg: zx-matrix
import "std/console";
import "zx-matrix" as zx_matrix;

fn main() => int {
    zx_matrix::Complex a = zx_matrix::complexNew(3.0, 4.0);
    zx_matrix::Complex b = zx_matrix::complexNew(1.0, 2.0);
    zx_matrix::Complex sum = zx_matrix::complexAdd(a, b);
    zx_matrix::Complex diff = zx_matrix::complexSub(a, b);
    zx_matrix::Complex prod = zx_matrix::complexMul(a, b);
    zx_matrix::Complex quot = zx_matrix::complexDiv(prod, b);
    zx_matrix::Complex conj = zx_matrix::complexConj(a);

    printf("sum=({},{}) diff=({},{})\n", sum.re, sum.im, diff.re, diff.im);
    printf("prod=({},{}) quot=({},{})\n", prod.re, prod.im, quot.re, quot.im);
    printf("conj=({},{}) absSq={} abs={}\n", conj.re, conj.im, zx_matrix::complexAbsSq(a), zx_matrix::complexAbs(a));
    return 0;
}
```

Expected output:

```text
sum=(4,6) diff=(2,2)
prod=(-5,10) quot=(3,4)
conj=(3,-4) absSq=25 abs=5
```

---

## Step 2: Constructors, Factories, and Literal Parsing

Stack-allocated `zx_matrix::Matrix(r, c)` cleans up automatically on scope exit (negative dimensions clamp to `0`). Factory functions (`zeros`, `ones`, `eye`, `diag`, `linspace`, `arange`, `fromRows`, `tryFromRows`) return heap pointers `*zx_matrix::Matrix`; release them cleanly using a null-safe `freeMat` helper with `defer`.

Prefer `tryFromRows` when parsing external literals: it rejects jagged rows (`"[1 2; 3]"`) and unclosed brackets (`"[1 2"`) with diagnostic messages.

```zynx
// requires-pkg: zx-matrix
import "std/console";
import "std/result";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    zx_matrix::Matrix clamped = zx_matrix::Matrix(-2, 3);
    printf("clamped={}x{}\n", clamped.rows(), clamped.cols());

    *zx_matrix::Matrix z = zx_matrix::zeros(2, 3);
    *zx_matrix::Matrix o = zx_matrix::ones(2, 3);
    *zx_matrix::Matrix id = zx_matrix::eye(3);
    *zx_matrix::Matrix ls = linspace(0.0, 1.0, count: 5);
    *zx_matrix::Matrix ar = zx_matrix::arange(0.0, 0.5, 2.0);
    *zx_matrix::Matrix dMat = zx_matrix::diag(ar);
    *zx_matrix::Matrix dVec = zx_matrix::diag(dMat);
    *zx_matrix::Matrix lit = zx_matrix::fromRows("[1, -2, 3; 4 5.5 6e0]");
    defer freeMat(z); defer freeMat(o); defer freeMat(id);
    defer freeMat(ls); defer freeMat(ar); defer freeMat(dMat);
    defer freeMat(dVec); defer freeMat(lit);

    printf("sumZ={} sumO={} trEye={}\n", zx_matrix::sum(z), zx_matrix::sum(o), zx_matrix::trace(id));
    printf("ls2={} ar3={} dMat33={} dVec4={}\n", ls.get(0, 2), ar.get(0, 3), dMat.get(3, 3), dVec.get(4, 0));
    printf("lit={}x{} lit01={} lit11={}\n", lit.rows(), lit.cols(), lit.get(0, 1), lit.get(1, 1));

    bool jaggedRejected = match zx_matrix::tryFromRows("[1 2; 3]") {
        Ok(m) => { delete m; false },
        Err(msg) => true,
    };
    bool unclosedRejected = match zx_matrix::tryFromRows("[1 2") {
        Ok(m) => { delete m; false },
        Err(msg) => true,
    };
    printf("jagged_rejected={} unclosed_rejected={}\n", jaggedRejected, unclosedRejected);
    return 0;
}
```

Expected output:

```text
clamped=0x3
sumZ=0 sumO=6 trEye=3
ls2=0.5 ar3=1.5 dMat33=1.5 dVec4=2
lit=2x3 lit01=-2 lit11=5.5
jagged_rejected=true unclosed_rejected=true
```

---

## Step 3: Shape, Slicing, Element-Wise, Broadcast, and Reductions

These APIs emphasize **zero hidden allocation** (`*Into` / `*InPlace`) and **atomic failure** (for example, `elemDivInPlace` checks for zero divisors before mutating). All `*Into` operations reject overlapping source/destination aliases.

```zynx
// requires-pkg: zx-matrix
import "std/console";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    *zx_matrix::Matrix a = zx_matrix::fromRows("[1, 4; 9, 16]");
    *zx_matrix::Matrix b = zx_matrix::fromRows("[2, 2; 3, 4]");
    *zx_matrix::Matrix o = zx_matrix::ones(2, 2);
    *zx_matrix::Matrix work = zx_matrix::zeros(2, 2);
    *zx_matrix::Matrix resh = zx_matrix::zeros(1, 4);
    *zx_matrix::Matrix sub = zx_matrix::zeros(1, 2);
    *zx_matrix::Matrix hc = zx_matrix::zeros(2, 4);
    *zx_matrix::Matrix vc = zx_matrix::zeros(4, 2);
    *zx_matrix::Matrix tr = zx_matrix::zeros(2, 2);
    defer freeMat(a); defer freeMat(b); defer freeMat(o); defer freeMat(work);
    defer freeMat(resh); defer freeMat(sub); defer freeMat(hc); defer freeMat(vc); defer freeMat(tr);

    // Reshape, slice, concat, transpose
    a.reshapeInto(resh);
    a.sliceInto(1, 2, 0, 2, sub);
    zx_matrix::hcatInto(a, o, hc);
    zx_matrix::vcatInto(a, o, vc);
    zx_matrix::transposeInto(a, tr);
    printf("resh03={} sub01={} hc03={} vc31={} tr01={}\n", resh.get(0, 3), sub.get(0, 1), hc.get(0, 3), vc.get(3, 1), tr.get(0, 1));

    // Element-wise ops and zero-safe division
    work.copyFrom(a);
    work.elemSqrtInPlace();
    work.hadamardInPlace(b);
    *zx_matrix::Matrix badZero = zx_matrix::fromRows("[1, 0; 2, 3]");
    defer freeMat(badZero);
    bool divZeroSafe = !work.elemDivInPlace(badZero);
    printf("had01={} div_zero_safe={}\n", work.get(1, 1), divZeroSafe);

    // Broadcasting: scalar + row vector + column vector
    *zx_matrix::Matrix rv = zx_matrix::fromRows("[10, 20]");
    *zx_matrix::Matrix cv = zx_matrix::fromRows("[1; 2]");
    defer freeMat(rv); defer freeMat(cv);
    work.copyFrom(a);
    work.addScalar(1.0);
    work.addRowVecInPlace(rv);
    work.addColVecInPlace(cv);
    printf("bc00={} bc11={}\n", work.get(0, 0), work.get(1, 1));

    // Axis reductions and norms
    *zx_matrix::Matrix colSum = zx_matrix::zeros(1, 2);
    *zx_matrix::Matrix rowMean = zx_matrix::zeros(2, 1);
    defer freeMat(colSum); defer freeMat(rowMean);
    sumInto(a, colSum, axis: 0);
    meanInto(a, rowMean, axis: 1);
    printf("colSum0={} rowMean1={} n1={} nInf={} fNorm={}\n",
        colSum.get(0, 0), rowMean.get(1, 0), a.norm1(), a.normInf(), a.frobeniusNorm());

    // Vector dot, cross, and outer product
    *zx_matrix::Matrix u = zx_matrix::fromRows("[1, 2, 3]");
    *zx_matrix::Matrix v = zx_matrix::fromRows("[4, 5, 6]");
    *zx_matrix::Matrix cr = zx_matrix::zeros(1, 3);
    *zx_matrix::Matrix out = zx_matrix::zeros(3, 3);
    defer freeMat(u); defer freeMat(v); defer freeMat(cr); defer freeMat(out);
    zx_matrix::crossInto(u, v, cr);
    zx_matrix::outerInto(u, v, out);
    printf("dot={} cross=({},{},{}) outer22={}\n", u.dot(v), cr.get(0, 0), cr.get(0, 1), cr.get(0, 2), out.get(2, 2));
    return 0;
}
```

Expected output:

```text
resh03=16 sub01=16 hc03=1 vc31=1 tr01=9
had01=16 div_zero_safe=true
bc00=13 bc11=39
colSum0=10 rowMean1=12.5 n1=20 nInf=25 fNorm=18.814887
dot=32 cross=(-3,6,-3) outer22=18
```

---

## Step 4: Linear Solvers and LU / QR / Cholesky Decompositions

All solvers and factorizations enforce **`MATRIX_SINGULAR_EPS = 1e-12`** (scaled by `maxAbs`), shape checks, and strict aliasing rejection:

- **Pivoted LU (`luInto`)**: satisfies `P * A == L * U`;
- **Householder QR (`qrInto`)**: factors `m x n` into orthogonal `Q` (`m x m`, `Q^T * Q == I`) and upper trapezoidal/triangular `R` (`m x n`, `Q * R == M`);
- **Cholesky (`cholInto`)**: requires symmetric positive-definite input (`A == L * L^T`), rejecting asymmetric and indefinite matrices;
- Singular or zero matrices return `det() == 0.0` and `false` from `solveInto` / `invInto` / `cholInto`.

```zynx
// requires-pkg: zx-matrix
import "std/console";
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
import "std/console";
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

1. **Beginner (`diag` and norms)**: Build `v = linspace(1.0, 4.0, count: 4)`, construct the 4×4 matrix `D = diag(v)`, and verify `trace(D) == sum(v)` and `norm1(D) == normInf(D) == 4`.
   <details><summary>Hint</summary>Call `linspace(1.0, 4.0, count: 4)` unqualified because of the named argument `count:`; free every heap matrix with `defer freeMat(...)`.</details>
2. **Intermediate (Normal equations via Cholesky)**: In the capstone, verify `A^T A` is SPD, compute `ata.cholInto(l)`, perform forward and back substitution for `theta`, and compare with `solveInto`.
   <details><summary>Hint</summary>Solve `L * z = A^T y` top-down, then solve `L^T * theta = z` bottom-up.</details>
3. **Challenge (Quadratic regression)**: Expand the design matrix to `[x_i^2, x_i, 1.0]` (5×3), solve for `y = a*x^2 + b*x + c`, and compare the residual norm against the linear fit.
   <details><summary>Hint</summary>Resize `at` to 3×5, `ata` to 3×3, `aty` to 3×1, and `theta` to 3×1.</details>

---

## Full API Cheat Sheet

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

Next step: [`zx-http` (0.1.0) Hands-On Tutorial](zx-http.md)
