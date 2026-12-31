# 01 Naming Style, L0–L2 Layering, and Comments

> **In one sentence**: Standardize naming, L0/L1/L2 API layering, the 4 comment forms, and engineering marker tags for new code—while keeping style strictly optional and never a compile error. · **Time**: 10 min · **Prereq**: [Tour of Zynx](../tour/01-console-and-printf.md) or C/Rust/Go experience

## 1. Naming Conventions & Gradual Migration

New code follows these conventions (`std/` and `compiler_zx/` identifiers and doc comments use English):

| Construct | Style | Example |
| --- | --- | --- |
| Locals, params, struct/class fields | `camelCase` | `byteCount`, `readyFlag` |
| Functions, methods | `camelCase` | `readText`, `allocArray` |
| Constants (global `val` / numeric constants) | `UPPER_SNAKE` | `OS_WINDOWS`, `MAX_RETRY` |
| `class` / `interface` / `struct` / `enum` / variants | `PascalCase` | `StringBuilder`, `IoError::NotFound` |
| Generic type parameters | Single uppercase or short `PascalCase` | `T`, `K`, `V`, `Elem` |
| Files / modules | `snake_case` | `std/core/arena`, `lib/zynx_syntax` |
| Diagnostic codes & messages | `E0xxx` / `E1XXX` / `EUXXX` | `E0202`, `EU0A3` |

**Gradual migration**: existing `std/` modules keep `snake_case` aliases alongside newer `camelCase` APIs (for example `atomic_add` and `atomicFetchAdd`) rather than forcing breaking renames, also respecting `std_hash` pinning in `bootstrap.lock`.

> **Design Red Line: Never fail compilation on style by default.** Naming, formatting, raw pointers, `goto`, implicit declarations (outside `--strict`), and `--unchecked` remain valid; style checks are opt-in lint warnings only.

---

## 2. L0 / L1 / L2 Primitive Layering

```mermaid
flowchart TD
    L0["L0: Built-in native primitives (@extern('native'), ~40)"]
    L1["L1: Thin wrappers (1:1 semantics, zero hidden policy)"]
    L2["L2: Ergonomic helpers (Result<T, E> + RAII ownership)"]
    L0 --> L1 --> L2
```

Three rules:

1. **One L2 helper does one common job**: return `Result<T, E>` for recoverable errors and RAII classes for heap ownership instead of forcing callers to manually `free` / `str_free`.
2. **Never hide or remove L0/L1**: developers needing exact C-style control can always call `alloc`, `free`, `realloc_bytes`, `dl_open`, or `linux_syscall6` directly.
3. **Document the contract**: explain in `///` comments which primitives an L2 helper wraps and who owns cleanup; add zero hidden heap allocations.

---

## 3. Four Comment Forms & `///` Doc Sections

| Syntax | Scope | Extracted by `zxdoc`? |
| --- | --- | :---: |
| `// ...` | Line comment: explain **Why**, not What | No |
| `/* ... */` | Block comment: supports **arbitrary nesting** (unclosed reports `E0002`) | No |
| `/// ...` / `/** ... */` | Outer doc comment: **directly above decl, zero blank lines** | **Yes** |
| `//! ...` | Module doc comment: placed at the **top** of the `.zx` file | **Yes** |

**Disambiguation**: `////` (4+ slashes), `/*** ... ***/` (3+ asterisks), and empty `/**/` are treated as plain divider comments, not docs. Putting a blank line between `///` and its declaration triggers a dangling-doc warning in `zxdoc --check`.

### 3.1 Structured Doc Sections

| Heading | When to include |
| --- | --- |
| `# Parameters` | Units, ranges, borrow/transfer semantics when not self-evident |
| `# Returns` | Return contract, sentinel, or ownership transfer |
| `# Traps` | Exit `101` runtime traps or exit `1` `panic` paths |
| `# Safety` | **Required** for `pub` APIs with raw pointers, `--unchecked`, or lifetime preconditions |
| `# Ownership` | **Required** for APIs returning or consuming heap-owned resources |
| `# ABI` | **Required** for `@extern("c")` / `@extern("native")` bindings |
| `# Example` | Compilable ```` ```zynx ```` snippet checked by `zxtest` doctests |

### 3.2 Compilable Example

```zynx
import "std/io/console";
import "std/core/mem";

/// Allocates a zero-initialized array of `count` integers.
///
/// # Parameters
/// - `count`: number of elements (must be > 0).
///
/// # Ownership
/// - Caller owns the returned buffer and must release it with `free(ptr as *u8)`.
///
/// # Safety
/// - Returned pointer indexing is unchecked at runtime.
fn makeZeroedInts(int count) => *int {
    // SAFETY: caller validates count > 0 before indexing the buffer.
    return allocZeroed<int>(count);
}

fn main() => int {
    *int arr = makeZeroedInts(4);
    arr[0] = 42;
    printf("arr[0]={}\n", arr[0]);
    free(arr as *u8);
    return 0;
}
```

Expected output:

```text
arr[0]=42
```

---

## 4. Four Engineering Marker Tags (No Bare `TODO` / `FIXME`)

| Marker | Rule |
| --- | --- |
| `// SAFETY: ...` | Justify why every raw-pointer dereference, `@extern` wrapper, manual `free`/`delete`, or `--unchecked` assumption is sound |
| `// BOOTSTRAP: ...` | Used only in compiler / imported `std/` files to explain `stage0`-compatibility choices |
| `// TODO(phase-X): ...` | **No bare `TODO`**: must carry a roadmap tag checked by `zxdoc --check-markers` and cleared when that phase closes |
| `// FIXME(tag): ...` | **No bare `FIXME`**: must carry a task tag and be cleared when the fix lands |

Everyday commands:

```text
zxfmt --verify src/
zxdoc --check std
zxdoc --check-markers std
zxdoc --symbol Arena::registerDrop std
```

## Next Step

- Decide between copying by value, `*T`, `Arena`, and `Rc`/`Arc` → [02 Value Semantics, Ownership & Move-Only Guide](02-ownership-and-borrowing.md)
