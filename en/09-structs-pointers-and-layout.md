# Chapter 9: Structs, Raw Pointers, Alignment and `@repr(C)`

[← Previous](08-generics-and-monomorphization.md) | [Home](../README.en.md) | [Next →](10-slices-strings-and-utf8.md)

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 8](08-generics-and-monomorphization.md).
- **Goals**:
  1. Define `struct` types, initialize every field, and break recursive chains with pointers.
  2. Use `&x`, `*p`, single-level auto-dereference `p.field`, `sizeof(T)`, and pointer indexing `p[i]`.
  3. Understand natural field alignment/padding and lock binary layout with `@repr(C)`.
  4. Avoid dangling stack pointers and untyped `null` errors (`E0203`).

> **New terms in this chapter**: [Stack & heap](glossary.md#stack-heap) · [Raw pointer `*T`](glossary.md#raw-pointer) · [Shallow copy](glossary.md#shallow-copy) · [Alignment & `@repr(C)`](glossary.md#alignment) · [UB](glossary.md#ub)

---

## 2. Core Model: Contiguous Bytes with Alignment Rules `Core` { #core-model }

```text
struct Padded { u8 a; int b; u8 c; }

Offset: 0     1..7        8..15          16    17..23
Layout: [ a ] [ padding ] [      b      ] [ c ] [ tail padding ]
Size:   24 bytes (aligned to largest field alignment, 8B)
```

Reordering to `{ int b; u8 a; u8 c; }` shrinks the struct from **24 B** to **16 B**.

| Type (64-bit) | Size | Align | Notes |
| --- | ---: | ---: | --- |
| `u8` / `i8` / `bool` | 1 B | 1 B | Byte and bool |
| `i16` / `u16` | 2 B | 2 B | Short int |
| `i32` / `u32` / `f32` | 4 B | 4 B | 32-bit int / float |
| `int` / `i64` / `u64` / `float` / `f64` / `*T` / `fn` | 8 B | 8 B | Word and pointer |
| `str` | 16 B | 8 B | `{ *u8 ptr, int len }` |
| `[]T` | 24 B | 8 B | `{ *T ptr, int len, int cap }` |
| `any` | 24 B | 8 B | `{ tag: 8B, payload: 16B }` |
| `Fn(...) => R` | 16 B | 8 B | `{ fn_ptr: 8B, env_ptr: 8B }` |

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Struct Values, Auto-Dereference, and Linked Nodes

```zynx
import "std/console";

struct Node {
    int value;
    *Node next;
}

fn mutate(*Node n, int delta) => void {
    // Single-level auto-dereference: n.value == (*n).value
    n.value += delta;
}

fn main() => int {
    Node tail = Node { value: 20, next: null };
    Node head = Node { value: 10, next: &tail };
    mutate(&head, 5);
    printf("head={} tail={} next_val={}\n", head.value, tail.value, head.next.value);
    return 0;
}
```

Expected output:

```text
head=15 tail=20 next_val=20
```

### Example 2: `@repr(C)` and `sizeof(Type)`

```zynx
import "std/console";

@repr(C)
struct PacketHeader {
    u8 version;
    u8 flags;
    u16 length;
    u32 seq;
}

struct LooseLayout {
    u8 a;
    int b;
    u8 c;
}

struct TightLayout {
    int b;
    u8 a;
    u8 c;
}

fn main() => int {
    printf("PacketHeader={} Loose={} Tight={}\n",
           sizeof(PacketHeader), sizeof(LooseLayout), sizeof(TightLayout));
    return 0;
}
```

Expected output:

```text
PacketHeader=8 Loose=24 Tight=16
```

### Example 3: Pointer Indexing

```zynx
import "std/console";
import "std/mem";

fn main() => int {
    *int buf = allocArray<int>(3);
    buf[0] = 11;
    buf[1] = 22;
    buf[2] = 33;
    *int mid = &buf[1];
    printf("mid={} next={}\n", *mid, mid[1]);
    // Always free the original base pointer, never `mid`
    free(buf as *u8);
    return 0;
}
```

Expected output:

```text
mid=22 next=33
```

> `sizeof` accepts a **type** only (`sizeof(Node)`), not an expression.

---

## 4. Under the Hood & Disambiguation `Deep Dive` { #under-the-hood }

1. **Struct literals in `if`/`while`/`match` conditions**: wrap them in parentheses (`if (Point { x: 1, y: 2 }.x == 1) { ... }`).
2. **No infinite by-value recursion** and **no empty structs** (`E0212`).
3. **ABI note**: `layout.zx` computes C natural alignment for `@repr(C)` structs, while current x64/ARM64 backends still pass/return all structs via memory slots / hidden `sret` pointers rather than register packing (Chapter 20, Appendix D).
4. **Never return the address of a stack local**.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0203]: `null` requires explicit type context
```
- Write `*Node p = null;` instead of `p = null;`.

```text
error[E0210]: invalid struct literal
```
- Every field must be provided with `:` separators.

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Feature | Zynx `0.2.3` | C | Rust |
| --- | --- | --- | --- |
| Default layout | Declaration order, natural align | Declaration order, natural align | May reorder unless `#[repr(C)]` |
| Lock C layout | `@repr(C)` | Default | `#[repr(C)]` |
| Auto-deref | Single-level `p.field` | `p->field` | Multi-level |
| Pointer index | `p[i]` (unchecked) | `p[i]` (unchecked) | `unsafe` `.add()` |

### Exercises
1. **Starter**: Define `@repr(C)` RGB (3 bytes) and RGBA (4 bytes) structs and check `sizeof`.
2. **Intermediate**: Implement `swapInts(*int a, *int b)`.
3. **Challenge**: Chain 3 stack `Node` values (`1 -> 2 -> 3 -> null`) and write `sumList(*Node head) => int`.

<details>
<summary>Hints (click to expand)</summary>

- Loop `while cur != null { total += cur.value; cur = cur.next; }`.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| C layout | `@repr(C) struct S { u16 a; u32 b; }` |
| Construct | `S { a: 1, b: 2 }` |
| Addr / deref | `&x` / `*p` / `p.field` |
| Null pointer | `*Node p = null;` |
| Size | `sizeof(S)` |
| Next | [Chapter 10: Slices, UTF-8 Strings and Ownership](10-slices-strings-and-utf8.md) |

---

[← Previous](08-generics-and-monomorphization.md) | [Home](../README.en.md) | [Next: Slices, UTF-8 Strings and Ownership →](10-slices-strings-and-utf8.md)

## Pointer & `@repr(C)` Boundaries `Deep Dive` { #supplement-notes }

- **`@repr(C)` vs default layout**: Currently both use declaration-order natural alignment, but `@repr(C)` locks the C ABI contract and is required for FFI structs crossing `@extern("c")`/`@export("c")`.
- **Taking address of `val`**: Raw pointers bypass `val` immutability checks—never mutate through a pointer to a `val` binding.
- **Struct copy & equality**: Structs with pointer fields are **shallow-copied**; there is no automatic fieldwise `==`.
- **Pointer ops**: `*T[i]` indexing is **unchecked**; `==`/`!=` with pointers and `null` are supported; explicit byte offsets use `(p as int) + offset`.
- **`allocArray` OOM**: On `0.2.2`, Linux `mmap` failure could return an invalid address; starting in `0.2.3`, all three targets return `null`. Check returned pointers for `null`.
