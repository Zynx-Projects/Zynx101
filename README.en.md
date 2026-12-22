# Zynx101

[中文](README.md) | [English](README.en.md) | [SUMMARY](SUMMARY.md)

**Zynx101** is a **fully standalone, self-contained** deep-dive tutorial for Zynx `0.2.3` (CC-BY-4.0). It requires no frontend build toolchain and no external main-repository links, taking you from your first binary to **memory byte layouts, monomorphization, RAII/LIFO cleanup, lock-free atomics, raw syscall networking, C ABI trampolines, and compiler optimization case studies**.

## What Makes This Tutorial Different

- **Not just “how to type it”, but “what happens underneath”**: every chapter pairs core principles, ASCII/Mermaid memory diagrams, step-by-step execution traces, compiler perspectives, and design comparisons (vs C / Rust / Kotlin).
- **Complete coverage of Zynx `0.2.3`**: **6 parts, 24 chapters, and 4 self-contained reference appendices** covering all 43 keywords, fixed-width types, `@repr(C)`, generics, `try`, `!!`, default/named args, `this` extension functions, `Fn` closures, OOP/vtable, `Arena`, `Rc`/`Arc`, `Deque`/`RingBuf`/`BitSet`/`HashMap`, `Complex`/`Matrix`, `std/ffi`, `std/net`, `zxdoc` conventions, and the `matmul_1024` speedup investigation.
- **Verified code examples**: includes `scripts/check_docs.{ps1,sh}` to compile every complete ```` ```zynx ```` block, verify 1:1 bilingual parity, and guard against broken links.

## Complete Contents (English)

### Part I: Foundations & Value Model
1. [Chapter 1: First Program and Execution Model](en/01-first-program.md)
2. [Chapter 2: Values, Primitive Types, Literals and Expressions](en/02-values-types-and-expressions.md)
3. [Chapter 3: Fixed-Width Numeric Types, Casts and Bitwise Ops](en/03-fixed-width-and-casts.md)
4. [Chapter 4: Control Flow, Expression Blocks and `goto` Rules](en/04-control-flow-and-expressions.md)

### Part II: Type System & Abstraction
5. [Chapter 5: Enums, Exhaustive `match` and Boxed `any`](en/05-enums-match-and-any.md)
6. [Chapter 6: `Option<T>`, `Result<T, E>`, `try` and `!!`](en/06-option-result-and-try.md)
7. [Chapter 7: Functions, Overloads, Variadics, Default/Named Args and Destructuring](en/07-functions-overloads-and-ergonomics.md)
8. [Chapter 8: Generics and Compile-Time Monomorphization](en/08-generics-and-monomorphization.md)
9. [Chapter 9: Structs, Raw Pointers, Alignment and `@repr(C)`](en/09-structs-pointers-and-layout.md)
10. [Chapter 10: Slices, UTF-8 Strings and Ownership](en/10-slices-strings-and-utf8.md)

### Part III: Resources, OOP & Functional Patterns
11. [Chapter 11: Closures, `this` Extension Functions and `std/scope`](en/11-closures-and-scope-helpers.md)
12. [Chapter 12: `defer` and Deterministic RAII Cleanup](en/12-defer-and-raii-lifetime.md)
13. [Chapter 13: Classes, Interfaces, Polymorphism and `new`/`delete`](en/13-classes-interfaces-and-oop.md)

### Part IV: Memory, Collections & Math
14. [Chapter 14: Layered Memory Control, Alignment and `Arena`](en/14-memory-alloc-and-arena.md)
15. [Chapter 15: Reference Counting with `Rc<T>` and `Arc<T>`](en/15-reference-counting-rc-arc.md)
16. [Chapter 16: Generic Collections and JSON](en/16-collections-and-json.md)
17. [Chapter 17: Math, Complex Numbers and `Matrix`](en/17-math-complex-and-matrix.md)

### Part V: Modules, OS, Concurrency & Networking
18. [Chapter 18: Modules, `.zm` Manifests and `.zp` Packages](en/18-modules-manifests-and-packages.md)
19. [Chapter 19: Files, Directories, Paths, Processes and Time](en/19-os-fs-dir-process-and-time.md)
20. [Chapter 20: C ABI, Link Outputs and `std/ffi` Dynamic Loading](en/20-ffi-and-c-abi.md)
21. [Chapter 21: Concurrency, Atomics, Threads and Cooperative Executor](en/21-concurrency-threads-and-async.md)
22. [Chapter 22: Cross-Platform TCP/UDP Networking and HTTP Parsing](en/22-networking-with-std-net.md)

### Part VI: Engineering & Toolchain
23. [Chapter 23: Diagnostics, Debugging Methodology and Capstone CLI](en/23-diagnostics-and-capstone.md)
24. [Chapter 24: Standalone Toolchain, Style Guide and `zxdoc`](en/24-toolchain-style-and-docs.md)

### Appendices (Self-Contained)
- [Appendix A: Grammar, Keywords, Precedence and CLI Reference](en/appendix-a-grammar-and-cli.md)
- [Appendix B: Complete Error Codes and Stdlib Matrix](en/appendix-b-errors-and-stdlib-matrix.md)
- [Appendix C: Less Common Syntax and C-Style Freedom](en/appendix-c-less-common-syntax.md)
- [Appendix D: `0.2.3` Compiler Internals and Performance Case Study](en/appendix-d-internals-and-perf.md)

## Verifying Examples Locally

Requires a local `zynxc` (`0.2.3`) binary and matching `std/` directory:

```powershell
# Windows
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>"

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>"
```

## License

Licensed under [CC-BY-4.0](LICENSE).
