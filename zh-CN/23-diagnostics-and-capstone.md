# 第 23 课：错误码体系、排查方法论与综合 CLI 项目

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 22 课](22-networking-with-std-net.md)（整合前 22 课的核心特性）。
- **本课目标**：
  1. 掌握 Zynx 的三段制错误码体系（`E0XXX` / `E1XXX` / `EUXXX`）与编译期 `@error` 属性。
  2. 建立一套系统的编译期 / 运行期排查清单（`--strict`、`-g` + `zxdb`、`--timings` + `zxprof`）。
  3. 从零编写一个可编译运行的**综合 CLI 词频统计与 JSON 报告器**，串联 `Arena`、`HashMap`、`String`、`Result`、`try`、`defer`、扩展函数与 `std/json`。

---

## 2. 核心原理：三段制错误码与对应警告体系（共 6 类前缀） `必学` { #core-model }

| 前缀 | 进制 | 定位 | 典型退出码 | 状态 |
| --- | --- | --- | --- | --- |
| **`E0XXX`** | 十进制 | `zynxc` 编译器诊断（词法 `00xx` / 语法模块 `01xx` / 语义 `02xx` / 原生链接 `04xx`） | `1`（参数错 `2`） | 已冻结，不重编号 |
| **`E1XXX`** | 十进制 | 环境与系统级诊断（缺失 `std/`、`std_hash` 不匹配、OOM、文件 I/O 等） | 文件 I/O `3`，其余 `1` | 规划中（新增用） |
| **`EUXXX`** | 十六进制 | 用户自定义诊断（`EU000`–`EUFFF`，必须 `EU` + 3 位大写十六进制） | 编译期 `1`；运行时由 `panicCode` 定 | **已实施** |
| **`W0XXX`** | 十进制 | `zynxc` 编译器警告（与 `E0xxx` 同分区，如 `W0201`） | 不影响退出码（`0`） | **已实施** |
| **`W1XXX`** | 十进制 | 环境与系统级警告 | 不影响退出码（`0`） | 规划中（新增用） |
| **`WUXXX`** | 十六进制 | 用户自定义警告（`WU000`–`WUFFF`，对齐 `EUXXX`） | 不影响退出码（`0`） | 规划中 |

### 编译期 `@error("EUXXX", "message");`

`@error`（自 `0.2.2` 起已实施；`E1XXX`/`W1XXX`/`WUXXX` 仍为规划中）是**无条件触发**的顶层属性声明，适合标记废弃模块或在条件构建选中该文件时阻断编译：

```zynx
// no-compile: 演示编译期立即发出 error[EU0A3]: deprecated module; use v2
@error("EU0A3", "deprecated module; use v2");

fn main() => int => 0;
```

运行期则用 `std/os::panicCode("EU0A3", "bad runtime state");`（标准格式 `error[EU0A3]: bad runtime state`，退出码 `1`）。

---

## 3. 排查方法论：遇到问题按这 4 步定位 `必学` { #debugging-workflow }

```mermaid
flowchart LR
    S1["1. 看诊断码段"] --> S2["E00xx 词法 / E01xx 语法 / E02xx 语义 / E04xx 链接"]
    S2 --> S3["2. 开启 --strict 抓拼写错误 (E0243)"]
    S3 --> S4["3. 退出码 101 定位：越界 / 除零 / !!"]
    S4 --> S5["4. 性能/崩溃：-g + zxdb 或 --timings --profile + zxprof"]
```

- **退出码速判**：
  - `0`：正常成功
  - `1`：编译诊断错误、`panic` / `panicCode`、或 `main` 返回 `Result::Err`
  - `2`：CLI 用法错误或不支持的目标组合
  - `3`：输入读取或输出写入失败
  - **`101`**：运行时安全陷阱（切片/字符串越界、除零/取余零、`INT_MIN / -1`、`!!` 空解包）

---

## 4. 综合实战：单词频率统计与 JSON 报告器 `必学` { #hands-on }

