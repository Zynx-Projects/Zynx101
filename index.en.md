# Zynx101

[中文](index.md) | [English](index.en.md) | [Playground](playground/index.html) | [SUMMARY](SUMMARY.md) | [Packages](en/packages/index.md) | [Glossary](en/reference/glossary.md)

**Systems programming tutorial for Zynx `v0.7.1`** (CC-BY-4.0): small runnable examples first, plain explanations second. You only need `zynxc` and its sibling `std/` folder (38 `.zx` modules / 13,827 lines; 49 files with `.zm`) — no LLVM, GCC, or Rust required — or just open the built-in browser WebAssembly Playground to try things out.

[Start Building in 3 Minutes →](en/get-started/01-install.md){ .zynx-cta-primary } [Open Playground](playground/index.html){ .zynx-cta-secondary } [Take the Tour](en/tour/01-console-and-printf.md){ .zynx-cta-secondary }

Quick links: [Create Your First Module](en/get-started/03-first-module.md) · [Effective Zynx](en/effective/01-style-and-layering.md) · [`v0.6.0 → v0.7.x` Migration](en/reference/v06-to-v07-migration.md) · [WASM & 32-Bit Targets](en/guides/05-wasm-and-32bit.md) · [FAQ](en/reference/faq.md)

---

## Five-Track Curriculum { #tracks }

Whether you are new to GC-free systems programming or coming from C, Rust, or Go, jump straight into the track that fits you:

| Track | Pages | Time | Best For | Start |
| --- | :---: | --- | --- | --- |
| **1. Get Started** | 3 | 15 min | Install all 7 tools, run Hello World, build a multi-file module with an offline `.zp` package | [01 Install](en/get-started/01-install.md) |
| **2. Tour of Zynx** | 22 | 8–10 hr | Learn every core feature in strict dependency order: syntax, errors, RAII, memory, `async`/`await`, net, FFI, and `@asm` | [01 Console & `printf`](en/tour/01-console-and-printf.md) |
| **3. Effective Zynx** | 5 | 2 hr | Idiomatic engineering: naming & layering, Move-Only (`E0248`) decisions, error strategy, unsafe boundaries, and `ZIR`/opt tuning | [01 Style & Layering](en/effective/01-style-and-layering.md) |
| **4. Guides & Packages** | 5 + 26 | As needed | Word-count CLI capstone, 7-tool workflow, debugging checklist, crypto/rand recipes, WASM & 32-bit targets, and 8 official `.zp` packages (overview / basics / advanced each) | [Guides](en/guides/01-capstone-wordcount-cli.md) · [Packages](en/packages/index.md) |
| **5. Reference** | 8 | Lookup | Glossary, 43 keywords/grammar/CLI, `E0001`–`E0416` & 38-module overview, less common syntax, internals, `v0.5 → v0.6` & `v0.6 → v0.7.x` migrations, FAQ | [Grammar & CLI](en/reference/grammar-and-cli.md) |

---

## Fast Track (8 Steps to a Working CLI) { #fast-track }

Prefer to ship something small before reading all 22 Tour lessons? Follow this path:

1. [Install the 7 shipped tools](en/get-started/01-install.md)
2. [Hello World & execution model](en/get-started/02-hello-world.md)
3. [Console & `printf`](en/tour/01-console-and-printf.md)
4. [Variables, primitives & literals](en/tour/02-variables-and-primitives.md)
5. [Control flow & expression blocks](en/tour/04-control-flow.md)
6. [Functions, defaults, named args & destructuring](en/tour/05-functions-and-ergonomics.md)
7. [Structs & `this` extensions](en/tour/06-structs-and-methods.md) → [Slices & strings](en/tour/07-slices-and-strings.md)
8. [`Option`/`Result` & `try`](en/tour/09-option-result-and-try.md) → [Files, paths & processes](en/tour/19-files-process-and-time.md) → [Word-count CLI capstone](en/guides/01-capstone-wordcount-cli.md)

