# 16 Layered Memory Control & `Arena::registerDrop`

> **In one sentence**: Manage memory cleanly across L0 (raw bytes) through L2 (typed/aligned helpers and chunked `Arena`), with uniform `null`-on-OOM behavior and `Arena::registerDrop` LIFO callbacks. · **Time**: 10 min · **Prereq**: [15 Raw Pointers, `@repr(C)` Layout & `new`/`delete`](15-pointers-and-layout.md)

## 1. Your First `Arena` + `registerDrop`

For batch workloads (AST nodes, protocol frames, scratch graphs), `std/core/arena::Arena` gives O(1) bump allocation and single-pass teardown on scope exit — plus optional `registerDrop` callbacks when entries hold external resources:

```zynx
import "std/io/console";
import "std/core/arena";

struct Item {
    int id;
}

fn onDrop(*u8 raw) => void {
    *Item it = raw as *Item;
    printf("drop Item({})\n", it.id);
}

fn main() => int {
    Arena arena = Arena(1024);
    *Item a = arenaAllocZeroed<Item>(&arena, 1);
    a.id = 1;
    arena.registerDrop(a as *u8, onDrop);

    *Item b = arenaAlloc<Item>(&arena, 1);
    b.id = 2;
    arena.registerDrop(b as *u8, onDrop);

    printf("used={}B\n", arena.bytesUsed());
    return 0;
}
```

Output:

```text
used=16B
drop Item(2)
drop Item(1)
```

**Try it**: call `arena.reset();` right before `return 0;` and print `arena.bytesUsed()` again — callbacks fire immediately in LIFO order, usage drops to `0`, and existing chunks stay allocated for reuse.

## 2. The L0–L2 Memory Ladder

| Layer | APIs (`std/core/mem` / `std/core/arena`) | Contract |
| --- | --- | --- |
| **L0 Raw** | `alloc`, `realloc_bytes`, `copy_bytes`, `free`, `str_free`, `str_from_parts` | `free(null)` is safe; `str_free` is only for heap-owned `str` |
| **L2 Typed** | `zeroBytes`, `allocArray<T>`, `allocZeroed<T>`, `reallocArray<T>` | Scales by `sizeof(T)`; returns `null` when `count <= 0` |
| **L2 Aligned / Slice** | `allocBytesAligned` / `freeAligned`, `sliceFromParts<T>` | Pair `allocBytesAligned` with `freeAligned` (**never** `free`) |
| **L2 Region** | `Arena`, `arenaAlloc<T>`, `arenaAllocZeroed<T>`, `registerDrop`, `reset` | Bump allocation, LIFO drops, automatic scope cleanup |

> **Uniform OOM contract**: across Windows x64, Linux x64 (`mmap`), and macOS ARM64, allocation primitives return **`null`** on out-of-memory instead of aborting — check for `null` on critical paths.

### 2.1 Typed, Aligned, and `sliceFromParts<T>`

```zynx
import "std/io/console";
import "std/core/mem";

fn main() => int {
    *int nums = allocZeroed<int>(4);
    if nums == null { return 1; }
    nums[0] = 10;
    nums[3] = 40;
    []int view = sliceFromParts<int>(nums, 4);
    printf("slice=({}, {})\n", view[0], view[3]);

    nums = reallocArray<int>(nums, 6);
    if nums != null {
        free(nums as *u8);
    }

    *u8 aligned = allocBytesAligned(64, 64);
    if aligned != null {
        zeroBytes(aligned, 64);
        printf("aligned64={}\n", ((aligned as int) & 63) == 0);
        freeAligned(aligned);
    }
    return 0;
}
```

Output:

```text
slice=(10, 40)
aligned64=true
```

### 2.2 `Arena::registerDrop` Rules

- Zero cost when unused (`this.drops` stays `null`).
- Each call prepends a node to a singly linked list, executing callbacks in strict **LIFO** order on `reset()` or `~Arena()` before freeing chunks.
- Never pass arena-allocated pointers to `free`, and never dereference them after `reset()` or scope exit.

## 3. Common Compiler Errors

### 3.1 Using `Arena` After Move (`E0252`)

```zynx
// expect-error: E0252
import "std/core/arena";

fn badPass(Arena a) => int => a.bytesUsed();

fn main() => int {
    Arena arena = Arena(512);
    int n = badPass(arena);
    return n + arena.bytesUsed(); // E0252: use of moved value 'arena'
}
```

**Fix**: pass `*Arena` (`fn goodPass(*Arena a) => int => a.bytesUsed();`).

### 3.2 `registerDrop` Requires a Bare Function Pointer (`E0217`)

`registerDrop` expects `fn(*u8) => void` (no capturing closure environment):

```zynx
// expect-error: E0217
import "std/core/arena";

fn main() => int {
    int tag = 1;
    Arena arena = Arena(512);
    *u8 p = arena.allocBytes(16, 8);
    fn(*u8) => void cb = (*u8 ptr) => void { int t = tag; };
    arena.registerDrop(p, cb);
    return 0;
}
```

**Fix**: use a non-capturing function or lambda and store any state inside the struct pointed to by `ptr`.

## 4. Going Deeper

<details>
<summary>Under the hood: <code>allocBytesAligned</code> back-pointer and <code>Arena</code> chunks</summary>

```text
allocBytesAligned(size, align):
  alloc(size + effAlign + 8)
  [ raw ... | raw_ptr (8 B) @ aligned-8 | aligned user buffer (size B) ]
                                          ^ returned to caller; freeAligned reads aligned-8 and frees raw
```

- `effAlign` clamps to a minimum of `8`; passing an aligned pointer to `free` instead of `freeAligned` corrupts heap metadata.
- `Arena` clamps `defaultBlockSize` to a minimum of `256` bytes and appends a new chunk sized `max(defaultBlockSize, size + effAlign)` whenever the current chunk fills up.
- Unlike individual `alloc`/`free` calls, `Arena` amortizes allocations whose lifetimes end together; prefer stack values or `Rc<T>`/`Arc<T>` for long-lived independent objects.

</details>

## 5. Exercises

1. **Basic**: allocate 5 ints with `allocArray<int>(5)`, fill in squares, print via `sliceFromParts<int>`, and release with `free(ptr as *u8)`.
   <details><summary>Hint</summary>`allocArray` leaves memory uninitialized, so write every slot before reading.</details>
2. **Intermediate**: run two rounds of `arenaAllocZeroed<int>` separated by `arena.reset()` and print `bytesUsed()` before and after.
   <details><summary>Hint</summary>`reset()` rewinds `used` to `0` while keeping allocated chunks for reuse.</details>
3. **Challenge**: register 3 structs with `registerDrop`, call `reset()`, register 2 more, and verify both LIFO teardown waves.
   <details><summary>Hint</summary>Wave 1 fires inside `reset()`; wave 2 fires inside `~Arena()`.</details>

## 6. Cheat Sheet & Next Step

| API | Purpose & matching release |
| --- | --- |
| `alloc` / `realloc_bytes` / `copy_bytes` | L0 bytes; release with `free` (`str_free` for heap `str`) |
| `allocArray<T>` / `allocZeroed<T>` / `reallocArray<T>` | L2 typed; release with `free(ptr as *u8)` |
| `allocBytesAligned` / `freeAligned` | L2 aligned; **must** be paired |
| `Arena` / `arenaAlloc<T>` / `registerDrop` | Region bump allocator; `reset()`/`~Arena()` runs LIFO drops |

- **Next**: [17 Reference Counting `Rc` / `Arc` & `Weak`](17-rc-arc-and-weak.md)
