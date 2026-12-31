# 15 Raw Pointers, `@repr(C)` Layout & `new`/`delete`

> **In one sentence**: Use raw `*T` pointers, inspect `sizeof` and `@repr(C)` padding precisely, and combine heap `new`/`delete` with branch-merged static checks (`E0244`/`E0245`). · **Time**: 10 min · **Prereq**: [14 Generic Collections, JSON & Scalar Math](14-collections-json-and-math.md)

## 1. First Pointer and Heap Class Example

Pointer syntax mirrors C (`&x` address-of, `*p` dereference, `p.field` auto-deref), while heap classes use `new` and `delete` (`delete null` is guaranteed to be a safe no-op):

```zynx
import "std/io/console";

class Node {
    pub int value;
    pub Node(int v) { this.value = v; }
    ~Node() { printf("drop Node({})\n", this.value); }
}

fn main() => int {
    int x = 40;
    *int px = &x;
    *px = *px + 2;
    printf("x={}\n", x);

    *Node n = new Node(7);
    printf("node={}\n", n.value);
    delete n;
    n = null;
    delete n; // deleting null is always a safe no-op
    return 0;
}
```

Output:

```text
x=42
node=7
drop Node(7)
```

**Try it**: remove `n = null; delete n;` and allocate a second `Node` before deleting both to observe destructor output order.

## 2. Core Concepts

### 2.1 `sizeof(T)` and `@repr(C)` Alignment & Padding

Annotating a `struct` with `@repr(C)` enforces natural C ABI field ordering and padding for protocol headers and `@extern("c")` interop:

```zynx
import "std/io/console";

@repr(C)
struct Header {
    u8 tag;
    i32 length;
    u16 flags;
}

@repr(C)
struct PackedHeader {
    i32 length;
    u16 flags;
    u8 tag;
}

fn main() => int {
    Header h = Header { tag: 1, length: 64, flags: 3 };
    int offLen = ((&h.length as int) - (&h as int));
    int offFlags = ((&h.flags as int) - (&h as int));
    printf("Header size={} offsets=(0, {}, {})\n", sizeof(Header), offLen, offFlags);
    printf("PackedHeader size={}\n", sizeof(PackedHeader));
    return 0;
}
```

Output:

```text
Header size=12 offsets=(0, 4, 8)
PackedHeader size=8
```

Layout of `Header` (12 bytes total, 4-byte aligned):

```text
offset: 0    1  2  3   4  5  6  7   8  9  10 11
bytes : [tag][  pad  ][  length  ][flags][ pad ]
```

Reordering fields largest-to-smallest in `PackedHeader` shrinks it from 12 B to 8 B.

### 2.2 Unchecked Pointer Indexing

Unlike slices `[]T` and `str`, raw pointer indexing `p[i]` performs **no runtime bounds check** (even without `--unchecked`), matching C semantics:

```zynx
import "std/io/console";

fn main() => int {
    []int buf = [10, 20, 30];
    *int p = &buf[0];
    printf("{} {} {}\n", p[0], p[1], p[2]);
    return 0;
}
```

Output:

```text
10 20 30
```

Prefer `[]T` or `Vec<T>` in application code; restrict raw pointer indexing to low-level data structures and FFI boundaries.

## 3. Common Compiler Errors: Branch-Merged `may-be-freed` Checks

The compiler tracks whether a local class pointer symbol may have been freed across straight-line code and merged `if`/`else`/`match` branches (**no alias tracking**):

- Second `delete` → **`E0244`**
- Field access / dereference / indexing after `delete` → **`E0245`**

### 3.1 Double-Delete Across Branches (`E0244`)

```zynx
// expect-error: E0244
class Item {
    pub int v;
    pub Item(int v) { this.v = v; }
    ~Item() {}
}

fn main() => int {
    *Item p = new Item(1);
    bool flag = true;
    if flag {
        delete p;
    }
    delete p;
    return 0;
}
```

**Fix**: consolidate `delete p;` to a single site after the branch, or prefer stack RAII (`Item p = Item(1);`).

### 3.2 Use-After-Delete (`E0245`)

```zynx
// expect-error: E0245
class Item {
    pub int v;
    pub Item(int v) { this.v = v; }
    ~Item() {}
}

fn main() => int {
    *Item p = new Item(5);
    delete p;
    return p.v;
}
```

**Fix**: read `int val = p.v;` before `delete p;`, or switch to stack RAII / smart pointers.

## 4. Going Deeper

<details>
<summary>Under the hood: Limits of static <code>may-be-freed</code> and how <code>delete</code> runs</summary>

- `new T(args...)` allocates `sizeof(T)` bytes via `alloc`, zeroes the storage, installs `__vptr` (if polymorphic), runs the constructor, and returns `*T`.
- `delete p` returns immediately on `null`; otherwise it invokes the virtual destructor via `__vptr->dtor_fn` (or static `~T(p)`) and calls `free(p as *u8)`.
- **Static checker limits**:
  - `E0244` / `E0245` track individual local pointer symbols across merged `if`/`else`/`match` control flow.
  - Because aliases are **not** tracked, `*Item alias = p; delete p; return alias.v;` compiles without `E0245`. Runtime `-g` memory poisoning is not implemented either — favor stack RAII or `Rc<T>`/`Arc<T>`.

</details>

## 5. Exercises

1. **Basic**: define `@repr(C) struct S { u8 a; int b; u8 c; }` and print `sizeof(S)` plus each field offset via pointer subtraction.
   <details><summary>Hint</summary>`int` is 8-byte aligned, so total size is 24 bytes.</details>
2. **Intermediate**: delete `p` only in the `if` branch and verify reading `p.v` after the merge triggers `E0245`.
   <details><summary>Hint</summary>The `may-be-freed` state after an `if`/`else` is the union of both reachable paths.</details>
3. **Challenge**: encode/decode `Header` into a `u8[8]` buffer using explicit shifts and compare trade-offs vs casting `@repr(C)`.
   <details><summary>Hint</summary>Explicit serialization avoids host endianness and implicit padding differences on the wire.</details>

## 6. Cheat Sheet & Next Step

| Syntax / Diagnostic | Meaning |
| --- | --- |
| `*T` / `&x` / `*p` / `p[i]` | Raw pointer, address-of, deref, unchecked indexing |
| `sizeof(T)` / `@repr(C)` | Compile-time byte size / C ABI natural alignment & padding |
| `new T(...)` / `delete p` | Heap class allocation & teardown (`delete null` is safe) |
| `E0244` / `E0245` | Branch-merged double-delete / use-after-delete (no alias tracking) |

- **Next**: [16 Layered Memory Control & `Arena::registerDrop`](16-allocators-and-arena.md)
