# 19 Files, Directories, Paths, Processes & Time

> **In one sentence**: Survey `std/io/fs`, `std/io/io`, `std/io/dir`, `std/io/path`, `std/sys/os`, `std/sys/process`, and `std/time/time` in one page, including every cross-platform string ownership rule. · **Time**: 12 min · **Prereq**: [18 Modules, TOML `.zm`, `alias::Type` & `ZXA1` `.zp`](18-modules-and-packages.md)

## 1. Your First RAII File + Timestamp Program

The L2 helpers in `std/io/io` (`writeText`, `appendText`, `readTextInto`) pair with `std/text/string::String` so you never call `str_free` manually:

```zynx
import "std/io/console";
import "std/io/fs";
import "std/io/io";
import "std/core/result";
import "std/text/string";
import "std/time/time";

fn main() => int {
    int t0 = monotonicNs();
    str path = "zynx101_tour19_demo.txt";
    match writeText(path, "hello ") {
        Ok(n) => {},
        Err(e) => { return 1; },
    }
    match appendText(path, "zynx\n") {
        Ok(n) => {},
        Err(e) => { return 1; },
    }
    String buf = String("");
    match readTextInto(path, &buf) {
        Ok(n) => printf("read {} bytes: {}", n, buf.view()),
        Err(e) => { return 1; },
    }
    remove_file(path);
    int dt = monotonicNs() - t0;
    printf("elapsed_ok={}\n", dt >= 0);
    return 0;
}
```

Output:

```text
read 11 bytes: hello zynx
elapsed_ok=true
```

**Try it**: swap `readTextInto` for `std/io/fs::try_read_file(path)` (destructuring `(bool, str)` and calling `str_free(content)`) to contrast L0 and L2 ergonomics.

## 2. Seven System Modules at a Glance

### 2.1 `std/io/fs`, `std/io/dir`, and `std/io/path`

- **`std/io/fs`**: `read_file`, `write_file`, `append_file`, `file_exists`, `file_size`, `remove_file`, `rename_file`, `try_read_file`, `try_file_size`. Because `read_file` returns `""` for both empty files and errors, prefer `try_read_file` or `std/io/io::readTextInto`.
- **`std/io/dir`**: `is_dir`, `is_file`, `is_symlink` (**`is_dir`/`is_file` do not follow symlinks**), `mkdir`, `mkdir_all`, `rmdir`, `remove_dir_all`, `getcwd`, `chdir`, `read_dir` (release with `dir_entries_free(&entries)`), `dir_list`.
- **`std/io/path`**: `path_is_abs`, `path_basename`, `path_dirname`, `path_ext`, `path_join`. **`path_join` returns a heap-owned `str`** when joining two non-empty parts — free it with `str_free`.

```zynx
import "std/io/console";
import "std/io/path";
import "std/core/mem";

fn main() => int {
    str joined = path_join("docs/tour", "19-files.md");
    printf("joined={} base={} ext={} dir={}\n",
        joined, path_basename(joined), path_ext(joined), path_dirname(joined));
    str_free(joined);
    return 0;
}
```

Output:

```text
joined=docs/tour/19-files.md base=19-files.md ext=md dir=docs/tour
```

### 2.2 `std/sys/os`: Cross-Platform Environment Ownership

- Platform constants & queries: `OS_LINUX`, `OS_WINDOWS`, `OS_MACOS`, `ARCH_X64`, `ARCH_ARM64`, `os_id()`, `arch_id()`.
- Args & commands: `arg_count()`, `arg_get(i)`, `arg_or(i, fallback)`, `run_cmd(cmd)`, `exit_proc(code)`, `panic(msg)`, `panicCode(code, msg)`.
- **`env_get(name)` (borrowed — never `str_free`)**:
  - Linux x64: zero-alloc borrow directly from `envp`.
  - Windows x64: **spinlock-cached** process-lifetime UTF-8 buffer so repeated polls never leak.
- **`env_get_owned(name)` / `envGetOwned(name)` (heap-owned — call `str_free` only when non-empty)**: returns the static literal `""` when unset, so **always guard `if owned.len > 0 { str_free(owned); }`**.

```zynx
import "std/io/console";
import "std/sys/os";
import "std/core/mem";

fn main() => int {
    str missing = env_get("ZYNX101_NO_SUCH_VAR");
    str owned = env_get_owned("ZYNX101_NO_SUCH_VAR");
    printf("os={} missing_len={} owned_len={}\n", os_id(), missing.len, owned.len);
    if owned.len > 0 { str_free(owned); }
    return 0;
}
```

Output (Windows reports `os_id() == 2`, Linux `1`, macOS `3`):

```text
os=2 missing_len=0 owned_len=0
```

### 2.3 `std/sys/process`: Output Capture & RAII `ProcessOutput`

- Low-level: `run_capture(cmd) => (int, str, str)` and `run_capture_clean(cmd)` (clears child `PATH`); caller releases both strings with `str_free`.
- L2 RAII: `ProcessOutput` + `runProcessInto(cmd, &out)` moves `stdout`/`stderr` into owning `String` fields freed automatically on scope exit:

