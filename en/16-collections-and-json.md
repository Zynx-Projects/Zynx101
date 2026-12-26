# Chapter 16: Generic Collections and JSON

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 15](15-reference-counting-rc-arc.md).
- **Goals**:
  1. Use `std/vec::Vec<T>` and `std/collections::{Deque<T>, RingBuf<T>, BitSet, HashMap<K, V>}`.
  2. Understand open addressing, tombstones, and caller-supplied hash/equality function pointers in `HashMap`.
  3. Serialize and extract top-level fields with zero-dependency `std/json`.

---

## 2. Core Model: RAII Containers `Deep Dive` { #core-model }

| Container | Module | Design | Complexity |
| --- | --- | --- | --- |
| `Vec<T>` | `std/vec` | Growable contiguous array | Amortized O(1) `push`, O(1) `get`/`set` |
| `Deque<T>` | `std/collections` | Circular growable double-ended queue | Amortized O(1) both ends |
| `RingBuf<T>` | `std/collections` | Fixed-capacity FIFO (zero realloc) | Strict O(1); returns `false` when full |
| `BitSet` | `std/collections` | Packed bitset (`ceil(N/8)` bytes) | O(1) `set`/`clearBit`/`test` |
| `HashMap<K, V>` | `std/collections` | Open addressing + tombstones | Amortized O(1); rehash >62.5% load |

> Legacy `IntList` and `StrIntMap` remain deprecated; prefer `Vec<T>` and `HashMap<K, V>`.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: `Vec<T>`, `Deque<T>`, `RingBuf<T>`, and `BitSet`

```zynx
import "std/console";
import "std/option";
import "std/vec";
import "std/collections";

fn main() => int {
    Vec<int> v = Vec<int>();
    v.push(10);
    v.push(20);
    printf("vec len={} get1={} pop={}\n",
           v.len(), unwrapOr(v.get(1), -1), unwrapOr(v.pop(), -1));

    Deque<int> dq = Deque<int>();
    dq.pushBack(2);
    dq.pushFront(1);
    dq.pushBack(3);
    printf("dq front={} back={}\n",
           unwrapOr(dq.popFront(), -1), unwrapOr(dq.popBack(), -1));

    RingBuf<int> rb = RingBuf<int>(2);
    printf("rb push1={} push2={} push3={}\n",
           rb.push(100), rb.push(200), rb.push(300)); // true true false
    printf("rb peek={} pop={}\n",
           unwrapOr(rb.peek(), -1), unwrapOr(rb.pop(), -1));

    BitSet bs = BitSet(16);
    bs.set(1);
    bs.set(9);
    bs.set(14);
    bs.clearBit(9);
    printf("bs test1={} test9={} count={}\n", bs.test(1), bs.test(9), bs.count());
    return 0;
}
```

Expected output:

```text
vec len=2 get1=20 pop=20
dq front=1 back=3
rb push1=true push2=true push3=false
rb peek=100 pop=100
bs test1=true test9=false count=2
```

### Example 2: `HashMap<K, V>`

```zynx
import "std/console";
import "std/option";
import "std/collections";

fn main() => int {
    HashMap<str, int> scores = HashMap<str, int>(hashStr, eqStr);
    scores.put("alice", 95);
    scores.put("bob", 88);
    scores.put("alice", 98);

    printf("len={} alice={} hasBob={}\n",
           scores.len(),
           unwrapOr(scores.get("alice"), -1),
           scores.contains("bob"));

    bool removed = scores.remove("bob");
    printf("removed={} afterLen={}\n", removed, scores.len());
    return 0;
}
```

Expected output:

```text
len=2 alice=98 hasBob=true
removed=true afterLen=1
```

### Example 3: `std/json` Builder and Field Extractors

`JsonBuf` is a plain `struct`, so pair it with `defer jb_free(&b);`.

```zynx
import "std/console";
import "std/json";

fn main() => int {
    JsonBuf b = jb_new();
    defer jb_free(&b);

    jb_raw(&b, "{");
    jb_str(&b, "name");
    jb_raw(&b, ":");
    jb_str(&b, "zynx");
    jb_raw(&b, ",");
    jb_str(&b, "ver");
    jb_raw(&b, ":");
    jb_int(&b, 2);
    jb_raw(&b, ",");
    jb_str(&b, "ok");
    jb_raw(&b, ":");
    jb_bool(&b, true);
    jb_raw(&b, "}");

    str text = jb_as_str(&b);
    printf("json={}\n", text);

    val (okName, name) = json_get_str(text, "name");
    val (okVer, ver) = json_get_int(text, "ver");
    val (okRaw, rawBool) = json_find_raw(text, "ok");
    printf("name=({}, {}) ver=({}, {}) ok=({}, {})\n",
           okName, name, okVer, ver, okRaw, rawBool);
    return 0;
}
```