---

## `v0.7.1` Value Semantics & Move-Only Cheat Sheet { #value-semantics }

Upfront honesty: Zynx has **no** Rust-style borrow checker and no implicit copy constructors. Types with `~Class()` allow a single move guarded by a runtime `drop_flag` (reusing a moved binding fails with **`E0252`**), and capturing one by value in a closure without `@allow("copy")` fails with **`E0248`**. Raw `*T` pointers follow C rules — keeping them valid is still on you.

| Type | Copy / Pass / Capture | Cleanup / Drop | Rule |
| --- | --- | --- | --- |
| `int` / `u8` / `i8`–`u64` / `f32` / `float` / `bool` / POD `struct` | Deep value copy | None | Copy freely |
| `struct` containing raw `*T` | **Shallow copy** (address only) | None | Prevent dangling pointers and double `free` |
| `str` (16B `{ptr, len}`) | Shallow slice view | No auto-free | Distinguish borrowed (literals, `arg_get`, `env_get`, `String.view()`) from heap-owned (`read_file`/`try_read_file`/`str + str`/`json_get_str`/`env_get_owned`) |
| `[]T` (24B `{ptr, len, cap}`) | Shallow slice header | No auto-free | `!!` only checks `ptr != null` |
| `Fn(...) => R` (16B closure fat ptr) | Shared `{code_ptr, env_ptr}` | **Atomic RC + per-lambda `drop_fn`** | Mutable captures box into a shared cell; escaping `this` fails with **`E0254`**; capturing a destructor type without `@allow("copy")` errors **`E0248`** |
| Types with `~Class()` (`String`/`StringBuilder`/`Vec<T>`/`Deque<T>`/`RingBuf<T>`/`HashMap<K, V>`/`Arena`/`Reactor`/`Channel<T>`/`Poller`/`TcpStream`/`TcpListener`/`UdpSocket`/`Lock`) | **Single move (`drop_flag` prevents double-free); reuse errors `E0252`, capture/copy errors `E0248`** | Containers & `Channel` call `dropInPlace<T>`; `Arena::registerDrop` runs LIFO callbacks | Pass by `*T` pointer or share via `Rc<T>`/`Arc<T>` |
| `Rc<T>` / `Arc<T>` | **Must call `Rc<T>(r.share())` / `Arc<T>(a.share())`** | **`dropInPlace<T>` recursive drop** at count 0; **`Weak<T>`/`ArcWeak<T>`** included | Reusing a moved `Rc<T>` fails with `E0252`; no cycle collector |

---

## How This Tutorial Is Built { #about }

- **Code First**: Start with a 10–20 line self-contained example, then unpack the interesting lines in plain prose.
- **Checked Error Examples**: Negative snippets use `// expect-error:` verified by `scripts/check_docs.{ps1,sh}`, so docs stay honest as the compiler evolves.
- **Current Behavior First**: Body pages focus on how `v0.7.1` behaves today; upgrade notes live in the [Migration Guide](en/reference/v06-to-v07-migration.md) and [older v0.5 → v0.6 notes](en/reference/v05-to-v06-migration.md).
- **Optional Deep Dives**: ABI layouts, internals, and C/Rust/Go comparisons sit inside collapsible `<details>` sections — easy to skip on a first read, handy when you want the details.

---

## License & Links { #license }

This tutorial is licensed under [CC-BY-4.0](LICENSE). The Zynx compiler and standard library are dual-licensed under `MIT OR Apache-2.0`, with compiled outputs explicitly exempt (no attribution required).

- [Zynx Compiler](https://github.com/Zynx-Projects/Zynx) · [Official Packages (Zynx-Packages)](https://github.com/Zynx-Projects/Zynx-Packages) · [Releases](https://github.com/Zynx-Projects/Zynx/releases) · [Report an Issue](https://github.com/Zynx-Projects/Zynx101/issues)
