# Chapter 17: Math, Complex Numbers and `Matrix`

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 16](16-collections-and-json.md).
- **Goals**:
  1. Use `std/math` constants (`PI`, `E`), scalar helpers (`sqrtFloat`, `powInt`, `clamp*`), and `Complex` arithmetic.
  2. Work with RAII row-major `Matrix` (`set`, `get`, `fill`, `setIdentity`, `scale`, `addInPlace`, `transposeFrom`, `frobeniusNorm`, `mulInto`).
  3. Understand why `Matrix.mulInto` pairs hoisted row pointers and 4-row blocking with x64 mini-LSRA (69.6×–77.7× speedup on x64 benchmarks; see Appendix D).

---

## 2. Core Model: Zero Hidden Allocation APIs `Deep Dive` { #core-model }

Zynx `0.5.0` has no operator overloading (`@operator`). Matrix multiplication writes into a pre-allocated output receiver instead of allocating on every `A * B`:

```text
c.mulInto(&a, &b)   // non-aliasing: `a` and `b` must not alias `c`

Row-major storage for Matrix(2, 3):
[ (0,0) (0,1) (0,2) | (1,0) (1,1) (1,2) ] -> data[r * colCount + c]
```

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Scalar Helpers and `Complex` (`Complex` moved to `zx-matrix`)

```zynx
// no-compile
import "std/console";
import "std/math";

fn main() => int {
    printf("pi={} e={} sqrt2={} pow={}\n",
           PI, E, sqrtFloat(2.0), powInt(3, 5));
    printf("clampI={} clampF={}\n",
           clampInt(15, 0, 10), clampFloat(-0.5, 0.0, 1.0));

    Complex a = complexNew(3.0, 4.0);
    Complex b = complexNew(1.0, -2.0);
    Complex sum = complexAdd(a, b);
    Complex prod = complexMul(a, b);
    Complex cj = complexConj(a);
    printf("sum=({},{}) prod=({},{}) |a|={} conj=({},{})\n",
           sum.re, sum.im, prod.re, prod.im, complexAbs(a), cj.re, cj.im);
    return 0;
}
```

Expected output:

```text
pi=3.141592 e=2.718281 sqrt2=1.414213 pow=243
clampI=10 clampF=0
sum=(4,2) prod=(11,-2) |a|=5 conj=(3,-4)
```

### Example 2: `Matrix` and `mulInto` (`Matrix` moved to `zx-matrix`)

```zynx
// no-compile
import "std/console";
import "std/math";

fn main() => int {
    Matrix a = Matrix(2, 3);
    a.set(0, 0, 1.0);
    a.set(0, 1, 2.0);
    a.set(0, 2, 3.0);
    a.set(1, 0, 4.0);
    a.set(1, 1, 5.0);
    a.set(1, 2, 6.0);

    Matrix b = Matrix(3, 2);
    b.set(0, 0, 7.0);
    b.set(0, 1, 8.0);
    b.set(1, 0, 9.0);
    b.set(1, 1, 10.0);
    b.set(2, 0, 11.0);
    b.set(2, 1, 12.0);

    Matrix c = Matrix(2, 2);
    bool ok = c.mulInto(&a, &b);
    printf("ok={} c=[[{} {}], [{} {}]] norm={}\n",
           ok, c.get(0, 0), c.get(0, 1), c.get(1, 0), c.get(1, 1), c.frobeniusNorm());

    Matrix t = Matrix(3, 2);
    t.transposeFrom(&a);
    printf("t(2,1)={}\n", t.get(2, 1)); // 6
    return 0;
}
```

Expected output:

```text
ok=true c=[[58 64], [139 154]] norm=224.715375
t(2,1)=6
```

### Example 3: `std/math` Transcendental Functions (`0.4.0` FDLIBM)

`0.4.0` added `sin`, `cos`, `tan`, `atan`, `atan2`, `exp`, `log`, `log2`, `pow`, `floor`, `ceil`, `round`, `fmod`, `isnan`, and `isinf`:

