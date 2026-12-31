# 01 Capstone: Word-Count CLI

> **In one sentence**: Build a self-contained, runnable word-count CLI that passes `--strict` with zero warnings and ties together `std/io/console`, `std/collections/collections`, `std/text/string`, `std/io/io`, `std/core/result`, `try`, and RAII / `defer`. · **Time**: 12 min · **Prereq**: [09 `Option`/`Result` & `try`](../tour/09-option-result-and-try.md) · [12 `defer` & RAII](../tour/12-defer-and-raii.md) · [19 Files, Paths & Processes](../tour/19-files-process-and-time.md)

## 1. Goals and Design Choices

The CLI supports two modes:

- **No arguments**: counts words in a built-in sample text so you can run and verify it immediately;
- **File path argument**: `./wordcount path/to/file.txt` loads the file via `std/io/io::readTextInto` and `try`.

It brings together five idiomatic `v0.8.0-alpha.1` habits:

1. **Zero-warning `--strict`**: every local variable has an explicit type, and `Option`/`Result` values are matched explicitly (no postfix `!!`), avoiding `E0243` and `W0204`.
2. **LIFO destruction order**: `String buf` is declared before `Vec<str> unique` and `HashMap<str, int> counts`. On scope exit, `counts` and `unique` drop before `buf`, so every `str` key borrowed from `buf.view()` stays valid.
3. **`try` propagation**: `loadInput` returns `Result<int, IoError>` and forwards read errors directly with `try`.
4. **Move-Only pointer borrowing**: destructor-bearing containers (`String`, `Vec<str>`, `HashMap<str, int>`) trigger `E0248` if copied by value, so helper functions borrow them by `*T`.
5. **Deterministic `defer`**: cleanup runs on both normal and early returns.

## 2. Complete Runnable Program (`--strict` Clean)

```zynx
// flags: --strict
import "std/collections/collections";
import "std/io/console";
import "std/io/io";
import "std/sys/os";
import "std/core/result";
import "std/text/string";
import "std/collections/vec";

fn loadInput(str path, *String dst) => Result<int, IoError> {
    if path.len == 0 {
        dst.append("zynx builds fast\nzynx stays simple\nfast and simple\n");
        return Result::Ok(dst.len());
    }
    int n = try readTextInto(path, dst);
    return Result::Ok(n);
}

fn isDelim(u8 ch) => bool => ch == 32 || ch == 9 || ch == 10 || ch == 13 || ch == 44 || ch == 46;

fn collectWords(str text, *Vec<str> words) => void {
    int i = 0;
    int start = -1;
    while i < text.len {
        if isDelim(text[i]) {
            if start >= 0 {
                words.push(str_from_parts(&text.ptr[start], i - start));
                start = -1;
            }
        } else if start < 0 {
            start = i;
        }
        i += 1;
    }
    if start >= 0 {
        words.push(str_from_parts(&text.ptr[start], text.len - start));
    }
}

fn countWords(str text, *Vec<str> unique, *HashMap<str, int> counts) => int {
    Vec<str> tokens = Vec<str>();
    collectWords(text, &tokens);
    int total = tokens.len();
    int i = 0;
    while i < total {
        match tokens.get(i) {
            Some(w) => {
                match counts.get(w) {
                    Some(c) => {
                        counts.put(w, c + 1);
                    },
                    None => {
                        counts.put(w, 1);
                        unique.push(w);
                    },
                }
            },
            None => {},
        }
        i += 1;
    }
    return total;
}

fn main() => int {
    String buf = String("");
    Vec<str> unique = Vec<str>();
    HashMap<str, int> counts = HashMap<str, int>(hashStr, eqStr);
    defer println("done.");

    str path = if arg_count() > 1 { arg_get(1) } else { "" };
    match loadInput(path, &buf) {
        Ok(bytes) => {
            int total = countWords(buf.view(), &unique, &counts);
            printf("bytes={} words={} unique={}\n", bytes, total, unique.len());
            int i = 0;
            while i < unique.len() {
                match unique.get(i) {
                    Some(w) => {
                        int c = match counts.get(w) {
                            Some(v) => v,
                            None => 0,
                        };
                        printf("{}: {}\n", w, c);
                    },
                    None => {},
                }
                i += 1;
            }
            return 0;
        },
        Err(e) => {
            eprintln("error: failed to read input file");
            return 1;
        },
    }
}
```

### Build and Run

```text
zynxc build --strict wordcount.zx -o wordcount
./wordcount
```

Output with no arguments:

```text
bytes=51 words=9 unique=6
zynx: 2
builds: 1
fast: 2
stays: 1
simple: 2
and: 1
done.
```

With an input file:

```text
./wordcount README.md
```

## 3. Walkthrough

- **`readTextInto(path, dst)`** (`std/io/io`): composes `try_read_file` with `String.adoptOwned`, transferring heap ownership directly into the RAII `String` so you never call `str_free` manually.
- **`str_from_parts(&text.ptr[start], i - start)`**: zero-copy borrowed slices. Because `buf` lives across all of `main` and is never mutated after `loadInput`, those slices stay valid.
- **`HashMap<str, int>(hashStr, eqStr)`** (`std/collections/collections`): open-addressing map parameterized by explicit hash/equality functions (`hashStr` / `eqStr`). Pairing it with `Vec<str> unique` preserves first-seen order.
- **`defer println("done.")`**: registered at the top of `main`; it runs on both `return 0` and `return 1`, immediately before `counts`, `unique`, and `buf` are dropped in reverse order.

<details>
<summary>Deeper: Promoting to a Multi-File <code>zynx.zm</code> Project</summary>

Split the single file into a standard project layout:

```text
wordcount/
├── zynx.zm
└── src/
    ├── counter.zx    # Exports collectWords / countWords
    └── main.zx       # CLI arguments and output formatting
```

`zynx.zm` (directive manifest; TOML manifests are also supported — see [18 Modules & Packages](../tour/18-modules-and-packages.md)):

```text
module wordcount;
version "0.1.0";
entry "src/main.zx";
```

Build, format-check, and marker-check:

```text
zynxc build --strict -O2 wordcount/zynx.zm -o wordcount/wc
zxfmt --recursive --check wordcount/src
zxdoc --check-markers wordcount/src
```

Natural next extensions:
- **Sort by frequency**: sort an index slice over `unique` by descending `counts.get(w)`.
- **Case folding**: lowercase ASCII `'A'..'Z'` bytes (`+ 32`) in-place inside `buf` with zero extra allocations.
- **`--top N` flag**: parse with `std/text/string::parseInt`, returning exit code `2` on invalid CLI input.
- **JSON output**: serialize totals with `StringBuilder` or `std/text/json` for script pipelines.

</details>

## Next Step

- Put all 7 shipped tools into one workflow → [02 Workflow for All 7 Pure-Zynx Tools](02-toolchain-workflow.md)
- Master diagnostics, exit codes, and backtraces → [03 Debugging, Diagnostics & Backtraces](03-debugging-and-diagnostics.md)
