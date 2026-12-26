# 第 19 课：文件系统、目录、路径、进程与时间

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 18 课](18-modules-manifests-and-packages.md)。
- **本课目标**：
  1. 掌握 `std/io` 的 L2 `Result` 文件读写（配合 RAII `String`，告别手动 `str_free`）与底层 `std/fs` 原语。
  2. 学会用 `std/dir`、`std/path` 安全地遍历目录、创建/清理目录树与拼接跨平台路径。
  3. 掌握 `std/os`（命令行参数、环境变量、OS/架构检测、`panicCode`）、`std/process`（`ProcessOutput` + `runProcessInto`）与 `std/time::clock_monotonic_ns()`。

---

## 2. 核心原理：L0/L1/L2 分层覆盖系统交互 `必学` { #core-model }

| 模块 | L1 底层原语（直接映射运行时） | L2 推荐封装（RAII + `Result`） |
| --- | --- | --- |
| `std/fs` / `std/io` | `read_file` / `write_file` / `try_read_file` | `readTextInto` / `writeText` / `appendText` |
| `std/dir` | `dir_open` / `dir_next_raw` / `read_dir` + `dir_entries_free` | `dir_list` / `mkdir_all` / `remove_dir_all` |
| `std/path` | — | `path_is_abs` / `path_basename` / `path_dirname` / `path_ext` / `path_join` |
| `std/process` | `run_capture` / `run_capture_clean` | `proc_run` / `ProcessOutput` + `runProcessInto` |
| `std/os` | `arg_count` / `arg_get` / `env_get` / `os_id` / `arch_id` | `arg_or` / `env_or` / `panic` / `panicCode` |
| `std/time` | `clock_monotonic_ns()` | 单调纳秒差 `t2 - t1` |

> **记住跨平台所有权规则**：
>
> - **`arg_get` 与 `env_get` 绝不能传给 `str_free`！**（已知缺陷：POSIX 返回环境块借用指针；**Windows 下 `env_get` 每次调用内部会分配 UTF-8 缓冲且无法释放，循环轮询会泄漏**。）
> - **`path_join(a, b)`**：仅当 `a`、`b` **均非空**时返回新堆缓冲（需 `str_free`）；任一为空时直接返回另一原串，切勿误释放字面量！
> - `try_read_file`、`read_dir`、`run_capture` 返回拥有型堆资源（用完需释放）。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：`std/os`、`std/path` 与 `std/time`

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
    defer str_free(p); // path_join 返回堆分配字符串
    printf("join={} dir={} base={} ext={} abs={}\n",
           p, path_dirname(p), path_basename(p), path_ext(p), path_is_abs(p));

    int dtNs = clock_monotonic_ns() - t0;
    printf("elapsed_ns={}\n", dtNs);
    return 0;
}
```

预计输出（示例，`platform` 与 `elapsed_ns` 随宿主与运行时刻变化）：

```text
platform=windows-x64 args=1
join=src/core/main.zx dir=src/core base=main.zx ext=zx abs=false
elapsed_ns=38300
```

### 示例 2：`std/io` 安全读写与 `std/process::runProcessInto`

```zynx
import "std/console";
import "std/io";
import "std/dir";
import "std/os";
import "std/path";
import "std/process";
import "std/string";

