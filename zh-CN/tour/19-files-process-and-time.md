# 19 文件、目录、路径、进程与时间

> **一句话定位**：一页掌握 `std/io/fs`、`std/io/io`、`std/io/dir`、`std/io/path`、`std/sys/os`、`std/sys/process` 与 `std/time/time` 的 L0–L2 实用 API 及跨平台字符串所有权契约。 · **预计耗时**：12 分钟 · **前置**：[18 模块、TOML .zm、alias::Type 与 ZXA1 .zp](18-modules-and-packages.md)

## 1. 第一个 RAII 文件读写 + 时间戳示例

L2 封装 `std/io/io`（`writeText` / `appendText` / `readTextInto`）与 `std/text/string::String` 配合，无需手动调用 `str_free`：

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

输出：

```text
read 11 bytes: hello zynx
elapsed_ok=true
```

**动手试一试**：把 `readTextInto` 换成 `std/io/fs::try_read_file(path)`（返回 `(bool, str)` 并在使用完后 `str_free(content)`），比较 L0 与 L2 的所有权心智负担。

## 2. 七大系统模块速览

### 2.1 `std/io/fs`、`std/io/dir` 与 `std/io/path`

- **`std/io/fs`**：`read_file`、`write_file`、`append_file`、`file_exists`、`file_size`、`remove_file`、`rename_file`、`try_read_file`、`try_file_size`。`read_file` 对空文件与错误都返回空串，推荐优先使用 `try_read_file` 或 `std/io/io::readTextInto`。
- **`std/io/dir`**：`is_dir`、`is_file`、`is_symlink`（**`is_dir`/`is_file` 不跟随符号链接**）、`mkdir`、`mkdir_all`、`rmdir`、`remove_dir_all`、`getcwd`、`chdir`、`read_dir`（返回 `(bool, DirEntries)`，用完调用 `dir_entries_free(&entries)`）、`dir_list`。
- **`std/io/path`**：`path_is_abs`、`path_basename`、`path_dirname`、`path_ext`、`path_join`。**`path_join` 拼接两个非空路径时返回堆所有权 `str`**，使用完调用 `str_free`。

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

输出：

```text
joined=docs/tour/19-files.md base=19-files.md ext=md dir=docs/tour
```

### 2.2 `std/sys/os`：环境变量跨平台所有权契约

- 平台常量与查询：`OS_LINUX`、`OS_WINDOWS`、`OS_MACOS`、`ARCH_X64`、`ARCH_ARM64`、`os_id()`、`arch_id()`。
- 参数与命令：`arg_count()`、`arg_get(i)`、`arg_or(i, fallback)`、`run_cmd(cmd)`、`exit_proc(code)`、`panic(msg)`、`panicCode(code, msg)`。
- **`env_get(name)`（借用，禁止 `str_free`）**：
  - Linux x64：直接借用进程 `envp`（**零分配**）。
  - Windows x64：使用**自旋锁保护的进程级缓存**复用 UTF-8 缓冲，避免重复轮询泄漏。
- **`env_get_owned(name)` / `envGetOwned(name)`（堆所有权，非空结果用完须 `str_free`）**：变量缺失时返回静态字面量 `""`，**务必先判断 `owned.len > 0` 再调用 `str_free(owned)`**。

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

输出（Windows 平台 `os_id() == 2`，Linux `1`，macOS `3`）：

```text
os=2 missing_len=0 owned_len=0
```

### 2.3 `std/sys/process`：捕获输出与 RAII `ProcessOutput`

- 低层：`run_capture(cmd) => (int, str, str)` 与 `run_capture_clean(cmd)`（清空子进程 `PATH`），返回的两个堆字符串须手动 `str_free`。
- L2 RAII：`ProcessOutput` + `runProcessInto(cmd, &out)` 自动把 `stdout`/`stderr` 转交给 `String` 字段，离开作用域自动释放：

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

输出：

```text
rc=0 len_pos=true
```

### 2.4 `std/time/time`：单调时钟、墙钟与 UTC RFC 3339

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

输出：

```text
1970-01-01T00:00:00Z
1970-01-01T00:00:00.123456789Z
wall_ok=true
```

