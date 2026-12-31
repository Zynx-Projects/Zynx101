# 14 Generic Collections, JSON & Scalar Math

> **In one sentence**: Use `std/collections/vec`, `std/collections/collections`, the frozen `std/text/json` API, and pure-Zynx `std/math/math` FDLIBM scalar math — and find complex numbers / matrices in the standalone [`zx-matrix`](../packages/zx-matrix/index.md) package. · **Time**: 12 min · **Prereq**: [13 Classes, Interfaces, Polymorphism & `E0248` Move-Only](13-classes-and-interfaces.md)

## 1. Your First `Vec<T>` and `HashMap<K, V>`

Standard containers are monomorphized generic RAII classes that run `dropInPlace<T>` on live elements and release their backing storage automatically on scope exit:

```zynx
import "std/io/console";
import "std/collections/vec";
import "std/collections/collections";
import "std/core/option";

fn main() => int {
    Vec<int> xs = Vec<int>();
    xs.push(10);
    xs.push(20);
    xs.push(30);
    []int view = xs.asSlice();
    printf("len={} mid={}\n", view.len, view[1]);

    HashMap<str, int> scores = HashMap<str, int>(hashStr, eqStr);
    scores.put("alice", 95);
    scores.put("bob", 88);
    printf("alice={} hasBob={}\n", unwrapOr<int>(scores.get("alice"), 0), scores.contains("bob"));
    return 0;
}
```

Output:

```text
len=3 mid=20
alice=95 hasBob=true
```

**Try it**: call `xs.set(1, 99)` and read `view[1]` via `asSlice()`. Remember that a slice view is borrowed and becomes invalid after any reallocating `push`, `clear()`, or destruction.

## 2. Core Modules

### 2.1 `std/collections/collections`: `Deque<T>`, `RingBuf<T>`, `BitSet`

- `Deque<T>`: growable double-ended circular queue (`pushBack` / `pushFront` / `popBack` / `popFront` / `get` / `clear`).
- `RingBuf<T>`: fixed-capacity FIFO ring buffer with zero reallocation after construction (`push` returns `false` when full).
- `BitSet`: compact packed bit flags (`set` / `clearBit` / `test` / `count` / `reset`).

```zynx
import "std/io/console";
import "std/collections/collections";
import "std/core/option";

fn main() => int {
    Deque<int> dq = Deque<int>();
    dq.pushBack(2);
    dq.pushFront(1);
    dq.pushBack(3);

    RingBuf<int> rb = RingBuf<int>(2);
    bool ok1 = rb.push(7);
    bool ok2 = rb.push(8);
    bool ok3 = rb.push(9);

    BitSet bs = BitSet(16);
    bs.set(1);
    bs.set(5);
    bs.set(13);

    printf("dqFront={} rb=({},{},{}) bits={}\n",
        unwrapOr<int>(dq.popFront(), -1), ok1, ok2, ok3, bs.count());
    return 0;
}
```

Output:

```text
dqFront=1 rb=(true,true,false) bits=3
```

### 2.2 Frozen `std/text/json` API

`std/text/json` provides the zero-dependency `JsonBuf` builder and lightweight top-level object scanners used by DAP, manifests, and tooling:

```zynx
import "std/io/console";
import "std/text/json";
import "std/core/mem";

fn main() => int {
    JsonBuf b = jb_new();
    jb_raw(&b, "{");
    jb_str(&b, "tool");
    jb_raw(&b, ":");
    jb_str(&b, "zynxc");
    jb_raw(&b, ",");
    jb_str(&b, "ver");
    jb_raw(&b, ":");
    jb_int(&b, 6);
    jb_raw(&b, ",");
    jb_str(&b, "stable");
    jb_raw(&b, ":");
    jb_bool(&b, true);
    jb_raw(&b, "}");
    str doc = jb_as_str(&b);
    println(doc);

    okName, name = json_get_str(doc, "tool");
    okVer, ver = json_get_int(doc, "ver");
    printf("name=({}, {}) ver=({}, {})\n", okName, name, okVer, ver);
    if okName { str_free(name); }
    jb_free(&b);
    return 0;
}
```

Output:

```text
{"tool":"zynxc","ver":6,"stable":true}
name=(true, zynxc) ver=(true, 6)
```

### 2.3 `std/math/math` Scalar & FDLIBM Transcendental Functions

`std/math/math` implements pure-Zynx IEEE-754 double-precision primitives: `PI` / `E`, `absInt`/`minInt`/`maxInt`/`clampInt`/`absFloat`/`sqrtFloat`/`powInt`, plus `isnan`/`isinf`/`floor`/`ceil`/`round`/`fmod`/`exp`/`log`/`log2`/`pow`/`sin`/`cos`/`tan`/`atan`/`atan2`.

> Need `Complex` or `Matrix`? Both live in the standalone official package [`zx-matrix`](../packages/zx-matrix/index.md) (`std/math/math` keeps scalar and transcendental math only).

```zynx
import "std/io/console";
import "std/math/math";

fn main() => int {
    printf("sin(pi/2)={%.6f} log2(1024)={%.1f} floor(-1.2)={%.1f}\n",
        sin(PI * 0.5), log2(1024.0), floor(-1.2));
    printf("pow(2,10)={%.1f} atan2(1,1)={%.6f}\n",
        pow(2.0, 10.0), atan2(1.0, 1.0));
    return 0;
}
```

Output:

```text
sin(pi/2)=1.000000 log2(1024)=10.0 floor(-1.2)=-2.0
pow(2,10)=1024.0 atan2(1,1)=0.785398
```

Measured worst-case ULP accuracy vs C `libm` (macOS ARM64):

