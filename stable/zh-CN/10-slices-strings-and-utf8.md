# 第 10 课：切片、UTF-8 字符串与拥有语义

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 9 课](09-structs-pointers-and-layout.md)。
- **本课目标**：
  1. 区分切片 `[]T`（24B 胖指针）与裸指针 `*T`（8B）的越界检查差异。
  2. 彻底掌握 `str`（16B `{ *u8 ptr, int len }`）的 **UTF-8 字节视图**本质，避免把字节长度误当字符数。
  3. 明确区分 **借用 `str`**（字面量、`arg_get`/`env_get`、`String.view()`）与 **堆拥有 `str`**（`read_file`、`try_read_file`、`run_capture` 返回值）。
  4. 优先使用 RAII `std/string::String` 和 `StringBuilder` 来消除手动 `str_free`。

> **本课新词（点开看人话解释）**：[切片](glossary.md#slice) · [胖指针](glossary.md#fat-pointer) · [Move-Only](glossary.md#move-only)

---

## 2. 核心原理：三个“看起来像指针/字符串”的布局 `必学` { #core-model }

```text
*T    (8B) : [ ptr ]                                   无长度、无界检查
[]T   (24B): [ ptr (8B) | len (8B) | cap (8B) ]        默认启用越界陷阱 (101)
str   (16B): [ ptr (8B) | len (8B) ]                   UTF-8 字节只读视图 (无 cap)
```

`str` 内部没有自带“是否拥有堆内存”的标志位。**谁负责释放，必须由 API 契约决定**：

| `str` 来源 | 所有权 | 是否需要释放？ |
| --- | --- | --- |
| 字符串字面量 `"hello"` | 静态只读段 | **绝不能 `str_free`!** |
| `std/os::arg_get` / `env_get` | 借用（**已知限制：Windows 下 `env_get` 每次调用内部会分配 UTF-8 缓冲且无法释放，循环轮询会泄漏**） | **绝不能 `str_free`!** |
| `String.view()` / `StringBuilder.view()` | 借用内部缓冲区 | **绝不能 `str_free`!** |
| `str_from_parts(ptr, len)` | 取决于 `ptr` 本身 | 随 `ptr` 所有权决定 |
| `read_file` / `try_read_file` / `read_line` | 调用方拥有堆缓冲 | 用 `str_free(s)` 或 `String.adoptOwned(s)` |
| `run_capture` / `run_capture_clean` | 调用方拥有两份堆缓冲 | 用 `str_free` 或改用 `runProcessInto` |

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：切片字面量、越界语义与 `sliceFromParts`

```zynx
import "std/console";
import "std/mem";

fn sumSlice([]int xs) => int {
    int acc = 0;
    for (val x : xs) {
        acc += x;
    }
    return acc;
}

fn main() => int {
    []int nums = [10, 20, 30, 40];
    // 空切片必须有显式类型上下文（否则 E0203）
    []int empty = [];
    printf("nums_len={} sum={} empty_len={}\n", nums.len, sumSlice(nums), empty.len);

    // 将裸堆数组零拷贝包装为带长度检查的切片视图
    *int raw = allocArray<int>(3);
    raw[0] = 5;
    raw[1] = 6;
    raw[2] = 7;
    []int view = sliceFromParts<int>(raw, 3);
    printf("view_sum={}\n", sumSlice(view));
    // view 只是借用视图，释放仍通过 raw 完成
    free(raw as *u8);
    return 0;
}
```

预计输出：

```text
nums_len=4 sum=100 empty_len=0
view_sum=18
```

### 示例 2：UTF-8 字节长度与转义 `\xNN`

`s.len` 是**字节数**，`s[i]` 返回 `u8` 字节。`"你好"` 占 6 个字节（2 个汉字 × 3 字节/UTF-8 序列）；`\xNN` 生成 Unicode 标量 `U+00NN` 并按 UTF-8 编码（例如 `"\xE9"` 在 UTF-8 中占 **2 字节**：`0xC3 0xA9`！）。

```zynx
import "std/console";
import "std/string";

fn countUtf8Chars(str s) => int {
    int count = 0;
    int i = 0;
    while i < s.len {
        int b = s[i] as int;
        // 续字节的高两位为 10xxxxxx (0x80..0xBF)，其余都是字符首字节
        if (b & 0xC0) != 0x80 {
            count += 1;
        }
        i += 1;
    }
    return count;
}

fn main() => int {
    str zh = "你好Z";
    printf("bytes={} chars={}\n", zh.len, countUtf8Chars(zh)); // bytes=7 codepoints=3（按码点计数，非字形簇，不校验非法 UTF-8）

    str padded = "  zynx lang  \n";
    str trimmed = str_trim(padded);
    printf("trimmed='{}' starts={} ends={} has={}\n",
           trimmed,
           str_starts_with(trimmed, "zy"),
           str_ends_with(trimmed, "ng"),
           str_contains(trimmed, "x l"));
    return 0;
}
```

预计输出：

```text
bytes=7 chars=3
trimmed='zynx lang' starts=true ends=true has=true
```

### 示例 3：RAII `String`（推荐）与 `StringBuilder`

`String` 是 `std/string` 提供的拥有型 UTF-8 缓冲区，离开作用域自动 `free` 内部字节数组，并支持 `adoptOwned(s)` 零拷贝接管 `try_read_file` 返回的堆字符串。

```zynx
import "std/console";
import "std/string";

fn main() => int {
    String s = String("hello");
    s.append(", ");
    s.append("Zynx ");
    s.appendInt(2026);
    s.appendByte(33); // '!'
    printf("len={} text={}\n", s.len(), s.view());

    s.clear();
    printf("empty={}\n", s.isEmpty());
    // 函数返回时 ~String() 自动释放内部堆内存，无需手动 str_free
    return 0;
}
```

预计输出：

```text
len=17 text=hello, Zynx 2026!
empty=true
```

> 安全提醒：`s.view()` 返回的 `str` 只是借用指针。在 `s.append(...)` 触发扩容重分配、`s.adoptOwned(...)` 或 `s` 离开作用域后，旧的 `view` 会变为悬垂指针，切勿长期保存！

### 示例 4：`std/string` 常用处理工具（`0.4.0`）

`0.4.0` 新增 `indexOf`、`split`、`join`（搭配 `Vec::asSlice()`）、`replace`、`parseInt`、`parseFloat` 与 `formatFloat`。注意 `join`、`replace` 与 `formatFloat` 返回堆拥有 `str`，用完须 `str_free`：

```zynx
import "std/console";
import "std/mem";
import "std/result";
import "std/string";
import "std/vec";

fn main() => int {
    int pos = indexOf("hello zynx", "zynx");
    Vec<str> parts = Vec<str>();
    split("a,b,c", ",", &parts);
    str joined = join(parts.asSlice(), "|");
    str swapped = replace("hi old", "old", "new");
    str ftxt = formatFloat(3.14159, 2);
    int n = 0;
    match parseInt(" -42 ") {
        Ok(v) => { n = v; },
        Err(_) => {},
    }
    printf("pos={} joined={} swapped={} n={} f={}\n", pos, joined, swapped, n, ftxt);
    str_free(joined);
    str_free(swapped);
    str_free(ftxt);
    return 0;
}
```

预计输出：

```text
pos=6 joined=a|b|c swapped=hi new n=-42 f=3.14
```

---

## 4. 底层原理与陷阱 `深入` { #under-the-hood }

- **支持 `str + str` 拼接（会堆分配）**：语言层通过运行时辅助函数 `xrt_str_concat_rt` 支持 `a + b` 并返回**新的堆拥有 `str`**（非空结果用完须 `str_free`）。在循环里反复拼接会产生大量临时分配，高频场景请优先使用 RAII `String` / `StringBuilder`！
- **`str == str` 与切片比较**：由原生运行时按字节长度与内容逐字节比较。
- **越界检查（默认开启）**：访问 `slice[i]` 或 `s[i]` 时，如果 `i < 0 || i >= len`，立即向 `stderr` 打印错误并以退出码 **`101`** 终止；传 `--unchecked` 会跳过该检查以换取极限吞吐。
- **字面量语法边界**：`0.5.0` 起已支持单字节 ASCII 字符字面量 `'a'`（默认 `u8`）；仍不支持 Unicode 字符字面量 `'\u{...}'` 与 raw string（`r"..."`）。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0203]: empty slice literal requires explicit type context
```
- **原因**：写了 `empty = [];`。
- **修复**：改为 `[]u8 empty = [];` 或 `[]int empty = [];`。

- **运行时崩溃 / 堆损坏**：对字符串字面量或 `env_get` 返回值调用了 `str_free(s)` 或 `String.adoptOwned(s)`。**永远只对契约声明为 owned 的堆字符串转移所有权！**

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 概念 | Zynx `0.5.0` | Rust | C |
| --- | --- | --- | --- |
| 只读切片视图 | `str`（16B `{ptr, len}`） | `&str` | `const char*`（`\0` 结尾） |
| 拥有可变字符串 | `std/string::String`（RAII） | `String` | `char*` + 手动 `free` |
| 字节 vs 字符 | `s.len` 是字节，索引返回 `u8` | `s.len()` 是字节 | `strlen` 是字节 |
| 隐式拼接 | 不允许（显式用 `String`） | 仅 `String + &str` | 无 |

### 练习
1. **入门**：用 `String` 拼接 `"row-0,row-1,row-2,row-3"` 并打印字节长度与内容。
2. **进阶**：写 `strEqualIgnoreAsciiCase(str a, str b) => bool`（大写 `65..90` 加 `32` 转小写）。
3. **挑战**：写 `splitFirstByte(str s, u8 sep) => (bool, str, str)` — 提示：Zynx 元组支持 3 元素；用 `str_from_parts` 零拷贝切分前缀与后缀。

<details>
<summary>参考思路（点击展开）</summary>

- 挑战题若在下标 `i` 找到 `sep`：前缀为 `str_from_parts(s.ptr, i)`，后缀为 `str_from_parts(&s.ptr[i + 1], s.len - i - 1)`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 切片与空切片 | `[]int a = [1, 2];` / `[]u8 e = [];` |
| 裸指针转切片 | `sliceFromParts<T>(ptr, count)` |
| 构造/追加 `String` | `String s = String("a"); s.append("b");` |
| 接管堆字符串 | `s.adoptOwned(ownedStr);` |
| 字符串检查 | `str_starts_with` / `str_ends_with` / `str_contains` / `str_trim` |
| 关键错误 | `E0203`（空切片无类型）、运行时 `101`（越界） |
| 下一步 | [第 11 课：闭包、`this` 扩展函数与 `std/scope`](11-closures-and-scope-helpers.md) |

---

## 补充所有权与切片边界 `深入` { #supplement-notes }

- **`str_trim` 等函数所有权**：`std/string::str_trim` 返回**原输入串的借用切片**（`str_from_parts`），**切勿 `str_free`**（释放会破坏原串）；`str_starts_with`/`str_ends_with`/`str_contains` 仅返回 `bool`。
- **`String` 拷贝语义**：`String` / `StringBuilder` 为 **Move-Only** RAII 类（暂未实现显式拷贝构造），按值复制会导致双重 `free`；请用 `*String` 传参或 `.view()` 借用只读视图。
- **切片边界**：切片字面量 `[1, 2, 3]` 仅在当前词法作用域有效（勿返回局部切片头指向栈数组）；`cap` 仅记录底层容量，当前**不支持** `s[1..3]` 子切片语法与内建 `append`（动态增长请用 `Vec<T>`）。
- **`read_file` 空串歧义**：`read_file` 用空串同时表示“空文件”与“读取失败”，请优先使用 `try_read_file` 或 `std/result::fs_read_file`。