```zynx
import "std/console";
import "std/math";
import "std/mem";
import "std/string";

fn main() => int {
    str s0 = formatFloat(sin(0.0), 2);
    str c0 = formatFloat(cos(0.0), 2);
    str e1 = formatFloat(exp(1.0), 4);
    str l1 = formatFloat(log(E), 2);
    printf("sin0={} cos0={} exp1={} logE={}\n", s0, c0, e1, l1);
    str_free(s0);
    str_free(c0);
    str_free(e1);
    str_free(l1);
    return 0;
}
```

Expected output:

```text
sin0=0.00 cos0=1.00 exp1=2.7183 logE=1.00
```

> **Extraction notice (`v0.6` preview)**: `Complex` and `Matrix` have been extracted from `std/math.zx` into the official package [`zx-matrix` `0.2.0`](packages/zx-matrix.md) (imported via `import "zx-matrix" as zx_matrix;`). `std/math` now retains scalar helpers and FDLIBM transcendentals only. The legacy `Complex`/`Matrix` blocks below are marked `// no-compile`.

---

## 4. Under the Hood: From 105 s Down to 1.35 s `Deep Dive` { #under-the-hood }

`Matrix.mulInto` hoists row base pointers (`c0..c3`, `a0..a3`, `bRow`) outside the inner `j` loop and reuses each `bRow[j]` across 4 output rows—reducing repeated `B` loads (actual bandwidth gain depends on caches/register residency). Combined with x64 mini-LSRA register promotion (non-`-g` builds), `1024×1024` dense matmul dropped from **105,163 ms** to **1,510 ms (Windows) / 1,380 ms (Linux VM)** (**69.6×–77.7×**; see [Appendix D](appendix-d-internals-and-perf.md)).

---

## 5. Pitfalls & Safety Notes `Deep Dive` { #safety-and-pitfalls }

- **No aliasing**: Never call `a.mulInto(&a, &b)` or `a.transposeFrom(&a)`.
- `Matrix.get` returns `0.0` out of bounds and `set` returns `false` (no trap).
- `complexDiv` by zero yields IEEE-754 `NaN`/`Inf`.

---

## 6. Exercises `Optional` { #exercises }

1. **Starter**: Build a 3×3 identity matrix, scale by `3.0`, and print `frobeniusNorm()` (near `sqrt(27)`).
2. **Intermediate**: Verify `|a * b| == |a| * |b|` within `1e-12`.
3. **Challenge**: Time a `64×64` matmul using `clock_monotonic_ns()` with and without `--unchecked`.

<details>
<summary>Hints (click to expand)</summary>

- Divide elapsed nanoseconds by `1000000` for milliseconds.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Category | API |
| --- | --- |
| Constants | `PI`, `E` |
| Scalars | `abs*`, `min*`, `max*`, `clamp*`, `sqrtFloat`, `powInt` |
| Complex | `complexNew`/`Add`/`Sub`/`Mul`/`Div`/`Conj`/`AbsSq`/`Abs` |
| Matrix | `Matrix(r, c)`, `set`, `get`, `fill`, `setIdentity`, `scale`, `addInPlace`, `mulInto`, `transposeFrom`, `frobeniusNorm`, `rawData` |
| Next | [Chapter 18: Modules, .zm Manifests and .zp Packages](18-modules-manifests-and-packages.md) |

---

## Supplement: `Matrix` & Scalar Boundaries `Deep Dive` { #supplement-notes }

- **`Matrix` is Move-Only**: Pass by `*Matrix`; `rawData()` is valid only while the `Matrix` lives.
- **Dimensions & bounds**: Negative dimensions clamp to `0`; `mulInto`/`addInPlace` return `false` on mismatch; `get` returns `0.0` and `set` returns `false` on OOB (unlike `[]T` trap `101`).
- **Scalar edges**: `complexDiv` by zero yields IEEE-754 `NaN`/`Inf` (`std/math.zx`); `sqrtFloat(x <= 0.0)` returns `0.0`; `powInt` returns `1` for `exp <= 0` and wraps on overflow.
- **Benchmark scope**: mini-LSRA is x64-only (no ARM64 parity or macOS `matmul` figure yet); see [Appendix D](appendix-d-internals-and-perf.md) for machine specs and flags.
