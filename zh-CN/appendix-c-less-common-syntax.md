# 附录 C：不常用语法与 C 式编程自由边界

[← 附录 B](appendix-b-errors-and-stdlib-matrix.md) | [目录](../README.md) | [附录 D →](appendix-d-internals-and-perf.md)

本附录集中展示 Zynx `0.2.3` 中平时用得少、但在底层系统编程、兼容性或极限精简场景中确实存在的语法与自由边界。

---

## 1. C 式编程自由红线

Zynx 的默认设计原则是：**代码风格默认仅作团队约定，不阻断普通编译**（注：启用 opt-in 门禁如 `zynxc build --strict` 报 `E0243` 或 CI 中运行 `zxfmt --check` 时会按需失败）。以下能力在默认模式下被明确保留：

| 能力 | 状态 | 说明 |
| --- | --- | --- |
| 裸指针 `*T`、`**T` 与未检查下标 `p[i]` | 保留 | 不强制替换为容器 |
| `goto` 与函数内标签（前向/后向） | 保留 | 仅禁止跳入嵌套块（`E0214`）与跨 `defer`（`E0218`） |
| 隐式变量声明 `x = expr;` | 默认允许 | 仅 `--strict` 下报 `E0243` |
| 位运算、复合赋值、前/后缀 `++`/`--` | 保留 | 与 C 一致 |
| `--unchecked` 关闭运行时检查 | 保留 | 跳过越界/除零/`INT_MIN/-1` 陷阱检查 |
| `sizeof(Type)` 与显式强转 `as` | 保留 | 允许指针与 `int` 间显式转换（如对齐计算） |
| 任意命名与紧凑排版 | 允许编译 | `snake_case`、全小写、单字母变量均合法 |

---

## 2. 紧凑 C 式风格实战（合法可编译）

```zynx
import "std/console";
import "std/mem";

fn sumRaw(*int p, int n) => int {
    int i = 0;
    int s = 0;
    int v = 0;
top:
    if i >= n { goto end; }
    v = p[i];
    if (v & 1) == 0 { s += v; }
    i++;
    goto top;
end:
    return s;
}

fn main() => int {
    *int b = allocArray<int>(6);
    int k = 0;
    while k < 6 { b[k] = k + 1; k++; }
    printf("even_sum={}\n", sumRaw(b, 6)); // 2 + 4 + 6 = 12
    free(b as *u8);
    return 0;
}
```

---

## 3. 容易被忽略的不常用语法细节

1. **无限循环 `loop { ... }`** 与 **C 式 `for (;;)` 无括号写法**：
    - `for int i = 0; i < 3; i++ { ... }` 省略小括号合法。
    - `for ; i < 5; { i++; }` 省略初始化或步进合法。
    - `for val x : slice { ... }` 范围遍历切片（也可省略 `val` 和括号：`for x : slice { ... }`）。
2. **嵌套块注释 `/* outer /* inner */ still comment */`**：
    - 支持任意深度嵌套，方便临时大段注释已有包含 `/* ... */` 的代码！未闭合报 `E0002`。
3. **非关键字的内建标识**：
    - `i8`、`i16`、`i32`、`i64`、`u16`、`u32`、`u64`、`f32`、`f64`、`extern`、`export`、`repr`、`error`、`Fn`、`let` 都**不是**保留字。
4. **`struct` / `class` 成员前 `this` 与裸函数重名**：
    - 裸函数指针类型 `(int, int) => int` 可省略前面的 `fn` 关键字；但捕获闭包必须显式写大写 `Fn(...) => R`。
5. **数字字面量下划线分隔与十六进制**：
    - `1_000_000`、`0xDEAD_BEEF` 均合法；不支持 `0b` 二进制、`0o` 八进制和 `-9223372036854775808` 整数字面量（需要 `INT_MIN` 时请写 `(-9223372036854775807) - 1`）。
6. **`printf` 花括号与百分号转义**：
    - 输出字面量 `{`、`}` 与 `%` 时分别写成 `{{`、`}}` 与 `%%`：`printf("{{x={}}} 100%%\n", 42);` 输出 `{x=42} 100%`。
7. **顶层 `val` 常量与可变全局变量**：
    - 顶层 `val int X = 10;` 不可修改，全局 `int g = 0;` 可变（初始化器必须是常量表达式）。
8. **兼容的旧 API**：
    - `std/option`: `option_is_some` / `option_is_none` / `option_unwrap_or`
    - `std/result`: `OptionInt` / `ResultInt` / `ResultStr`
    - `std/collections`: `IntList` / `StrIntMap`
    - 新代码请一律使用泛型与新版 `camelCase` API。
9. **歧义保护写法**：
    - 在 `if` / `while` / `match` 条件中构造结构体字面量需加圆括号：`if (S { x: 1 }.x == 1) { ... }`。
    - 在 `for` 无括号头部同样禁止裸结构体字面量。

> **安全警示**：未检查的裸指针下标 `*T[i]` 与 `zynxc build --unchecked` 会跳过越界/除零/溢出检查，请仅在人工验证边界的热路径使用（`!!` 断言即使开启 `--unchecked` 仍会触发陷阱 `101`）。

---

## 4. 明确**不支持**的语法（避坑速查）

- 无 `T?`、`?.`、`?:`（请用 `Option<T>` + `isSome`/`unwrapOr`/`!!`）
- 无 `async`/`await`（请用 `std/thread` / `std/async::Executor`）
- 无 `@operator` 运算符重载（请用命名函数如 `complexAdd`、`mulInto`）
- 无字符字面量 `'a'`、无 raw string `r"..."`、无多行三引号字符串
- 无 `0b` / `0o` 整数字面量
- 无嵌套模式、范围模式 `1..10`、`|` 或模式
- 无赋值链 `a = b = c;`（赋值不是表达式）
- 无 `trait` bound 泛型约束（请用函数指针参数）

---

[← 附录 B](appendix-b-errors-and-stdlib-matrix.md) | [目录](../README.md) | [附录 D：0.2.3 编译器内部机制与性能优化实战 →](appendix-d-internals-and-perf.md)
