# 14 泛型容器、JSON 与标量数学

> **一句话定位**：使用 `std/collections/vec`、`std/collections/collections`、`std/text/json` 冻结 API 与纯 Zynx `std/math/math` FDLIBM 标量数学库，并了解复数/矩阵的独立官方包 [`zx-matrix`](../packages/zx-matrix/index.md)。 · **预计耗时**：12 分钟 · **前置**：[13 类、接口、多态与 E0248 Move-Only](13-classes-and-interfaces.md)

## 1. 第一个 `Vec<T>` 与 `HashMap<K, V>` 示例

`std/` 的容器全部是单态化的泛型 RAII 类，退出作用域时会自动对元素执行 `dropInPlace<T>` 并释放底层缓冲：

```zynx
import "std/io/console";
import "std/collections/vec";
import "std/collections/collections";
import "std/core/option";

fn main() => int {
    Vec<int> xs = Vec<int>();
    xs.push(10);
    xs.push(20);
    xs.push(30);
    []int view = xs.asSlice();
    printf("len={} mid={}\n", view.len, view[1]);

    HashMap<str, int> scores = HashMap<str, int>(hashStr, eqStr);
    scores.put("alice", 95);
    scores.put("bob", 88);
    printf("alice={} hasBob={}\n", unwrapOr<int>(scores.get("alice"), 0), scores.contains("bob"));
    return 0;
}
```

输出：

```text
len=3 mid=20
alice=95 hasBob=true
```

**动手试一试**：调用 `xs.set(1, 99)` 再通过 `xs.asSlice()` 读取 `view[1]`；注意在后续发生 `push` 扩容、`clear()` 或销毁后，旧的 `asSlice()` 视图就会失效。

## 2. 四大核心模块速览

### 2.1 `std/collections/collections`：`Deque<T>`、`RingBuf<T>`、`BitSet`

- `Deque<T>`：双端动态环形队列（`pushBack` / `pushFront` / `popBack` / `popFront` / `get` / `clear`）。
- `RingBuf<T>`：固定容量 FIFO 环形缓冲（构造后零重分配；满时 `push` 返回 `false`）。
- `BitSet`：紧凑位集合（`set` / `clearBit` / `test` / `count` / `reset`）。

```zynx
import "std/io/console";
import "std/collections/collections";
import "std/core/option";

fn main() => int {
    Deque<int> dq = Deque<int>();
    dq.pushBack(2);
    dq.pushFront(1);
    dq.pushBack(3);

    RingBuf<int> rb = RingBuf<int>(2);
    bool ok1 = rb.push(7);
    bool ok2 = rb.push(8);
    bool ok3 = rb.push(9);

    BitSet bs = BitSet(16);
    bs.set(1);
    bs.set(5);
    bs.set(13);

    printf("dqFront={} rb=({},{},{}) bits={}\n",
        unwrapOr<int>(dq.popFront(), -1), ok1, ok2, ok3, bs.count());
    return 0;
}
```

输出：

```text
dqFront=1 rb=(true,true,false) bits=3
```

### 2.2 `std/text/json` 冻结 API（零依赖构建与扫描）

`std/text/json` 提供 `JsonBuf` 构建器与轻量级顶层键扫描器（服务于 DAP、清单与工具链）：

```zynx
import "std/io/console";
import "std/text/json";
import "std/core/mem";

fn main() => int {
    JsonBuf b = jb_new();
    jb_raw(&b, "{");
    jb_str(&b, "tool");
    jb_raw(&b, ":");
    jb_str(&b, "zynxc");
    jb_raw(&b, ",");
    jb_str(&b, "ver");
    jb_raw(&b, ":");
    jb_int(&b, 6);
    jb_raw(&b, ",");
    jb_str(&b, "stable");
    jb_raw(&b, ":");
    jb_bool(&b, true);
    jb_raw(&b, "}");
    str doc = jb_as_str(&b);
    println(doc);

    okName, name = json_get_str(doc, "tool");
    okVer, ver = json_get_int(doc, "ver");
    printf("name=({}, {}) ver=({}, {})\n", okName, name, okVer, ver);
    if okName { str_free(name); }
    jb_free(&b);
    return 0;
}
```