fn main() => int {
    // 优先使用环境变量 TEMP/TMP，避免硬编码系统只读路径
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

        // L2 推荐写法：读取进 RAII String，自动释放，无需 str_free
        String buf = String("");
        match readTextInto(testFile, &buf) {
            Ok(n) => printf("read {} bytes: {}", n, buf.view()),
            Err(_) => printf("read failed\n"),
        }

        remove_dir_all(testDir);
    }

    // 检查子进程运行（ProcessOutput 同样自动释放 stdout/stderr）
    ProcessOutput out = ProcessOutput();
    match runProcessInto("echo ok", &out) {
        Ok(rc) => printf("proc rc={} out={}", rc, out.stdout.view()),
        Err(_) => printf("spawn failed\n"),
    }
    return 0;
}
```

预计输出：（随本地目录状态变化；示例会创建并清理临时目录，请勿在重要目录直接运行。）

### 示例 3：`std/time` 单调时钟与 RFC3339 格式化（`0.4.0`）

`monotonicNs()` 用于测量耗时，`unixToUtcDateTime` + `formatRfc3339` 用于生成 UTC ISO-8601 时间戳（返回堆拥有 `str`，需 `str_free`）：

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

预计输出：

```text
epoch=1970-01-01T00:00:00Z mono_ok=true
```

---

## 4. 底层原理与平台差异 `深入` { #under-the-hood }

- **`read_file` 为何需要 `try_read_file` / `readTextInto`**：底层 `read_file` 在文件为空和多数错误情况下都返回空串；`try_read_file` 先查 `file_size(path)`（不存在时 `< 0`）再读文件，消除了常见歧义。
- **`std/dir` 的符号链接行为**：`is_dir` 和 `is_file` **不会**跟随符号链接（防止递归删除误穿系统目录）；`read_dir` 返回的 `DirEntries` 必须调用 `dir_entries_free(&entries)` 逐项释放！
- **`run_capture_clean`**：将子进程环境的 `PATH` 置空，专门用于构建/自举脚本等需要防止隐式查找外部工具链的场景。
- **`panicCode`**：`std/os::panicCode("EU0A3", "bad config")` 会向 `stderr` 打印标准格式的 `error[EU0A3]: bad config` 并以 `1` 立即退出（不执行 `defer` / 析构）。
- **`try_read_file` / `env_or` / `remove_dir_all` / `runProcessInto` 细节**：
  - `try_read_file` 依靠 `file_size` 区分空文件与失败，零长度文件的权限错误仍可能被误判为成功。
  - `env_or(name, fallback)` 无法区分“未设置”和“设为空串”。
  - `remove_dir_all` 已核实实现（`std/dir.zx`）：**不跟随符号链接**（仅删除链接本身）。
  - `runProcessInto` / `run_cmd`：Windows 调 `CreateProcessA`，Linux 无空格直调 `execve`/含空格走 `/bin/sh -c`，macOS 固定 `/bin/sh -c`——勿直接拼接不可信用户输入以防命令注入。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

- **写死 `C:\Windows\Temp` 或 `/tmp` 失败**：在受限容器或 Windows 沙箱里建议始终读取 `env_or("TEMP", env_or("TMP", "."))`。
- **忘记 `dir_entries_free(&entries)`**：`read_dir` / `dir_list` 返回的 `DirEntries` 是普通 `struct`，不是 RAII `class`，请配对 `defer dir_entries_free(&entries);`。
- **`zynxc run` 无法传程序参数**：`zynxc run` 不转发用户 CLI 参数；测试 `arg_count()` / `arg_get()` 时请先 `zynxc build` 生成可执行文件再直接运行。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 操作 | Zynx `std/` | 备注 |
| --- | --- | --- |
| 读写文本文件 | `std/io::{readTextInto, writeText, appendText}` | 配合 `String` 免 `str_free` |
| 目录列表 | `std/dir::dir_list` | 别忘 `dir_entries_free` |
| 执行子进程 | `std/process::runProcessInto` | `ProcessOutput` 自动释放 |
| 单调时钟 | `std/time::clock_monotonic_ns()` | 仅做差值 `t2 - t1` |

### 练习
1. **入门**：写一个打印 `arg_get(0..arg_count())` 的小程序，先 `build` 再带多个参数运行。
2. **进阶**：遍历当前目录 `.`，统计普通文件（`is_file`）和子目录（`is_dir`）的数量，注意 `defer dir_entries_free(&entries)`。
3. **挑战**：写一个基准小工具，测量连续 100 次 `String::append` 的纳秒耗时并打印平均单次耗时。

<details>
<summary>参考思路（点击展开）</summary>

- 进阶题中 `match dir_list(".") { Ok(entries) => { defer dir_entries_free(&entries); ... }, Err(_) => ... }`，遍历 `entries.data[i]`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 读取文本（RAII） | `String s = String(""); readTextInto(path, &s);` |
| 写入/追加 | `writeText(path, txt)` / `appendText(path, txt)` |
| 平台检测 | `os_id()`（`OS_LINUX=1` / `OS_WINDOWS=2` / `OS_MACOS=3`） |
| 跑子进程（RAII） | `ProcessOutput out = ProcessOutput(); runProcessInto(cmd, &out);` |
| 用户运行时错误 | `panicCode("EU0A3", "message");` |
| 下一步 | [第 20 课：C ABI、链接输出与 `std/ffi` 动态加载](20-ffi-and-c-abi.md) |

---

> 勘误说明：`std/dir::dir_list(path)` 的实际返回类型是 **`Result<DirEntries, IoError>`**（而非裸 `DirEntries`），解包 `Ok(entries)` 后仍需 `dir_entries_free(&entries)`；错误分支建议返回非零退出码而非静默返回 `0`。
