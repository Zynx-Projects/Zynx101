# Glossary (Plain-Language Reference)

[Home](../index.en.md) | [Chapter 0: Quick Start](00-quick-start.md) | [Appendix A: Grammar & CLI](appendix-a-grammar-and-cli.md)

Quick lookup for unfamiliar terms. Every entry gives **one plain-language sentence + common pitfall + link to the chapter that covers it in depth**.

---

## Basics & Toolchain { #basics-and-toolchain }

- **Compiler**{ #compiler }: Translates `.zx` text files ahead of time into machine code your CPU executes directly (no interpreter loop). See [Chapter 1](01-first-program.md).
- **Native Binary**{ #native-binary }: The output `.exe` / ELF / Mach-O executable that runs directly on the OS without Python or a JVM. See [Chapter 1](01-first-program.md).
- **Standard Library (`std/`)**{ #std-dir }: Pure Zynx `.zx` files shipped alongside `zynxc` providing `println`, file I/O, collections, and networking (not baked into the compiler core). See [Chapter 1](01-first-program.md), [Chapter 18](18-modules-manifests-and-packages.md).
- **Exit Code**{ #exit-code }: An integer returned to your shell when a program stops (`0` = ok, `1` = build error or panic, `101` = runtime trap like out-of-bounds, divide-by-zero, or failed `!!`). See [Chapter 1](01-first-program.md).
- **`PATH`**{ #path }: The list of folders your OS searches for commands; adding the folder containing `zynxc` lets you run `zynxc` from any directory. See [Chapter 0](00-quick-start.md).
- **`stage0` Seed Compiler**{ #stage0 }: A prebuilt older `zynxc` used only to rebuild the compiler from source; learners writing Zynx programs do not need it. See [Installing Zynx](../index.en.md#install).
- **UTF-8 BOM**{ #bom }: Three hidden bytes some Windows editors prepend to files; the CLI strips them automatically, though BOM-less UTF-8 is recommended. See [Chapter 1](01-first-program.md).
- **Scope**{ #scope }: A region inside `{ ... }`; local variables declared inside stop being valid (and RAII values clean up) when leaving `}`. See [Chapter 2](02-values-types-and-expressions.md), [Chapter 12](12-defer-and-raii-lifetime.md).

---

## Types & Abstraction { #types-and-abstraction }

- **Type Inference**{ #type-inference }: Lets you write `x = 42;` or `val n = 10;` while the compiler deduces `int`; signatures and some generics still require explicit annotations. See [Chapter 2](02-values-types-and-expressions.md).
- **Fixed-Width Type**{ #fixed-width }: Numeric types with guaranteed byte sizes (`i32` is always 4 bytes, `u8` always 1 byte) for predictable cross-platform layouts and binary protocols. See [Chapter 3](03-fixed-width-and-casts.md).
- **Enum / Sum Type (`enum`)**{ #enum }: A type representing one of several named variants (such as `Ok(value)` or `Err(error)`), each optionally carrying a payload. See [Chapter 5](05-enums-match-and-any.md).
- **Exhaustive `match`**{ #match }: Branching over an `enum` where the compiler refuses to build if any variant is missing. See [Chapter 5](05-enums-match-and-any.md).
- **Boxed `any`**{ #any }: A 24-byte container that temporarily holds any value; you inspect/unwrap its dynamic type when reading it back. See [Chapter 5](05-enums-match-and-any.md).
- **`Option<T>` and `Result<T, E>`**{ #option-result }: Explicit types for "maybe missing" (`Some`/`None`) and "may fail with an error" (`Ok`/`Err`), replacing null pointers and exceptions. See [Chapter 6](06-option-result-and-try.md).
- **`try` and `!!`**{ #try-unwrap }: `try expr` returns early on `None`/`Err`; `expr!!` asserts it is present/ok and immediately exits with code `101` otherwise. See [Chapter 6](06-option-result-and-try.md).
- **Generics**{ #generics }: Parameterizing functions or types by `<T>` (e.g. `Vec<int>`, `Vec<str>`) so one definition works across types. See [Chapter 8](08-generics-and-monomorphization.md).
- **Monomorphization**{ #monomorphization }: Generating a dedicated compiled copy of a generic function/type for each concrete type you actually use—zero runtime boxing, larger binary if overused. See [Chapter 8](08-generics-and-monomorphization.md).
- **Overload**{ #overload }: Multiple functions sharing a name, distinguished by parameter types or count and resolved at compile time. See [Chapter 7](07-functions-overloads-and-ergonomics.md).

---

## Memory, Pointers & Ownership { #memory-and-ownership }

- **Stack & Heap**{ #stack-heap }: The stack is fast fixed-size automatic storage per function call; the heap is OS-requested memory that can grow dynamically and must be freed. See [Chapter 9](09-structs-pointers-and-layout.md), [Chapter 14](14-memory-alloc-and-arena.md).
- **Raw Pointer (`*T`)**{ #raw-pointer }: Just a numeric memory address with no length or bounds checks—C semantics where bad indexes crash or corrupt memory. See [Chapter 9](09-structs-pointers-and-layout.md).
- **Slice (`[]T` / `str`)**{ #slice }: A view pairing a pointer with a length (and capacity for `[]T`); indexing checks bounds at runtime. See [Chapter 10](10-slices-strings-and-utf8.md).
- **Fat Pointer**{ #fat-pointer }: A pointer carrying extra metadata (16B or 24B): `str` has `{ptr, len}`, closure `Fn` has `{code_ptr, env_ptr}`, and interfaces have `{data, itable}`. See [Chapter 10](10-slices-strings-and-utf8.md), [Chapter 11](11-closures-and-scope-helpers.md), [Chapter 13](13-classes-interfaces-and-oop.md).
- **Shallow Copy**{ #shallow-copy }: Copying a struct duplicates pointer address bytes so both copies point at the **same memory**—mutating one affects both and freeing twice crashes. See [Chapter 9](09-structs-pointers-and-layout.md), [Value Semantics Table](../index.en.md#value-semantics-move-only-types).
- **Dangling Pointer**{ #dangling-pointer }: An address pointing to memory that was already freed or went out of scope; reading or writing it is undefined behavior. See [Chapter 9](09-structs-pointers-and-layout.md), [Chapter 12](12-defer-and-raii-lifetime.md).
- **Alignment & `@repr(C)`**{ #alignment }: CPUs prefer multi-byte fields at aligned addresses (inserting padding bytes between fields); `@repr(C)` locks C-compatible layout for interop. See [Chapter 9](09-structs-pointers-and-layout.md), [Chapter 20](20-ffi-and-c-abi.md).
- **Move-Only**{ #move-only }: Types owning heap buffers/handles (`Vec`, `String`, `Arena`, etc.); the compiler does not yet reject value copies, so always share via `*T` pointer to prevent double-free. See [Value Semantics Table](../index.en.md#value-semantics-move-only-types).
- **`Arena` (Bump Allocator)**{ #arena }: Allocates large chunks once, hands out small pieces by advancing an offset, and frees everything in one pass—fast, but skips element destructors. See [Chapter 14](14-memory-alloc-and-arena.md).
- **`Rc<T>` & `Arc<T>`**{ #rc-arc }: Reference-counted shared ownership wrappers (`Rc` single-threaded, `Arc` atomic/cross-thread); always clone with `.share()`, never plain assignment. See [Chapter 15](15-reference-counting-rc-arc.md).

---

## Resources, OOP & Diagnostics { #resources-oop-diagnostics }

- **LIFO (Last-In, First-Out)**{ #lifo }: Like a stack of plates—the last `defer` or local resource created in a block runs its cleanup first when leaving scope. See [Chapter 12](12-defer-and-raii-lifetime.md).
- **`defer`**{ #defer }: Schedules a cleanup statement to run when exiting the current block (including `return`/`try`). Note: traps (`101`) and `panic` exit immediately without running `defer`. See [Chapter 12](12-defer-and-raii-lifetime.md).
- **RAII**{ #raii }: Binding resource ownership to an object's lifetime so its destructor frees memory or handles automatically on scope exit. See [Chapter 12](12-defer-and-raii-lifetime.md), [Chapter 13](13-classes-interfaces-and-oop.md).
- **Destructor (`~Class()`)**{ #destructor }: Method run automatically when a class value goes out of scope or is `delete`d. See [Chapter 13](13-classes-interfaces-and-oop.md).
- **vtable**{ #vtable }: A hidden table of method pointers attached to polymorphic classes so `Base*` calls invoke `override` implementations at runtime (non-polymorphic classes have no vtable). See [Chapter 13](13-classes-interfaces-and-oop.md).
- **Closure (`Fn`)**{ #closure }: A function value that captures surrounding variables (`val` copied, mutable boxed into a shared heap cell; escaping `this` warns `W0202`). See [Chapter 11](11-closures-and-scope-helpers.md).
- **Diagnostics (`E0xxx` / `W0xxx` / `EUxxx`)**{ #diagnostics }: `E0xxx` = compiler error, `W0xxx` = warning (e.g. `W0201`–`W0204`), `EUxxx` = user-defined `@error` contract diagnostic. See [Chapter 23](23-diagnostics-and-capstone.md), [Appendix B](appendix-b-errors-and-stdlib-matrix.md).
- **`try { ... }` block expression (`0.4.0`)**{ #try-block }: Groups multiple `try` calls into one `Result`-valued block; `Err` short-circuits only the block (running block-local `defer`/destructors), while the tail value wraps in `Ok`. See [Chapter 6](06-option-result-and-try.md).
- **`@dep` and `@bind` (`0.5.0`)**{ #dep-bind }: `@dep("pkg")` gates a function on a hard dependency (`E0246` if called when missing); `@bind("pkg")` prioritizes a package for unqualified name lookup (soft standalone, or `@bind("local")` to suppress `W0203`). See [Chapter 18](18-modules-manifests-and-packages.md).
- **Undefined Behavior (UB)**{ #ub }: Stepping outside language guarantees (double-free, dangling pointer, data race), where results range from crashes to silent corruption. See [Chapter 9](09-structs-pointers-and-layout.md), [Chapter 21](21-concurrency-threads-and-async.md).
---

## `v0.6` Preview Terms { #v06-preview-terms }

- **`@allow("copy")`**: opts a `~Class()` type back into value copying or closure capture, suppressing default error `E0248`. { #allow-copy }
- **`where` constraint**: contextual generic bound (`Eq`/`Ord`/`Copy`/`interface`), adding zero reserved keywords; violations emit `E0249`. { #where-bound }
- **`Weak<T>` / `ArcWeak<T>`**: non-owning weak handle for breaking reference cycles via lock-free `upgradeBox()`. { #weak-ref }
- **`ZIR`**: Zynx's flat-pool block-parameter SSA IR (opt-in `--zir` / `--emit=zir`, supporting x86-64 and ARM64 scalars `i64`/`bool`/`f64`/`void`). { #zir }
- **`LSRA`**: Linear Scan Register Allocation used by `ZIR` across target register pools. { #lsra }
- **`Poll<T>` / `Reactor`**: stackless `async`/`await` poll result (`Ready(T)` / `Pending`) and `std/poll`-backed single-threaded event reactor. { #reactor }
- **`.zp` / `ZPX1` / `ZXA1`**: offline deterministic source library package format (`target_id = 0` header + normalized archive with `CHECKSUMS`). { #zp-format }