输出：

```text
{"tool":"zynxc","ver":6,"stable":true}
name=(true, zynxc) ver=(true, 6)
```

### 2.3 `std/math/math` 标量与 FDLIBM 超越函数

`std/math/math` 为纯 Zynx IEEE-754 双精度实现，包含 `PI` / `E`、`absInt`/`minInt`/`maxInt`/`clampInt`/`absFloat`/`sqrtFloat`/`powInt`，以及 `isnan`/`isinf`/`floor`/`ceil`/`round`/`fmod`/`exp`/`log`/`log2`/`pow`/`sin`/`cos`/`tan`/`atan`/`atan2`。

> 需要复数（`Complex`）或矩阵（`Matrix`）？它们已拆分为独立官方包，请使用 [`zx-matrix`](../packages/zx-matrix/index.md)（`std/math/math` 仅保留标量与超越函数）。

```zynx
import "std/io/console";
import "std/math/math";

fn main() => int {
    printf("sin(pi/2)={%.6f} log2(1024)={%.1f} floor(-1.2)={%.1f}\n",
        sin(PI * 0.5), log2(1024.0), floor(-1.2));
    printf("pow(2,10)={%.1f} atan2(1,1)={%.6f}\n",
        pow(2.0, 10.0), atan2(1.0, 1.0));
    return 0;
}
```

输出：

```text
sin(pi/2)=1.000000 log2(1024)=10.0 floor(-1.2)=-2.0
pow(2,10)=1024.0 atan2(1,1)=0.785398
```

实测最坏 ULP 误差表（macOS ARM64 对照 C `libm`）：

| 函数 | 实测最大 ULP 误差 | 测试域与备注 |
| --- | :---: | --- |
| `isnan` / `isinf` / `floor` / `ceil` / `round` / `fmod` | `0` | 含 `NaN`/`±Inf`/`±0.0`/次正规数/`\|x\| >= 2^52` |
| `exp` / `log` / `log2` / `atan` / `atan2` | `<= 1` | 有限正规数与次正规数（`log2(2^n)` 精确 `0 ULP`） |
| `sin` / `cos` | `<= 1` | `\|x\| <= 1e6`（3 段 `pi/2` Cody-Waite 归约） |
| `tan` | `<= 3` | `\|x\| <= 1e6`（远离 `pi/2` 奇数倍） |
| `pow` | `<= 13` | `\|y\| <= 1048576` 整数幂走快速平方；一般正底数误差随 `\|y * log(x)\|` 增长 |

#### 溢出安全整数运算与四象限取整（`v0.8.0-alpha.1`）

常规 `int` 运算采用静默二补码回绕；处理边界算术时请使用 `std/math/math` 的 `INT_MIN` / `INT_MAX`、`checkedAdd` / `checkedSub` / `checkedMul` / `checkedDiv` / `checkedRem` / `checkedNeg` / `checkedAbs`（返回 `Option<int>`，溢出返回 `None`），以及对正负数四象限都精确的 `divCeil` / `checkedDivCeil`、`divFloor` / `checkedDivFloor`：

```zynx
import "std/io/console";
import "std/core/option";
import "std/math/math";

fn main() => int {
    Option<int> ov = checkedAdd(INT_MAX, 1);
    printf("ov_none={} divCeil(-7,2)={} divFloor(-7,2)={}\n",
        isNone(ov), divCeil(-7, 2), divFloor(-7, 2));
    return 0;
}
```

输出：

```text
ov_none=true divCeil(-7,2)=-3 divFloor(-7,2)=-4
```

> 标准库还扩展了 `std/collections/sort`（零析构排序）、`std/text/regex`（线性时间 Thompson NFA）、`std/text/charset`、`std/text/i18n` 与 `std/time/tzdata`（IANA 时区），完整模块表见 [错误码与 38 模块标准库矩阵](../reference/errors-and-stdlib.md)。