| Function | Max ULP error | Domain & notes |
| --- | :---: | --- |
| `isnan` / `isinf` / `floor` / `ceil` / `round` / `fmod` | `0` | Exact incl. `NaN`/`±Inf`/`±0.0`/subnormals/`\|x\| >= 2^52` |
| `exp` / `log` / `log2` / `atan` / `atan2` | `<= 1` | Finite normal & subnormal domains (`log2(2^n)` is exact `0 ULP`) |
| `sin` / `cos` | `<= 1` | `\|x\| <= 1e6` (3-part Cody-Waite `pi/2` reduction) |
| `tan` | `<= 3` | `\|x\| <= 1e6` (away from odd multiples of `pi/2`) |
| `pow` | `<= 13` | Binary squaring for integer `\|y\| <= 1048576`; general bases scale with `\|y * log(x)\|` |

#### Overflow-Safe Integer Math & Four-Quadrant Rounding (`v0.8.0-alpha.1`)

Regular `int` arithmetic wraps silently in two's complement. For boundary arithmetic, use `INT_MIN` / `INT_MAX`, `checkedAdd` / `checkedSub` / `checkedMul` / `checkedDiv` / `checkedRem` / `checkedNeg` / `checkedAbs` (returning `Option<int>` — `None` on overflow), and exact four-quadrant `divCeil` / `checkedDivCeil` and `divFloor` / `checkedDivFloor` in `std/math/math`:

```zynx
import "std/io/console";
import "std/core/option";
import "std/math/math";

fn main() => int {
    Option<int> ov = checkedAdd(INT_MAX, 1);
    printf("ov_none={} divCeil(-7,2)={} divFloor(-7,2)={}\n",
        isNone(ov), divCeil(-7, 2), divFloor(-7, 2));
    return 0;
}
```

Output:

```text
ov_none=true divCeil(-7,2)=-3 divFloor(-7,2)=-4
```

> The standard library also includes `std/collections/sort` (zero-destructor sort), `std/text/regex` (linear-time Thompson NFA), `std/text/charset`, `std/text/i18n`, and `std/time/tzdata` (IANA time zones); see [Error Codes & 38-Module Stdlib Matrix](../reference/errors-and-stdlib.md).

## 3. Common Compiler Errors

### 3.1 Missing Hash/Equality Functions on `HashMap<K, V>` (`E0206`)

`HashMap<K, V>` takes explicit hash and equality function pointers (no trait-bound syntax):

```zynx
// expect-error: E0206
import "std/collections/collections";

fn main() => int {
    HashMap<int, int> m = HashMap<int, int>();
    return m.len();
}
```

**Fix**: pass `HashMap<int, int>(hashInt, eqInt)` (or `hashStr, eqStr` for `str` keys).

### 3.2 Using `Vec<T>` After Move (`E0252`)

```zynx
// expect-error: E0252
import "std/collections/vec";

fn takeVec(Vec<int> v) => int => v.len();

fn main() => int {
    Vec<int> xs = Vec<int>();
    int n = takeVec(xs);
    return n + xs.len(); // E0252: use of moved value 'xs'
}
```

**Fix**: accept `*Vec<int>` and pass `&xs`.

## 4. Going Deeper

<details>
<summary>Under the hood: Recursive element destruction with <code>dropInPlace&lt;T&gt;</code></summary>

`Vec<T>`, `Deque<T>`, `RingBuf<T>`, and `HashMap<K, V>` call the compiler intrinsic `dropInPlace<T>(&slot)` in `clear()`, overwriting `set()`, `remove()`, and `~Class()`:

- For trivial types (`int`, `float`, `bool`, `*U`), it lowers to a no-op (zero cost).
- For classes with `~Class()`, nested `Vec<U>`, `String`, or `Fn` closures, it recursively runs destructors or decrements refcounts.
- `Vec::asSlice()` returns a zero-copy borrowed `[]T` view; never keep it across reallocating pushes, `clear()`, or vector destruction.

</details>

## 5. Exercises

1. **Basic**: use `HashMap<int, int>(hashInt, eqInt)` to count frequencies in `[1, 2, 1, 3, 2, 1]` and print each count.
   <details><summary>Hint</summary>Read `int cur = unwrapOr<int>(m.get(x), 0);` then call `m.put(x, cur + 1);`.</details>
2. **Intermediate**: push `1, 2, 3, 4` into `RingBuf<int>(3)`, confirm the 4th push returns `false`, pop once, and push `4` again.
   <details><summary>Hint</summary>`push` returns `bool` and never overwrites unconsumed items.</details>
3. **Challenge**: build `{"x":3,"y":4}` with `JsonBuf`, read both values with `json_get_int`, and compute the hypotenuse with `std/math/math::sqrtFloat`.
   <details><summary>Hint</summary>Release the builder via `jb_free(&b);` before returning.</details>

## 6. Cheat Sheet & Next Step

| Module | Key types / APIs |
| --- | --- |
| `std/collections/vec` | `Vec<T>` (`push`/`pop`/`get`/`set`/`len`/`clear`/`asSlice`) |
| `std/collections/collections` | `Deque<T>`, `RingBuf<T>`, `BitSet`, `HashMap<K, V>` (`hashInt`/`eqInt`/`hashStr`/`eqStr`) |
| `std/text/json` | `JsonBuf`, `jb_*`, `json_find_raw`, `json_get_str`, `json_get_int` |
| `std/math/math` | `PI`/`E`, scalar helpers, FDLIBM math (complex/matrix in [`zx-matrix`](../packages/zx-matrix/index.md)) |

- **Next**: [15 Raw Pointers, `@repr(C)` Layout & `new`/`delete`](15-pointers-and-layout.md)