```zynx
import "std/io/console";
import "std/sys/os";
import "std/sys/process";
import "std/core/result";

fn main() => int {
    str cmd = if os_id() == OS_WINDOWS { "cmd /c echo hi-zynx" } else { "/bin/sh -c 'printf hi-zynx'" };
    ProcessOutput out = ProcessOutput();
    match runProcessInto(cmd, &out) {
        Ok(rc) => printf("rc={} len_pos={}\n", rc, out.stdout.len() > 0),
        Err(e) => println("spawn failed"),
    }
    return 0;
}
```

Output:

```text
rc=0 len_pos=true
```

### 2.4 `std/time/time`: Monotonic Clock, Wall Clock & UTC RFC 3339

```zynx
import "std/io/console";
import "std/time/time";
import "std/core/mem";

fn main() => int {
    DateTime epoch = unixToUtcDateTime(0, 123456789);
    str s1 = formatRfc3339(epoch);
    str s2 = formatRfc3339Ns(epoch);
    printf("{}\n{}\n", s1, s2);
    str_free(s1);
    str_free(s2);
    printf("wall_ok={}\n", wallClockUnixSec() > 0);
    return 0;
}
```

Output:

```text
1970-01-01T00:00:00Z
1970-01-01T00:00:00.123456789Z
wall_ok=true
```

> `formatRfc3339` and `formatRfc3339Ns` return heap-owned `str` — release them with `str_free`. `unixToUtcDateTime` uses Howard Hinnant's civil-from-days algorithm (handles leap years and pre-1970 dates without OS `gmtime`).

## 3. Common Errors & Ownership Pitfalls

### 3.1 Using `ProcessOutput` After Move (`E0252`)

```zynx
// expect-error: E0252
import "std/sys/process";

fn takeOut(ProcessOutput p) => int => p.exitCode;

fn main() => int {
    ProcessOutput out = ProcessOutput();
    int rc = takeOut(out);
    return rc + out.exitCode; // E0252: use of moved value 'out'
}
```

**Fix**: pass `*ProcessOutput` (matching `runProcessInto(cmd, &out)`).

### 3.2 Forgetting `dir_entries_free` or Misusing `str_free`

- Skipping `dir_entries_free(&entries)` leaks every filename string and the backing array.
- **Never** pass `env_get`, `arg_get`, string literals, or `String.view()` to `str_free` (see the [Ownership Decision Tree](../effective/02-ownership-and-borrowing.md)).

## 4. Going Deeper

<details>
<summary>Under the hood: Platform implementations of <code>std/time/time</code> and <code>std/io/dir</code></summary>

| Module | Linux x64 | Windows x64 | macOS ARM64 |
| --- | --- | --- | --- |
| `monotonicNs` | `@extern("native")` | `@extern("native")` | `@extern("native")` |
| `wallClock*` | `linux_syscall6(SYS_clock_gettime)` | `kernel32.dll` `GetSystemTimeAsFileTime` | `libSystem` `clock_gettime` |
| `env_get` | Zero-alloc `envp` borrow | Spinlock-cached UTF-8 buffer | Process-lifetime borrow |
| `is_dir`/`is_file` | Does not follow symlinks | Does not follow symlinks | Does not follow symlinks |

</details>

## 5. Exercises

1. **Basic**: enumerate `.` with `std/io/dir::read_dir(".")`, print the entry count, and release via `dir_entries_free(&entries)`.
   <details><summary>Hint</summary>Check `ok, entries = read_dir(".");` before iterating `entries.len`.</details>
2. **Intermediate**: combine `path_join`, `writeText`, and `readTextInto` to round-trip a temp config file.
   <details><summary>Hint</summary>Call `str_free` on the non-empty joined path returned by `path_join`.</details>
3. **Challenge**: benchmark inserting 10,000 ints into `Vec<int>` with `monotonicNs()`, and print `wallClockNs()` formatted as RFC 3339 nanoseconds.
   <details><summary>Hint</summary>`unixToUtcDateTime(ns / NS_PER_SEC, ns % NS_PER_SEC)`.</details>

## 6. Cheat Sheet & Next Step

| Module | Recommended APIs | Returned `str` ownership |
| --- | --- | --- |
| `std/io/fs` | `try_read_file`, `write_file`, `remove_file` | `try_read_file` heap-owned (`str_free`) |
| `std/io/io` | `readTextInto`, `writeText`, `appendText` | Managed by RAII `String` |
| `std/io/dir` | `read_dir` + `dir_entries_free`, `is_dir`/`is_symlink` | Release `DirEntries` explicitly |
| `std/io/path` | `path_join`, `path_basename`, `path_dirname`, `path_ext` | `path_join` (both non-empty) heap-owned |
| `std/sys/os` | `env_get` / `env_get_owned`, `os_id`, `arg_get` | `env_get` borrowed; `env_get_owned` owned |
| `std/sys/process` | `run_capture`, `ProcessOutput` + `runProcessInto` | `runProcessInto` auto-freed |
| `std/time/time` | `monotonicNs`, `wallClock*`, `unixToUtcDateTime`, `formatRfc3339*` | `formatRfc3339*` heap-owned |

- **Next**: [20 Concurrency, `Channel<T>`, `std/sync/poll` & `async`/`await`](20-concurrency-and-async.md)