## 3. 常见编译错误（负例配对）

### 3.1 `HashMap<K, V>` 未提供哈希/相等函数（`E0206`）

`HashMap<K, V>` 采用显式函数指针参数，不依赖 trait bound：

```zynx
// expect-error: E0206
import "std/collections/collections";

fn main() => int {
    HashMap<int, int> m = HashMap<int, int>();
    return m.len();
}
```

**修复**：传入内置辅助函数 `HashMap<int, int>(hashInt, eqInt)`（字符串键使用 `hashStr, eqStr`）。

### 3.2 `Vec<T>` 移动后再次使用（`E0252`）

```zynx
// expect-error: E0252
import "std/collections/vec";

fn takeVec(Vec<int> v) => int => v.len();

fn main() => int {
    Vec<int> xs = Vec<int>();
    int n = takeVec(xs);
    return n + xs.len(); // E0252：use of moved value 'xs'
}
```

**修复**：函数形参改为 `*Vec<int>` 并传入 `&xs`。

## 4. 深入原理

<details>
<summary>深入：<code>dropInPlace&lt;T&gt;</code> 如何保证容器元素零泄漏</summary>

`Vec<T>`、`Deque<T>`、`RingBuf<T>` 和 `HashMap<K, V>` 在 `clear()`、`set()` 覆盖旧值、`remove()` 与析构函数 `~Class()` 中都会调用编译器内建的 `dropInPlace<T>(&slot)`：

- 若 `T` 是 `int`/`float`/`bool`/`*U` 等平凡类型，展开为空操作（零开销）。
- 若 `T` 是带 `~Class()` 的类、嵌套 `Vec<U>`、`String` 或 `Fn` 闭包，则递归调用对应析构函数或递减引用计数。
- 对 `Vec<T>` 调用 `asSlice()` 时返回借用视图 `[]T`（零拷贝），因此必须在 `Vec` 存活且未发生扩容/`clear()` 期间使用。

</details>

## 5. 动手练习

1. **基础**：用 `HashMap<int, int>(hashInt, eqInt)` 统计 `[1, 2, 1, 3, 2, 1]` 每个数字出现的次数并打印。
   <details><summary>提示</summary>先 `int cur = unwrapOr<int>(m.get(x), 0);`，再 `m.put(x, cur + 1);`。</details>
2. **进阶**：用 `RingBuf<int>(3)` 依次推入 `1, 2, 3, 4`，打印第 4 次是否失败，然后 `pop()` 出一个后再推入 `4`。
   <details><summary>提示</summary>`push` 返回 `bool`，满时返回 `false`。</details>
3. **挑战**：用 `JsonBuf` 拼出 `{"x":3,"y":4}`，再用 `json_get_int` 读回并调用 `std/math/math::sqrtFloat((x*x + y*y) as float)` 计算斜边长度。
   <details><summary>提示</summary>别忘了在结束前调用 `jb_free(&b);`。</details>

## 6. 速查表与下一站

| 模块 | 核心类型 / API |
| --- | --- |
| `std/collections/vec` | `Vec<T>`（`push`/`pop`/`get`/`set`/`len`/`clear`/`asSlice`） |
| `std/collections/collections` | `Deque<T>`、`RingBuf<T>`、`BitSet`、`HashMap<K, V>`（`hashInt`/`eqInt`/`hashStr`/`eqStr`） |
| `std/text/json` | `JsonBuf`、`jb_*`、`json_find_raw`、`json_get_str`、`json_get_int` |
| `std/math/math` | `PI`/`E`、标量辅助、FDLIBM 超越函数（复数/矩阵见 [`zx-matrix`](../packages/zx-matrix/index.md)） |

- **下一站**：[15 裸指针、`@repr(C)` 布局与 `new`/`delete`](15-pointers-and-layout.md)
