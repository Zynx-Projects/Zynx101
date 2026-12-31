# `zx-matrix` (`0.2.1`): Basics Tutorial

> **Prerequisites**: `Zynx >= 0.6.0` toolchain installed and `zx-matrix` imported via either method in [Overview & API Reference](index.md) (`zxpkg import` or `zynxc -L <pkg-dir>`). For background on RAII `defer` and move-only semantics, see [12 `defer` & RAII](../../tour/12-defer-and-raii.md) and [13 Classes, Interfaces & Polymorphism](../../tour/13-classes-and-interfaces.md).

> **Named-argument note**: In `zynxc 0.8.0-alpha.1`, calls with named arguments (`linspace(..., count: 5)`, `sumInto(..., axis: 0)`, `meanInto(..., axis: 1)`) must be called unqualified (e.g., `linspace(0.0, 1.0, count: 5)`); adding a module prefix triggers `E0100`.

---

## Step 1: `Complex` Arithmetic, Conjugate, and Magnitude

`zx_matrix::Complex` is a plain value struct (`re`, `im`) supporting arithmetic, conjugate `complexConj`, squared magnitude `complexAbsSq`, and Euclidean magnitude `complexAbs`.

```zynx
// requires-pkg: zx-matrix
import "std/io/console";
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
import "std/io/console";
import "std/core/result";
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
import "std/io/console";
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

## Basic Pitfalls

- **Null-safe cleanup**: Factories (`zeros`, `ones`, `eye`, `diag`, `linspace`, `arange`, `fromRows`, `tryFromRows`) return heap `*zx_matrix::Matrix`; pair them with `defer freeMat(p)` to avoid leaks on early return or deleting `null`.
- **Move-Only (`E0248`)**: Because `zx_matrix::Matrix` defines `~Matrix()`, copying or capturing it by value raises `E0248`. Pass `*zx_matrix::Matrix` pointers across functions and containers.
- **Basic `*Into` aliasing rejection**: `reshapeInto`, `sliceInto`, `hcatInto`, and `vcatInto` reject output matrices that alias inputs (object pointer or backing `data`).
- **Silent bounds**: `get(r, c)` returns `0.0` out of bounds and `set(r, c, v)` returns `false`; check the boolean during development.
- **Unqualified named arguments (`E0100`)**: Call `linspace(..., count:)`, `sumInto(..., axis:)`, and `meanInto(..., axis:)` without the `zx_matrix::` prefix.

---

## Basic Exercise

1. **Beginner (`diag` and norms)**: Build `v = linspace(1.0, 4.0, count: 4)`, construct the 4×4 matrix `D = diag(v)`, and verify `trace(D) == sum(v)` and `norm1(D) == normInf(D) == 4`.
   <details><summary>Hint</summary>Call `linspace(1.0, 4.0, count: 4)` unqualified because of the named argument `count:`; free every heap matrix with `defer freeMat(...)`.</details>

---

Back: [Overview & API Reference](index.md) · Next: [Advanced Practice (`advanced.md`)](advanced.md)
