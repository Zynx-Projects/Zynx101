# 01 综合实战：词频统计 CLI

> **一句话定位**：用一个可编译、可运行且通过 `--strict` 零警告检查的词频统计 CLI，把 `std/io/console`、`std/collections/collections`、`std/text/string`、`std/io/io`、`std/core/result`、`try` 与 RAII / `defer` 串起来。 · **预计耗时**：12 分钟 · **前置**：[09 `Option`/`Result` 与 `try`](../tour/09-option-result-and-try.md) · [12 `defer` 与 RAII](../tour/12-defer-and-raii.md) · [19 文件、路径与进程](../tour/19-files-process-and-time.md)

## 1. 程序目标与设计要点

这个 CLI 支持两种运行方式：

- **无参数运行**：使用内置示例文本，开箱即可直接运行并验证输出；
- **传入文件路径**：`./wordcount path/to/file.txt`，通过 `std/io/io::readTextInto` 与 `try` 读取并统计。

它同时展示了 `v0.8.0-alpha.1` 地道工程实践的 5 个关键点：

1. **零警告 `--strict`**：显式声明全部局部变量类型，用 `match` 解包 `Option`/`Result`（不用 `!!`），避免触发 `E0243` 与 `W0204`。
2. **LIFO 析构顺序**：`String buf` 先声明，`Vec<str> unique` 与 `HashMap<str, int> counts` 后声明。作用域退出时按逆序先析构 `counts` 与 `unique`，最后释放 `buf`，保证所有借用自 `buf.view()` 的 `str` 键都不会悬垂。
3. **`try` 错误传播**：`loadInput` 返回 `Result<int, IoError>`，读取文件失败时直接用 `try` 向上返回 `IoError`。
4. **Move-Only 指针借用**：容器（`String`、`Vec<str>`、`HashMap<str, int>`）都带 `~Class()` 析构器，直接按值拷贝会触发 `E0248`，因此跨函数统一传 `*T` 指针。
5. **`defer` 确定性收尾**：无论正常返回还是提前返回，`defer` 都会在离开函数前执行。

## 2. 完整可运行代码（`--strict` 洁净）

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

### 编译与运行

```text
zynxc build --strict wordcount.zx -o wordcount
./wordcount
```

无参数运行时输出：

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

传入文件时：

```text
./wordcount README.md
```

## 3. 逐段拆解

- **`readTextInto(path, dst)`**：来自 `std/io/io`，内部组合 `try_read_file` 与 `String.adoptOwned`，把堆分配的 `str` 所有权直接移交给 RAII `String`，调用方无需手动 `str_free`。
- **`str_from_parts(&text.ptr[start], i - start)`**：零拷贝切出借用视图。因为 `buf` 的生命周期覆盖整个 `main`，且在读完后不再调用 `append`/`adoptOwned`，这些切片始终有效。
- **`HashMap<str, int>(hashStr, eqStr)`**：`std/collections/collections` 的开放寻址哈希表不依赖 trait 语法，而是显式传入哈希与相等函数（`hashStr` / `eqStr`），配合 `unique: Vec<str>` 保留首次出现顺序。
- **`defer println("done.")`**：注册在 `main` 顶部；`return 0` 与 `return 1` 两个分支退出前都会先执行它，再按 `counts` → `unique` → `buf` 的顺序自动释放堆内存。

<details>
<summary>深入：升级为多文件 <code>zynx.zm</code> 工程与扩展方向</summary>

把单文件演进为标准工程结构：

```text
wordcount/
├── zynx.zm
└── src/
    ├── counter.zx    # 导出 collectWords / countWords
    └── main.zx       # CLI 参数解析与输出格式控制
```

`zynx.zm`（指令式写法；也可改用 TOML 清单，详见 [18 模块与包](../tour/18-modules-and-packages.md)）：

```text
module wordcount;
version "0.1.0";
entry "src/main.zx";
```

编译运行与质量检查：

```text
zynxc build --strict -O2 wordcount/zynx.zm -o wordcount/wc
zxfmt --recursive --check wordcount/src
zxdoc --check-markers wordcount/src
```

常见扩展思路：
- **按频次排序**：在 `unique` 的 `[]str` 视图或索引数组上实现简单插入/归并排序，按 `counts.get(w)` 降序输出。
- **忽略大小写**：把 `buf` 缓冲中的 ASCII `'A'..'Z'` 原地转小写（`+ 32`），避免为每个词额外分配内存。
- **支持 `--top N`**：用 `std/text/string::parseInt` 解析命令行参数，失败时返回退出码 `2`。
- **导出 JSON**：用 `std/text/json` 或 `StringBuilder` 拼接统计结果，便于下游脚本消费。

</details>

## 下一站

- 掌握全部 7 个随包工具的日常协作 → [02 7 大纯 Zynx 工具工作流](02-toolchain-workflow.md)
- 学会阅读诊断、退出码与定位回溯 → [03 诊断排障与回溯实战](03-debugging-and-diagnostics.md)
