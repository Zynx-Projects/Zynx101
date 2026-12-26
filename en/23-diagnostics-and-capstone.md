# Chapter 23: Diagnostics, Debugging Methodology and Capstone CLI

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 22](22-networking-with-std-net.md).
- **Goals**:
  1. Navigate Zynx's three-tier diagnostic code architecture (`E0XXX` / `E1XXX` / `EUXXX`) and `@error`.
  2. Follow a repeatable 4-step debugging workflow (`--strict`, `zxdb`, `zxprof`).
  3. Build a complete **Word Frequency & JSON Reporter CLI** integrating `Arena`, `HashMap`, `String`, `Result`, `try`, `defer`, extension functions, named args, and `std/json`.

---

## 2. Core Model: Three-Tier Error Codes `Core` { #core-model }

| Prefix | Radix | Scope | Typical Exit Code | Status |
| --- | --- | --- | --- | --- |
| **`E0XXX`** | Decimal | `zynxc` compiler diagnostics (`00xx` lex / `01xx` parse / `02xx` sema / `04xx` link) | `1` (CLI usage `2`) | Frozen (no renumbering) |
| **`E1XXX`** | Decimal | Environment & system diagnostics | File I/O `3`, else `1` | Planned (new additions only) |
| **`EUXXX`** | Hex (`EU000`–`EUFFF`) | User-defined diagnostics (`EU` + 3 uppercase hex digits) | Compile `1`; runtime via `panicCode` | **Implemented** |
| **`W0XXX`** | Decimal | `zynxc` compiler warnings (mirrors `E0xxx` ranges, e.g. `W0201`) | Does not fail build (`0`) | **Implemented** |
| **`W1XXX`** | Decimal | Environment & system warnings | Does not fail build (`0`) | Planned (new additions only) |
| **`WUXXX`** | Hex (`WU000`–`WUFFF`) | User-defined warnings (mirrors `EUXXX`) | Does not fail build (`0`) | Planned |

```zynx
// no-compile: emits error[EU0A3]: deprecated module; use v2 at compile time
@error("EU0A3", "deprecated module; use v2");

fn main() => int => 0;
```

At runtime, call `std/os::panicCode("EU0A3", "bad runtime state");`.

---

## 3. 4-Step Debugging Workflow `Core` { #debugging-workflow }

```mermaid
flowchart LR
    S1["1. Check code range"] --> S2["E00xx lex / E01xx parse / E02xx sema / E04xx link"]
    S2 --> S3["2. Enable --strict for typos (E0243)"]
    S3 --> S4["3. Exit 101: bounds / div-by-zero / !!"]
    S4 --> S5["4. Crashes/perf: -g + zxdb or --timings --profile + zxprof"]
```

Exit codes: `0` ok, `1` diagnostic/`panic`/`Result::Err`, `2` CLI usage/target error, `3` I/O failure, **`101`** runtime safety trap.

---

## 4. Capstone: Word Frequency Counter & JSON Reporter `Core` { #hands-on }