> `formatRfc3339` / `formatRfc3339Ns` 返回堆所有权 `str`，使用完务必调用 `str_free`；`unixToUtcDateTime` 使用 Howard Hinnant 纯算法，支持闰年与 1970 年前日期且不依赖 OS `gmtime`。

## 3. 常见编译错误与所有权陷阱

### 3.1 `String` 与 `ProcessOutput` 移动后复用（`E0252`）

```zynx
// expect-error: E0252
import "std/sys/process";

fn takeOut(ProcessOutput p) => int => p.exitCode;

fn main() => int {
    ProcessOutput out = ProcessOutput();
    int rc = takeOut(out);
    return rc + out.exitCode; // E0252：use of moved value 'out'
}
```

**修复**：改为传指针 `*ProcessOutput`（与 `runProcessInto(cmd, &out)` 保持一致）。

### 3.2 `read_dir` 目录条目未释放或误用 `str_free`

- 忘记调用 `dir_entries_free(&entries)` 会泄漏每条文件名和 `entries.data` 数组。
- **切勿**对 `env_get`、`arg_get`、字符串字面量或 `String.view()` 调用 `str_free`（详见 [有效所有权决策树](../effective/02-ownership-and-borrowing.md)）。

## 4. 深入原理

<details>
<summary>深入：<code>std/time/time</code> 与 <code>std/io/dir</code> 的跨平台实现摘要</summary>

| 模块 | Linux x64 | Windows x64 | macOS ARM64 |
| --- | --- | --- | --- |
| `monotonicNs` | `@extern("native")` | `@extern("native")` | `@extern("native")` |
| `wallClock*` | `linux_syscall6(SYS_clock_gettime)` | `kernel32.dll` `GetSystemTimeAsFileTime` | `libSystem` `clock_gettime` |
| `env_get` | 零分配借用 `envp` | 自旋锁保护进程级 UTF-8 缓存 | 借用进程环境 |
| `is_dir`/`is_file` | 不跟随符号链接 | 不跟随符号链接 | 不跟随符号链接 |

</details>

## 5. 动手练习

1. **基础**：用 `std/io/dir::read_dir(".")` 遍历当前目录，打印条目数并正确调用 `dir_entries_free(&entries)`。
   <details><summary>提示</summary>先检查解构的 `ok, entries = read_dir(".");` 为 `true`。</details>
2. **进阶**：结合 `path_join`、`writeText` 和 `readTextInto` 在临时目录写入并读回一个配置文件。
   <details><summary>提示</summary>记得对 `path_join` 返回的非空拼接字符串调用 `str_free`。</details>
3. **挑战**：用 `monotonicNs()` 测量一段 `Vec<int>` 插入 10000 个元素的耗时，并把 `wallClockNs()` 格式化成 RFC 3339 纳秒时间戳打印。
   <details><summary>提示</summary>`unixToUtcDateTime(ns / NS_PER_SEC, ns % NS_PER_SEC)`。</details>

## 6. 速查表与下一站

| 模块 | 推荐 API | 返回 `str` 所有权 |
| --- | --- | --- |
| `std/io/fs` | `try_read_file`、`write_file`、`remove_file` | `try_read_file` 堆拥有（需 `str_free`） |
| `std/io/io` | `readTextInto`、`writeText`、`appendText` | `String` RAII 自动管理 |
| `std/io/dir` | `read_dir` + `dir_entries_free`、`is_dir`/`is_symlink` | `DirEntries` 需显式释放 |
| `std/io/path` | `path_join`、`path_basename`、`path_dirname`、`path_ext` | `path_join`（双方非空）堆拥有 |
| `std/sys/os` | `env_get` / `env_get_owned`、`os_id`、`arg_get` | `env_get` 借用；`env_get_owned` 堆拥有 |
| `std/sys/process` | `run_capture`、`ProcessOutput` + `runProcessInto` | `runProcessInto` 自动管理 |
| `std/time/time` | `monotonicNs`、`wallClock*`、`unixToUtcDateTime`、`formatRfc3339*` | `formatRfc3339*` 堆拥有 |

- **下一站**：[20 并发、`Channel<T>`、`std/sync/poll` 与 `async`/`await`](20-concurrency-and-async.md)