Expected output:

```text
json={"name":"zynx","ver":2,"ok":true}
name=(true, zynx) ver=(true, 2) ok=(true, true)
```

---

## 4. Under the Hood & Boundaries `Deep Dive` { #under-the-hood }

- **`HashMap`**: Deletions write tombstone state `2` to preserve linear probing chains. Rehashes when `(count + tombstones + 1) * 8 >= cap * 5`. Keys/values stored by value are not individually destroyed.
- **`std/json`**: `json_get_str`/`json_get_int` inspect top-level object keys only; for nested objects, slice with `json_find_raw` first.
- **`Vec<T>` naming**: Uses legacy `is_empty()`, while newer `Deque`/`RingBuf`/`HashMap` use `isEmpty()`.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

- Calling `v.isEmpty()` on `Vec<T>` (use `v.is_empty()`).
- Forgetting `defer jb_free(&b);` on `JsonBuf`.
- Passing a capturing closure to `HashMap` constructor (`E0217`).

---

## 6. Exercises `Optional` { #exercises }

1. **Starter**: Count element frequencies in `[1, 2, 1, 3, 2, 1]` using `HashMap<int, int>(hashInt, eqInt)`.
2. **Intermediate**: Implement a palindrome check using `Deque<int>`.
3. **Challenge**: Serialize `{"meta":{"id":7},"status":"ok"}` with `JsonBuf` and read `meta.id` using `json_find_raw` + `json_get_int`.

<details>
<summary>Hints (click to expand)</summary>

- `val (ok1, meta) = json_find_raw(text, "meta");`, then `json_get_int(meta, "id")`.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Type | Key Methods |
| --- | --- |
| `Vec<T>` | `push`/`pop`/`get`/`set`/`len`/`is_empty`/`clear` |
| `Deque<T>` | `pushBack`/`pushFront`/`popBack`/`popFront`/`get`/`isEmpty` |
| `RingBuf<T>` | `push`/`pop`/`peek`/`isFull`/`capacity` |
| `BitSet` | `set`/`clearBit`/`test`/`count`/`reset` |
| `HashMap<K, V>` | `put`/`get`/`contains`/`remove`/`len`/`isEmpty` |
| `JsonBuf` | `jb_new`/`jb_raw`/`jb_str`/`jb_int`/`jb_bool`/`jb_as_str`/`jb_free` |
| Next | [Chapter 17: Math, Complex Numbers and Matrix](17-math-complex-and-matrix.md) |

---

## Supplement: `json_get_str`, Container Ownership & Bounds `Deep Dive` { #supplement-notes }

- **`json_get_str` ownership**: When `json_get_str` (not `json_get_int`) returns `(true, s)`, `s` is heap-allocated and **must be released with `str_free(s)`**. Conversely, `jb_as_str(&b)` borrows `JsonBuf`'s internal buffer and is invalidated by `jb_free(&b)` or buffer growth.
- **Containers are Move-Only**: Pass `Vec<T>`, `Deque<T>`, `RingBuf<T>`, `BitSet`, and `HashMap<K, V>` by pointer—value copies double-free.
- **No element destructors**: `Vec`/`Deque`/`RingBuf`/`HashMap` do **not** run `~T()` on elements on drop or `clear()`.
- **`HashMap<str, V>`**: Borrows string key slices (keep backing storage alive); worst-case lookup is `O(n)` on hash collisions. `Vec` currently uses `is_empty()` while newer containers use `isEmpty()`.
---

## `v0.6` Preview Update: Container Element Destruction `Core` { #v06-preview-elem-drop }

- `Vec<T>`, `Deque<T>`, `RingBuf<T>`, and `HashMap<K, V>` now invoke **`dropInPlace<T>`** on elements during drop, `clear()`, `HashMap::remove()`, and value overwrite.
- `std/json` remains frozen (full DOM tree parsing is out of scope for `std/`).