```zynx
import "std/console";
import "std/arena";
import "std/collections";
import "std/json";
import "std/option";
import "std/result";
import "std/string";
import "std/time";

struct ReportMeta {
    int totalWords;
    int uniqueWords;
    int elapsedNs;
}

fn isAlphaByte(u8 b) => bool {
    return (b >= 65 && b <= 90) || (b >= 97 && b <= 122);
}

fn isSummaryReady(this ReportMeta m) => bool => m.totalWords >= m.uniqueWords && m.uniqueWords >= 0;

fn countWords(str text, *HashMap<str, int> freq, int minLen = 1) => Result<int, str> {
    if text.len == 0 {
        return Result::Err("empty input");
    }
    int total = 0;
    int i = 0;
    while i < text.len {
        while i < text.len && !isAlphaByte(text[i]) {
            i += 1;
        }
        int start = i;
        while i < text.len && isAlphaByte(text[i]) {
            i += 1;
        }
        int wlen = i - start;
        if wlen >= minLen {
            str word = str_from_parts(&text.ptr[start], wlen);
            int cur = unwrapOr(freq.get(word), 0);
            freq.put(word, cur + 1);
            total += 1;
        }
    }
    return Result::Ok(total);
}

fn buildJsonReport(ReportMeta meta, int zynxCount, int codeCount) => String {
    JsonBuf jb = jb_new();
    defer jb_free(&jb);

    jb_raw(&jb, "{");
    jb_str(&jb, "totalWords"); jb_raw(&jb, ":"); jb_int(&jb, meta.totalWords); jb_raw(&jb, ",");
    jb_str(&jb, "uniqueWords"); jb_raw(&jb, ":"); jb_int(&jb, meta.uniqueWords); jb_raw(&jb, ",");
    jb_str(&jb, "zynx"); jb_raw(&jb, ":"); jb_int(&jb, zynxCount); jb_raw(&jb, ",");
    jb_str(&jb, "code"); jb_raw(&jb, ":"); jb_int(&jb, codeCount); jb_raw(&jb, ",");
    jb_str(&jb, "valid"); jb_raw(&jb, ":"); jb_bool(&jb, meta.isSummaryReady());
    jb_raw(&jb, "}");

    return String(jb_as_str(&jb));
}

fn main() => Result<int, str> {
    int t0 = clock_monotonic_ns();
    Arena scratch = Arena(1024);
    *int marker = arenaAllocZeroed<int>(&scratch, 4);
    marker[0] = 1;

    str sample = "zynx makes native code fast; zynx keeps code simple and zynx stays small.";
    HashMap<str, int> freq = HashMap<str, int>(hashStr, eqStr);

    int total = try countWords(minLen: 2, freq: &freq, text: sample);
    int dtNs = clock_monotonic_ns() - t0;

    ReportMeta meta = ReportMeta {
        totalWords: total,
        uniqueWords: freq.len(),
        elapsedNs: dtNs,
    };
    int cZynx = unwrapOr(freq.get("zynx"), 0);
    int cCode = unwrapOr(freq.get("code"), 0);

    String report = buildJsonReport(meta, cZynx, cCode);
    printf("report={}\n", report.view());
    return Result::Ok(0);
}
```

Expected output:

```text
report={"totalWords":13,"uniqueWords":10,"zynx":3,"code":2,"valid":true}
```

---

## 5. Pitfall & Exercises `Optional` { #exercises }

- Never return `jb_as_str(&jb)` directly from a function that calls `defer jb_free(&jb);`—copy into an owning RAII `String` first as shown above.

1. **Starter**: Lowercase ASCII words into `scratch` (`Arena`) before counting.
2. **Intermediate**: Accept an optional file path via `std/os::arg_or(1, "")` and read it with `std/io::readTextInto`.
3. **Challenge**: Introduce a typo variable in a copy and run `zynxc build --strict` to verify `E0243` + `did you mean`.

---

## 6. Cheat Sheet `Core` { #cheat-sheet }

| Need | Tool / Syntax |
| --- | --- |
| Compile-time user error | `@error("EU0A3", "message");` |
| Runtime user error | `std/os::panicCode("EU0A3", "message");` |
| Catch implicit typos | `zynxc build --strict file.zx` (`E0243`) |
| Profile / debug | `--timings --profile out.zprof` + `zxprof`, `-g` + `zxdb` |
| Next | [Chapter 24: Standalone Toolchain, Style Guide and zxdoc](24-toolchain-style-and-docs.md) |

---

## Capstone Notes `Deep Dive` { #supplement-notes }

- **`@error("EUXXX", ...)`** has been implemented since `0.2.2` (it is an unconditional top-level directive; `E1XXX`/`W1XXX`/`WUXXX` remain planned). The scheme has 3 error prefixes paired with 3 warning prefixes (6 total).
- **`HashMap<str, int>` keys** borrow slices of the source buffer—keep the input alive while querying the map.
- **`totalWords` & tokenization**: Counts only tokens meeting `minLen` using ASCII boundaries (not Unicode word segmentation).
---

## `v0.6` Preview Update: `E0248`–`E0250` & Exit-Code-3 Write Diagnostics `Deep Dive` { #v06-preview-diags }

- **`E0248`**: copying or capturing a type with `~Class()` without `@allow("copy")` (upgraded from `W0205`).
- **`E0249`**: generic type argument violates a contextual `where T: Bound` constraint.
- **`E0250`**: unsupported `async fn` / `.await` position (`async fn main`, generic `async fn`, `.await` outside `async fn`, nested `defer`, binding/returning a `void` async call).
- All compiler write failures now share exit code **`3`** and `error: failed to write <kind> '<path>'`.
