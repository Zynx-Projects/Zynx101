# Chapter 10: Slices, UTF-8 Strings and Ownership

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 9](09-structs-pointers-and-layout.md).
- **Goals**:
  1. Distinguish bounds-checked slices `[]T` (24B) from unchecked pointers `*T` (8B).
  2. Understand `str` (16B `{ *u8 ptr, int len }`) as a UTF-8 **byte view**, not a character count.
  3. Tell borrowed (note: on Windows `env_get` allocates an internal UTF-8 buffer that leaks on repeated calls) `str` values apart from heap-owned `str` values that require `str_free` or `String.adoptOwned`.
  4. Prefer RAII `std/string::String` and `StringBuilder` to eliminate manual string frees.

> **New terms in this chapter**: [Slice](glossary.md#slice) · [Fat pointer](glossary.md#fat-pointer) · [Move-Only](glossary.md#move-only)

---

## 2. Core Model: Three Pointer-Like Layouts `Core` { #core-model }

```text
*T    (8B) : [ ptr ]                                   no length, unchecked
[]T   (24B): [ ptr (8B) | len (8B) | cap (8B) ]        bounds-trapping (101)
str   (16B): [ ptr (8B) | len (8B) ]                   UTF-8 byte view (no cap)
```

| `str` source | Ownership | Free required? |
| --- | --- | --- |
| String literal `"hello"` | Static read-only segment | **Never `str_free`!** |
| `std/os::arg_get` / `env_get` | Borrowed process-lifetime | **Never `str_free`!** |
| `String.view()` / `StringBuilder.view()` | Borrowed internal buffer | **Never `str_free`!** |
| `str_from_parts(ptr, len)` | Mirrors `ptr` | Mirrors `ptr` |
| `read_file` / `try_read_file` / `read_line` | Heap-owned by caller | `str_free(s)` or `String.adoptOwned(s)` |
| `run_capture` / `run_capture_clean` | Heap-owned stdout/stderr | `str_free` or use `runProcessInto` |

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Slice Literals and `sliceFromParts`

```zynx
import "std/console";
import "std/mem";

fn sumSlice([]int xs) => int {
    int acc = 0;
    for (val x : xs) {
        acc += x;
    }
    return acc;
}

fn main() => int {
    []int nums = [10, 20, 30, 40];
    []int empty = []; // explicit type required (otherwise E0203)
    printf("nums_len={} sum={} empty_len={}\n", nums.len, sumSlice(nums), empty.len);

    *int raw = allocArray<int>(3);
    raw[0] = 5;
    raw[1] = 6;
    raw[2] = 7;
    []int view = sliceFromParts<int>(raw, 3);
    printf("view_sum={}\n", sumSlice(view));
    free(raw as *u8);
    return 0;
}
```

Expected output:

```text
nums_len=4 sum=100 empty_len=0
view_sum=18
```

### Example 2: UTF-8 Byte Length vs Scalar Count

```zynx
import "std/console";
import "std/string";

fn countUtf8Chars(str s) => int {
    int count = 0;
    int i = 0;
    while i < s.len {
        int b = s[i] as int;
        if (b & 0xC0) != 0x80 {
            count += 1;
        }
        i += 1;
    }
    return count;
}

fn main() => int {
    str zh = "你好Z";
    printf("bytes={} chars={}\n", zh.len, countUtf8Chars(zh)); // bytes=7 chars=3

    str padded = "  zynx lang  \n";
    str trimmed = str_trim(padded);
    printf("trimmed='{}' starts={} ends={} has={}\n",
           trimmed,
           str_starts_with(trimmed, "zy"),
           str_ends_with(trimmed, "ng"),
           str_contains(trimmed, "x l"));
    return 0;
}
```

Expected output:

```text
bytes=7 chars=3
trimmed='zynx lang' starts=true ends=true has=true
```

### Example 3: RAII `String` (Recommended)

```zynx
import "std/console";
import "std/string";

fn main() => int {
    String s = String("hello");
    s.append(", ");
    s.append("Zynx ");
    s.appendInt(2026);
    s.appendByte(33);
    printf("len={} text={}\n", s.len(), s.view());

    s.clear();
    printf("empty={}\n", s.isEmpty());
    return 0;
}
```

Expected output:

```text
len=17 text=hello, Zynx 2026!
empty=true
```

> Safety note: `s.view()` is invalidated by subsequent `append`/`adoptOwned` reallocations or when `s` leaves scope.

### Example 4: `std/string` Helpers (`0.4.0`)

`0.4.0` added `indexOf`, `split`, `join` (with `Vec::asSlice()`), `replace`, `parseInt`, `parseFloat`, and `formatFloat`. `join`, `replace`, and `formatFloat` return heap-owned `str` values that must be released with `str_free`:

```zynx
import "std/console";
import "std/mem";
import "std/result";
import "std/string";
import "std/vec";

fn main() => int {
    int pos = indexOf("hello zynx", "zynx");
    Vec<str> parts = Vec<str>();
    split("a,b,c", ",", &parts);
    str joined = join(parts.asSlice(), "|");
    str swapped = replace("hi old", "old", "new");
    str ftxt = formatFloat(3.14159, 2);
    int n = 0;
    match parseInt(" -42 ") {
        Ok(v) => { n = v; },
        Err(_) => {},
    }
    printf("pos={} joined={} swapped={} n={} f={}\n", pos, joined, swapped, n, ftxt);
    str_free(joined);
    str_free(swapped);
    str_free(ftxt);
    return 0;
}
```

Expected output:

```text
pos=6 joined=a|b|c swapped=hi new n=-42 f=3.14
```

---

## 4. Under the Hood & Traps `Deep Dive` { #under-the-hood }

- **`str + str` allocates on the heap** (free non-empty results with `str_free`; prefer `String`/`StringBuilder` in loops).
- `str == str` and slice equality compare contents byte-by-byte.
- Out-of-bounds `slice[i]` or `s[i]` traps with exit code **`101`** unless built with `--unchecked`.
- Single-byte ASCII char literals (`'a'`, default `u8`) are supported since `0.5.0`; Unicode `'\u{...}'` and raw strings (`r"..."`) are not supported.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0203]: empty slice literal requires explicit type context
```
- Annotate explicitly: `[]u8 empty = [];`.
- Never pass literals or `env_get` results to `str_free` or `String.adoptOwned`.

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Concept | Zynx `0.5.0` | Rust | C |
| --- | --- | --- | --- |
| Borrowed view | `str` (16B) | `&str` | `const char*` |
| Owned buffer | `std/string::String` | `String` | `char*` + `free` |
| Indexing unit | `u8` byte | Byte slice | `char` |

### Exercises
1. **Starter**: Build `"row-0,row-1,row-2,row-3"` using `String` and print its length and text.
2. **Intermediate**: Implement `strEqualIgnoreAsciiCase(str a, str b) => bool`.
3. **Challenge**: Write `splitFirstByte(str s, u8 sep) => (bool, str, str)` with zero heap allocation via `str_from_parts`.

<details>
<summary>Hints (click to expand)</summary>

- Split at index `i` using `str_from_parts(s.ptr, i)` and `str_from_parts(&s.ptr[i + 1], s.len - i - 1)`.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| Slices | `[]int a = [1, 2];` / `[]u8 e = [];` |
| Wrap raw pointer | `sliceFromParts<T>(ptr, count)` |
| Owned string | `String s = String("a"); s.append("b");` |
| Adopt heap `str` | `s.adoptOwned(ownedStr);` |
| Helpers | `str_starts_with` / `str_ends_with` / `str_contains` / `str_trim` |
| Next | [Chapter 11: Closures, this Extension Functions and std/scope](11-closures-and-scope-helpers.md) |

---

## `str + str`, Ownership & Slice Boundaries `Deep Dive` { #supplement-notes }

- **`str + str` IS supported**: Concatenation calls the runtime helper and returns a **newly heap-allocated owned `str`** (free non-empty results with `str_free`). Prefer `String` / `StringBuilder` inside loops.
- **`str_trim` is borrowed**: Returns a slice view into the input string—do **not** `str_free` it.
- **`String` is Move-Only**: Copying a `String` by value causes double-free (no explicit copy constructor yet); pass `*String` or borrow `.view()`.
- **Slices**: No `s[1..3]` sub-slice syntax and no built-in slice append (use `Vec<T>`). `read_file` cannot distinguish empty files from read errors—prefer `try_read_file` / `fs_read_file`.
- **UTF-8 counting**: `countUtf8Chars` counts Unicode code points (not grapheme clusters) and does not validate malformed UTF-8.
