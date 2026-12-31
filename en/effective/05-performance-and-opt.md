# 05 Performance, `-O0..-O3`, and ZIR

> **In one sentence**: Measure before tuning—understand `-O0`..`-O3`, `-g` fallback, opt-in `--zir` scalar SSA, mini-LSRA inner-loop hoisting, `Arena`/`RingBuf` hot paths, and `--unchecked` risk boundaries. · **Time**: 12 min · **Prereq**: [14 Generic Collections, JSON & Math](../tour/14-collections-json-and-math.md), [16 Layered Memory & `Arena`](../tour/16-allocators-and-arena.md)

## 1. Optimization Levels & `-g` Interaction

Zynx keeps AST optimization **off by default (`-O0`)** for fast builds and transparent debugging:

| Flag | `opt.zx` Passes | Best For |
| --- | --- | --- |
| **`-O0`** (default) | All AST optimization passes skipped | Daily dev & fastest compiles |
| **`-O1`** | 1-pass constant folding, integer algebraic simplification, short-circuiting, constant `if`/`while` folding, post-terminator truncation + emitter peephole | Light debuggable builds |
| **`-O` / `-O2`** | 2-pass folding + unused pure local/expr DCE + executable-only unreachable function pruning + extended LSRA / leaf-reg promotion | **Recommended production default** |
| **`-O3`** | `-O2` plus single-expression pure scalar leaf-function inlining, immutable local scalar constant propagation, up to 6 fixed-point iterations | Compute-heavy kernels |

> **`-g` / `--debug` forces `-O0`**: emitting DWARF disables both AST optimization and mini-LSRA / leaf-reg promotion so breakpoints and frame slots match source lines. Also, any function containing `@asm` skips `opt.zx` and ZIR entirely.

---

## 2. Opt-In `--zir` / `--emit=zir` & Why Floats Aren't Folded

`compiler_zx/zir.zx` implements a **strictly opt-in** flat block-parameter SSA IR supporting scalar integers, booleans, pointers, and `f32`/`f64` (`ZOP_CONST_F64`, `ZOP_FADD`, `ZOP_FSUB`, `ZOP_FMUL`, `ZOP_FDIV`, `ZOP_FNEG`, `ZOP_FCMP_*`):

```text
# Inspect emitted ZIR text
zynxc build --emit=zir app.zx -o app.zir

# Compile & run via the opt-in ZIR pipeline
zynxc run --zir app.zx
```

**Why are floating-point expressions NOT algebraically folded?**

- `compiler_zx/opt.zx` applies algebraic identities and constant folding **only to integer types**; floats only propagate verbatim `EX_FLOAT` literal text (`sval`).
- This avoids corrupting IEEE-754 semantics: `NaN` comparisons (`!=` is the sole true predicate), `-0.0` sign bits, rounding, and `0.0 / 0.0` behave identically across `-O0`–`-O3`.

```zynx
import "std/io/console";

fn fmath(float a, float b) => float {
    float s = a + b;
    float d = a - b;
    return -(-(s * d / 2.0));
}

fn fcmpMask(float a, float b) => int {
    int m = 0;
    if a == b { m += 1; }
    if a != b { m += 2; }
    if a < b { m += 4; }
    if a <= b { m += 8; }
    if a > b { m += 16; }
    if a >= b { m += 32; }
    return m;
}

fn main() => int {
    float r = fmath(5.0, 3.0);
    float nan = 0.0 / 0.0;
    printf("r={} c_lt={} c_nan={}\n", r as int, fcmpMask(1.5, 2.5), fcmpMask(nan, 1.0));
    return 0;
}
```

Expected output (`--zir` matches the default backend; `nan != 1.0` sets bit `2` only):

```text
r=8 c_lt=14 c_nan=2
```

---

## 3. Measure First: `--timings` & `zxprof`

Profile before rewriting code. Use `--timings` for compiler stages and `std/diag/prof` + `zxprof` for runtime hotspots:

```text
# 1. Print load+parse / sema / codegen / emit timings
zynxc build --timings -O2 app.zx -o app

# 2. Emit a ZPROF1 trace and analyze with zxprof
zynxc build --timings --profile app.zprof -O2 app.zx -o app
zxprof summary app.zprof
zxprof flamegraph app.zprof > app.folded
```

In your own binaries, instrument sections with `std/diag/prof` (`prof_reset`, `prof_begin`, `prof_end`, `prof_flush`) to produce `ZPROF1` traces consumed by `zxprof`.

---

## 4. Inner-Loop Hoisting for mini-LSRA

Both x64 and ARM64 backends promote scalar locals inside call-free/branch-free inner `while` loops into callee-saved registers (mini-LSRA; ARM64 promotes across 10 GPRs `X19`–`X28`):

- **Hoist invariant row pointers, strides, and bounds** outside the inner loop.
- **Keep the hottest loop simple**: avoid stray calls, branches, or closures inside tight numeric loops.
- **Treat historical benchmarks as historical context, not guarantees**: documented `matmul_1024` baselines saw order-of-magnitude speedups once row pointers were hoisted for mini-LSRA, yet actual timings depend on CPU, compiler revision, and load—re-measure on your own hardware.

---

## 5. Hot-Path Allocations: `Arena` & `RingBuf<T>`

Eliminate per-iteration `alloc`/`free` churn and shifting queues:

1. **Batch scratch data → `Arena`**: bump-allocate inside the loop and free everything in one sweep.
2. **Bounded sliding queues → `RingBuf<T>`**: fixed contiguous ring buffer with zero element shifting.

```zynx
import "std/core/arena";
import "std/collections/collections";
import "std/io/console";

fn main() => int {
    Arena scratch = Arena(4096);
    *int tmp = arenaAllocZeroed<int>(&scratch, 16);

    RingBuf<int> q = RingBuf<int>(8);
    int i = 0;
    while i < 4 {
        tmp[i] = i * 10;
        q.push(tmp[i]);
        i += 1;
    }

    int sum = 0;
    while true {
        match q.pop() {
            Some(v) => { sum += v; },
            None => { break; },
        }
    }
    printf("sum={}\n", sum);
    return 0;
}
```

Expected output:

```text
sum=60
```

---

## 6. Caution with `--unchecked`

`zynxc build --unchecked` disables **all** compiler-inserted runtime safety traps:

- Slice/string bounds checks;
- Integer division/remainder by zero;
- `INT_MIN / -1` overflow trap;
- Postfix `!!` null/`None` trap.

Enable `--unchecked` only after profiling confirms checks are on a real hot path and every precondition is explicitly proved with a `// SAFETY:` comment. Keep default checks on (trap exit code `101`) in tests, CI, and untrusted input paths.

## Next Step

- Build a complete CLI project → [01 Capstone: Word-Count CLI](../guides/01-capstone-wordcount-cli.md)
- Dive into compiler internals & historical baselines → [Compiler Internals, ZIR & Historical Benchmarks](../reference/compiler-internals.md)
