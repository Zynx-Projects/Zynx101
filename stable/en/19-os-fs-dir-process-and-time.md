# Chapter 19: Files, Directories, Paths, Processes and Time

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 18](18-modules-manifests-and-packages.md).
- **Goals**:
  1. Perform `Result`-based file I/O via `std/io` backed by RAII `String` (no manual `str_free`).
  2. Traverse directories, manage trees, and join paths with `std/dir` and `std/path`.
  3. Query CLI args, env vars, OS/arch IDs, launch subprocesses (`ProcessOutput`), and measure monotonic nanoseconds.

---

## 2. Core Model: L1 Primitives vs L2 RAII Helpers `Core` { #core-model }

| Module | L1 Primitive | L2 Recommended (RAII + `Result`) |
| --- | --- | --- |
| `std/fs` / `std/io` | `read_file` / `write_file` / `try_read_file` | `readTextInto` / `writeText` / `appendText` |
| `std/dir` | `dir_open` / `read_dir` + `dir_entries_free` | `dir_list` / `mkdir_all` / `remove_dir_all` |
| `std/path` | — | `path_is_abs` / `path_basename` / `path_dirname` / `path_ext` / `path_join` |
| `std/process` | `run_capture` / `run_capture_clean` | `proc_run` / `ProcessOutput` + `runProcessInto` |
| `std/os` | `arg_count` / `arg_get` / `env_get` / `os_id` / `arch_id` | `arg_or` / `env_or` / `panic` / `panicCode` |
| `std/time` | `clock_monotonic_ns()` | Elapsed `t2 - t1` |

> Ownership rule: `arg_get` and `env_get` return **borrowed** process-lifetime strings (never `str_free`). `try_read_file`, `read_dir`, and `run_capture` return **owned** heap allocations.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: `std/os`, `std/path`, and `std/time`

```zynx
import "std/console";
import "std/os";
import "std/path";
import "std/time";

fn main() => int {
    int t0 = clock_monotonic_ns();

    str osName = if os_id() == OS_WINDOWS {
        "windows"
    } else if os_id() == OS_LINUX {
        "linux"
    } else if os_id() == OS_MACOS {
        "macos"
    } else {
        "unknown"
    };
    str archName = if arch_id() == ARCH_X64 { "x64" } else { "arm64" };
    printf("platform={}-{} args={}\n", osName, archName, arg_count());

    str p = path_join("src/core", "main.zx");
    defer str_free(p);
    printf("join={} dir={} base={} ext={} abs={}\n",
           p, path_dirname(p), path_basename(p), path_ext(p), path_is_abs(p));

    int dtNs = clock_monotonic_ns() - t0;
    printf("elapsed_ns={}\n", dtNs);
    return 0;
}
```

Expected output (sample — `platform` and `elapsed_ns` vary by host):

```text
platform=windows-x64 args=1
join=src/core/main.zx dir=src/core base=main.zx ext=zx abs=false
elapsed_ns=38300
```

### Example 2: `std/io` and `std/process::runProcessInto`

```zynx
import "std/console";
import "std/io";
import "std/dir";
import "std/os";
import "std/path";
import "std/process";
import "std/string";

fn main() => int {
    str baseTmp = env_or("TEMP", env_or("TMP", "."));
    str testDir = path_join(baseTmp, "zynx101_ch19_demo");
    str testFile = path_join(testDir, "note.txt");
    defer str_free(testDir);
    defer str_free(testFile);

    if mkdir_all(testDir) {
        match writeText(testFile, "hello ") {
            Ok(_) => {},
            Err(_) => printf("write failed\n"),
        }
        match appendText(testFile, "world\n") {
            Ok(_) => {},
            Err(_) => printf("append failed\n"),
        }

        String buf = String("");
        match readTextInto(testFile, &buf) {
            Ok(n) => printf("read {} bytes: {}", n, buf.view()),
            Err(_) => printf("read failed\n"),
        }

        remove_dir_all(testDir);
    }

    ProcessOutput out = ProcessOutput();
    match runProcessInto("echo ok", &out) {
        Ok(rc) => printf("proc rc={} out={}", rc, out.stdout.view()),
        Err(_) => printf("spawn failed\n"),
    }
    return 0;
}
```

Expected output (varies by local directory state; creates and cleans up a temporary folder).

### Example 3: `std/time` Monotonic Clock & RFC3339 Formatting (`0.4.0`)

Use `monotonicNs()` for elapsed timing and `unixToUtcDateTime` + `formatRfc3339` for UTC timestamps (free the returned `str` with `str_free`):

```zynx
import "std/console";
import "std/mem";
import "std/time";

fn main() => int {
    int t0 = monotonicNs();
    DateTime dt = unixToUtcDateTime(0, 0);
    str iso = formatRfc3339(dt);
    int t1 = monotonicNs();
    printf("epoch={} mono_ok={}\n", iso, t1 >= t0);
    str_free(iso);
    return 0;
}
```

Expected output:

```text
epoch=1970-01-01T00:00:00Z mono_ok=true
```

---

## 4. Under the Hood & Notes `Deep Dive` { #under-the-hood }

- `try_read_file` checks `file_size(path)` first so missing files are distinguishable from empty files.
- `is_dir`/`is_file` do not follow symlinks; always call `defer dir_entries_free(&entries);` for `read_dir`/`dir_list`.
- `run_capture_clean` clears `PATH=""` for hermetic builds.
- `panicCode("EU0A3", "msg")` prints `error[EU0A3]: msg` to stderr and exits `1` without running `defer`/destructors.
- `zynxc run` does not forward user CLI arguments—build first when testing `arg_get`.

---

## 5. Exercises & Cheat Sheet `Core` { #errors-and-cheat-sheet }

1. **Starter**: Print `arg_get(0..arg_count())` from a built binary.
2. **Intermediate**: Walk `.` and count files vs directories (`defer dir_entries_free(&entries);`).
3. **Challenge**: Measure 100 `String::append` calls with `clock_monotonic_ns()`.

| Action | Syntax |
| --- | --- |
| Read text (RAII) | `String s = String(""); readTextInto(path, &s);` |
| Write / append | `writeText(path, txt)` / `appendText(path, txt)` |
| OS constants | `OS_LINUX=1`, `OS_WINDOWS=2`, `OS_MACOS=3` |
| Subprocess (RAII) | `ProcessOutput out = ProcessOutput(); runProcessInto(cmd, &out);` |
| Next | [Chapter 20: C ABI, Link Outputs and std/ffi Dynamic Loading](20-ffi-and-c-abi.md) |

---

## Supplement: Platform Caveats & `dir_list` Signature `Deep Dive` { #supplement-notes }

- **Windows `env_get` leak**: Never call `str_free` on `env_get`; on POSIX it borrows the env block, while on **Windows each call allocates an internal UTF-8 buffer that leaks if polled repeatedly**. `env_or` cannot distinguish unset vs empty string.
- **`path_join` ownership warning**: `path_join(a, b)` allocates a new heap string **only when both `a` and `b` are non-empty**; otherwise it returns the other input verbatim (do not `str_free` a literal).
- **`try_read_file` & `remove_dir_all`**: Zero-length unreadable files may still look like empty success under `try_read_file`; `remove_dir_all` does **not** follow symlinks (`std/dir.zx`).
- **Command execution**: Windows uses `CreateProcessA`; Linux uses `execve` (no spaces) or `/bin/sh -c` (with spaces); macOS uses `/bin/sh -c`. Never interpolate untrusted input.
- **`dir_list` return type**: Returns `Result<DirEntries, IoError>`; release `Ok(entries)` with `dir_entries_free(&entries)`.
