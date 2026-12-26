# Chapter 14: Layered Memory Control, Alignment and `Arena`

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 13](13-classes-interfaces-and-oop.md).
- **Goals**:
  1. Navigate Zynx's three-tier memory model: RAII containers → shared RC → `Arena` & raw primitives.
  2. Use `std/mem` L2 typed, zeroed, and aligned allocators without manual `sizeof` casts.
  3. Master `std/arena::Arena` bump allocation, `reset()`, and single-pass scope destruction.
  4. Never mix `allocBytesAligned` with plain `free()` (back-pointer layout).

> **New terms in this chapter**: [Stack & heap](glossary.md#stack-heap) · [`Arena`](glossary.md#arena) · [Dangling pointer](glossary.md#dangling-pointer)

---

## 2. Core Model: Choose the Simplest Layer That Fits `Deep Dive` { #core-model }

```mermaid
flowchart TD
    Q["Need dynamic memory"] --> A{"Scoped to one owner?"}
    A -- "Yes" --> A1["Default: stack / Vec / String / Matrix (RAII)"]
    A -- "No: shared ownership" --> B{"Cross-thread?"}
    B -- "No" --> B1["std/rc::Rc#lt;T#gt; (Chapter 15)"]
    B -- "Yes" --> B2["std/rc::Arc#lt;T#gt; (Chapter 15)"]
    A -- "Yes: high-churn small objects" --> C1["std/arena::Arena (reset / bulk free)"]
    A -- "Protocols / SIMD align" --> D1["std/mem::allocBytesAligned / allocZeroed"]
```

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: `std/mem` L2 Typed, Resized, and Aligned Allocations

```zynx
import "std/console";
import "std/mem";

fn main() => int {
    *int nums = allocZeroed<int>(4);
    nums[0] = 10;
    nums[3] = 40;
    nums = reallocArray<int>(nums, 8);
    nums[7] = 80;
    printf("n0={} n3={} n7={}\n", nums[0], nums[3], nums[7]);
    free(nums as *u8);

    *u8 aligned = allocBytesAligned(128, 64);
    int addr = aligned as int;
    printf("mod64={}\n", addr & 63); // 0
    zeroBytes(aligned, 128);
    // MUST pair with freeAligned — never call free(aligned)!
    freeAligned(aligned);
    return 0;
}
```

Expected output:

```text
n0=10 n3=40 n7=80
mod64=0
```

### Example 2: `std/arena::Arena` Batch Allocation and `reset()`

```zynx
import "std/console";
import "std/arena";

struct TempNode {
    int id;
    float weight;
}

fn main() => int {
    Arena arena = Arena(4096); // minimum block size is 256 bytes

    *TempNode nodes = arenaAlloc<TempNode>(&arena, 10);
    nodes[0] = TempNode { id: 1, weight: 0.5 };
    nodes[9] = TempNode { id: 10, weight: 9.5 };

    *int zeros = arenaAllocZeroed<int>(&arena, 8);
    *u8 raw64 = arena.allocBytes(32, 64);
    printf("id0={} z7={} aligned={} used={}\n",
           nodes[0].id, zeros[7], (raw64 as int) & 63, arena.bytesUsed());

    arena.reset();
    printf("after_reset_used={}\n", arena.bytesUsed());
    return 0;
} // ~Arena() frees all chunks automatically
```

Expected output:

```text
id0=1 z7=0 aligned=0 used=256
after_reset_used=0
```

---

## 4. Under the Hood: `allocBytesAligned` Back-Pointer Layout `Deep Dive` { #under-the-hood }

```text
raw = alloc(size + effAlign + 8):
[ ... leading pad ... | raw_ptr (8B) | aligned user buffer (size B) ... ]
                                      ▲
                      returned to caller (`aligned % effAlign == 0`)
                      freeAligned reads *(aligned - 8) and calls free(raw)
```

Passing `aligned` to plain `free()` corrupts the heap because it skips the stored base pointer.

---

## 5. Safety Pitfalls Checklist `Deep Dive` { #safety-and-pitfalls }

| Pitfall | Risk | Correct Pattern |
| --- | --- | --- |
| `free()` on `allocBytesAligned` | Heap corruption | Always pair with `freeAligned` |
| `free()` on `Arena` pointer | Double free | Let `~Arena()` reclaim chunks |
| Using pointers after `arena.reset()` | Dangling / overwrite | Keep lifetimes inside one phase |
| Assuming `allocArray<T>` is zeroed | Uninitialized bytes on macOS | Use `allocZeroed<T>` / `arenaAllocZeroed<T>` |
| Ignoring `null` from `alloc`/`realloc_bytes` | Null dereference crash | As of `0.2.3`, Linux `mmap` OOM returns `null` uniformly with Windows/macOS (`realloc_bytes` leaves the old buffer intact); check for `null` on critical paths |

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Layer | Zynx API | Release | Ideal Use |
| --- | --- | --- | --- |
| L0/L1 | `alloc` / `realloc_bytes` / `free` | Manual `free` | Minimal C-style control |
| L2 Typed | `allocArray<T>` / `allocZeroed<T>` / `reallocArray<T>` | Manual `free(p as *u8)` | Container internals |
| L2 Aligned | `allocBytesAligned` / `freeAligned` | Manual `freeAligned` | SIMD / cache-line buffers |
| Arena | `Arena` / `arenaAlloc<T>` / `arenaAllocZeroed<T>` | `reset()` / `~Arena()` | Parsers, frames, requests |

### Exercises
1. **Starter**: Allocate `allocZeroed<float>(16)`, confirm every entry is `0.0`, and free it.
2. **Intermediate**: Allocate 50 aligned 64-byte chunks inside `Arena(256)` and observe multi-chunk growth via `bytesUsed()`.
3. **Challenge**: Simulate a 5-frame loop reusing `Arena(1024)` with `arena.reset()` after summing a temp array each frame.

<details>
<summary>Hints (click to expand)</summary>

- `Arena(256)` automatically calls `appendChunk` when a block fills up; `~Arena()` frees the full linked list.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| Typed alloc / zeroed | `allocArray<T>(n)` / `allocZeroed<T>(n)` |
| Resize | `ptr = reallocArray<T>(ptr, newN);` |
| Aligned alloc / free | `p = allocBytesAligned(sz, 64); freeAligned(p);` |
| Arena | `Arena a = Arena(4096); *T p = arenaAlloc<T>(&a, n);` |
| Reset | `a.reset();` |
| Next | [Chapter 15: Reference Counting with Rc<T> and Arc<T>](15-reference-counting-rc-arc.md) |

---

## Supplement: Allocation Contracts & `Arena` Boundaries `Deep Dive` { #supplement-notes }

- **OOM version boundary**: In older `0.2.2`, Linux x64 `mmap` failure could return an invalid address; starting in `0.2.3`, all three targets return `null` uniformly. Always check allocated pointers for `null` in production code (the short demo snippets omit some checks for brevity).
- **`reallocArray` failure**: On `null`, the original buffer remains valid and unfreed—assign to a temporary before replacing `p`.
- **`Arena` rules**: Treat `Arena` as Move-Only. `reset()` and `~Arena()` do **not** run element destructors `~T()`, and chunks stay resident after `reset()`.
- **`count <= 0` / overflow**: `allocArray<T>`/`allocZeroed<T>` return `null` when `count <= 0`; guard `count * sizeof(T)` against overflow.
---

## `v0.6` Preview Addition: `Arena::registerDrop` `Deep Dive` { #v06-preview-arena-drop }

- `Arena` adds `registerDrop(...)` to invoke registered destructor callbacks in **LIFO** order on `reset()` or `~Arena()`.
- Pointers returned from an `Arena` must still never be passed to `free` or dereferenced after `reset()`.