下面这个单文件 CLI 工具完整串联了教程前 22 课的核心特性：
- `std/arena::Arena`（为切分出的临时统计逻辑提供高速区域内存）
- `std/collections::HashMap<str, int>`（哈希频次表）
- `std/json::JsonBuf` + `defer jb_free(&out)`（输出结构化 JSON）
- `std/string::String` + `std/option::unwrapOr` + `std/result::Result` + `try`
- `this` 扩展函数 + 命名参数（`:`）+ 元组解构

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

    // 命名参数调用 + try 错误传播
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

预计输出：

```text
report={"totalWords":13,"uniqueWords":10,"zynx":3,"code":2,"valid":true}
```

> 挑战扩展：加上 `std/io::readTextInto` 与 `std/os::arg_get`，即可把它升级为真实的命令行文件分析器（读取任意 `.txt` / `.md` 路径并输出 JSON 报告）！

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

- **误把 `buildJsonReport` 返回值写成 `str`**：如果返回 `jb_as_str(&jb)`，函数末尾的 `defer jb_free(&jb)` 会在返回前释放缓冲区，导致悬垂指针！**正确的做法是上例中用 `String(jb_as_str(&jb))` 深拷贝一份进 RAII `String` 再返回！**
- **忘记 `import "std/option"`**：使用 `unwrapOr` 前记得导入 `std/option`。

---

## 6. 分级练习 `选学` { #exercises }

1. **入门**：给上面的 `countWords` 加一个大小写折叠步骤（存入 `Arena` 的新缓冲中转为小写再计数）。
2. **进阶**：增加 `std/os::arg_or(1, "")`，若传入文件路径则调用 `readTextInto` 读取真实文件，否则回退到内置 `sample`。
3. **挑战**：写一个故意触发 `E0243`（拼写错误）的程序，用 `zynxc build --strict` 验证 `did you mean ...?` 提示。

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 场景 | 工具 / 做法 |
| --- | --- |
| 自定义编译期报错 | `@error("EU0A3", "message");` |
| 自定义运行期报错 | `std/os::panicCode("EU0A3", "message");` |
| 抓隐式声明拼写错 | `zynxc build --strict file.zx`（`E0243`） |
| 定位性能瓶颈 | `zynxc build --timings --profile out.zprof ...` + `zxprof` |
| 排查崩溃/行号 | `zynxc build -g ...` + `zxdb` |
| 下一步 | [第 24 课：独立工具链、代码风格与 `zxdoc` 注释规范](24-toolchain-style-and-docs.md) |

---

## 综合案例补充说明 `深入` { #supplement-notes }

- **`HashMap<str, int>` 键寿命**：词频表的键直接借用输入文本切片，确保源字符串在 `HashMap` 使用期间保持存活。
- **`totalWords` 与分词限制**：示例中的 `totalWords` 仅统计满足 `minLen` 过滤的词，且按 ASCII 字节边界分词（非 Unicode 词边界）。`Arena` 仅作可选临时内存演示。
- **调试/分析工具成熟度**：`zxdb` 与 `zxprof` 当前处于可用早期阶段，具体平台覆盖与限制见第 24 课。
---

## `v0.6` 预览更新：`E0248`–`E0250` 与退出码 3 写诊断 `深入` { #v06-preview-diags }

- **`E0248`**：拷贝或捕获带 `~Class()` 的类型未标 `@allow("copy")`（已从 `W0205` 升级为默认错误）。
- **`E0249`**：泛型实参违反上下文 `where T: Bound` 约束。
- **`E0250`**：`async fn` / `.await` 出现在不支持的位置（如 `async fn main`、泛型 `async fn`、函数外 `.await`、嵌套 `defer`、绑定/非 void 返回 `void` `async fn`）。
- 编译器所有产物写失败诊断统一为退出码 **`3`** 与 `error: failed to write <kind> '<path>'`。
