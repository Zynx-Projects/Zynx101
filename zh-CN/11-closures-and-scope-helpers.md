# 第 11 课：闭包、`this` 扩展函数与 `std/scope`

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 10 课](10-slices-strings-and-utf8.md)。
- **本课目标**：
  1. 彻底分清无捕获函数指针 `fn(...) => R`（8B）与捕获闭包 `Fn(...) => R`（16B `{ fn_ptr, env_ptr }`）。
  2. 掌握 `this` 扩展函数的静态重写机制（零虚表开销，不新增关键字）。
  3. 熟练运用纯库级 `std/scope` 的 `let`、`also`、`run` 组合流畅的数据处理管线。

> **本课新词（点开看人话解释）**：[闭包 `Fn`](glossary.md#closure) · [胖指针](glossary.md#fat-pointer)

---

## 2. 核心原理：8 字节函数指针 vs 16 字节闭包胖指针 `深入` { #core-model }

```text
fn(int) => int  (8B) : [ code_ptr ]                      无状态，可直接传给 C / 裸函数槽
Fn(int) => int  (16B): [ code_ptr (8B) | env_ptr (8B) ]  可捕获外层局部变量
```

- 词法上 `Fn` 不是保留字，而是普通标识符 `TK_IDENT`；解析器仅在**类型位置**把它识别为捕获闭包类型。
- **单向兼容**：无捕获 Lambda 既可以赋给 `fn(...) => R`，也可以兼容 `Fn(...) => R`；但**捕获了外层局部变量的闭包绝不能转换为裸函数指针 `fn(...) => R`**（报 `E0217`）。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：Lambda、`Fn` 捕获闭包与 `fn` 裸函数指针

```zynx
import "std/console";

fn applyBare(int x, fn(int) => int f) => int => f(x);

fn applyClosure(int x, Fn(int) => int f) => int => f(x);

fn main() => int {
    // 无捕获 Lambda：可作为 fn 或 Fn
    int r1 = applyBare(5, (int x) => int => x * x);

    // 捕获外层局部变量 `factor`：只能使用 Fn 类型
    int factor = 7;
    Fn(int) => int mulBy = (int x) => int => x * factor;
    int r2 = applyClosure(6, mulBy);

    // 块体 Lambda（支持多条语句与 return）
    int offset = 100;
    int r3 = applyClosure(3, (int x) => int {
        return x * 10 + offset;
    });

    printf("r1={} r2={} r3={}\n", r1, r2, r3); // 25 42 130
    return 0;
}
```

预计输出：

```text
r1=25 r2=42 r3=130
```

### 示例 2：`this` 扩展函数（静态零开销重写）

在不修改原 `struct` 定义（甚至第三方库类型）的前提下，把顶层函数的第一个形参标为 `this`：

```zynx
import "std/console";

struct Vec2 {
    float x;
    float y;
}

// 顶层函数首个形参标记 `this` -> 可写成 v.normSq()
fn normSq(this Vec2 v) => float => v.x * v.x + v.y * v.y;

fn scale(this Vec2 v, float k) => Vec2 {
    return Vec2 { x: v.x * k, y: v.y * k };
}

fn main() => int {
    Vec2 a = Vec2 { x: 3.0, y: 4.0 };
    printf("normSq={}\n", a.normSq());            // 25
    // 仍可直接按普通函数名调用
    Vec2 b = scale(a, 2.0);
    printf("scaled_normSq={}\n", b.normSq());     // 100
    return 0;
}
```

预计输出：

```text
normSq=25
scaled_normSq=100
```

编译器在 `sema` 阶段直接将 `a.normSq()` 重写为 `normSq(a)`，**零运行时虚表、零额外堆分配、零新关键字**（若接收者为值类型则按值拷贝传参，大结构体请用 `this *BigS`）。

### 示例 3：`std/scope` 的 `let`、`also`、`run`

注意：`let` 在 Zynx 中**不是关键字**，而是 `std/scope` 里的普通泛型函数（`apply` / `with` 这类带隐式接收者切换的作用域函数当前刻意后置，避免修改核心语义）。

```zynx
import "std/console";
import "std/scope";

fn main() => int {
    // run：把一组计算封装为表达式返回结果
    int seed = run(() => int {
        int a = 3;
        int b = 4;
        return a * a + b * b;
    });

    // also：执行日志/校验等副作用后原样透传原值
    int logged = also(seed, (int v) => void {
        printf("[debug] seed={}\n", v);
    });

    // let：对值做显式变换并返回新类型/新值
    int doubled = let(logged, (int it) => int => it * 2);
    printf("doubled={}\n", doubled); // 50
    return 0;
}
```

预计输出：

```text
[debug] seed=25
doubled=50
```

---

## 4. 底层原理与边界 `深入` { #under-the-hood }

- **捕获检查（`E0217`）**：闭包环境会在编译期打包为环境结构体指针；如果把它传给要求 `fn(...) => R` 的函数（如 `@extern("c")` 回调槽），由于 C 函数指针只有 8B 容不下 `env_ptr`，`sema` 会直接拒绝并报 `E0217`。
- **扩展函数边界**：
  - 必须是顶层函数，且只能给**第一个**形参标注 `this`。
  - 当类型本身已有同名方法（`class` 成员）时，成员方法优先于扩展函数。
  - 若接收者需要原地修改字段，请把第一个形参声明为指针类型（如 `fn bump(this *Counter c, int d) => void`）。
- **逃逸 `this` 捕获警告（`W0202`，`0.2.3`）**：当闭包捕获 `this` 并逃逸出当前方法（直接/经局部变量 `return`、赋给字段/下标/全局/外层变量或存入复合字面量）时，编译器发出 `warning[W0202]`（不影响退出码），提醒栈对象销毁后调用该闭包将触发未定义行为。
- **为什么 `std/scope` 不叫 `it` 魔法**：Zynx 不引入 Kotlin 的隐式 `it` 参数，因此在 Lambda 头部显式写出 `(int it)`，反而让类型推导更稳定、报错更清晰。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0217]: capturing closure cannot convert to bare function pointer
```
- **原因**：把引用了外层局部变量的 Lambda 传给了形参类型为 `fn(...) => R` 的函数（例如 `std/collections::HashMap` 的 `hashFn`/`eqFn` 或 `std/thread::spawn_thread`）。
- **修复**：若需要捕获状态，把目标函数参数类型改为 `Fn(...) => R`；若目标接口是 C ABI / `spawn_thread` 的裸函数指针，请把状态打包进上下文结构体 `*MyCtx` 后显式传入。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 特性 | Zynx `0.5.0` | Kotlin | Rust |
| --- | --- | --- | --- |
| 闭包类型 | `fn(...) => R` / `Fn(...) => R` | `(T) -> R`（对象） | `fn(T) -> R` / `Fn` traits |
| 扩展函数 | `fn f(this T x) => R` | `fun T.f(): R` | `impl T`（同 crate 或新类型） |
| 作用域函数 | `std/scope::{let, also, run}` | `let`/`also`/`run`/`apply`/`with` | 无内置 |

### 练习
1. **入门**：给 `struct Rect { int w; int h; }` 添加 `area` 与 `perimeter` 两个 `this` 扩展函数。
2. **进阶**：写一个 `filterSum([]int xs, Fn(int) => bool pred) => int`，在 `main` 中捕获 `int threshold = 10;` 筛选求和。
3. **挑战**：串联 `run` → `also` → `let` 计算 `(x + 5) * (x + 5)` 并中途打印一次中间值。

<details>
<summary>参考思路（点击展开）</summary>

- 进阶题一定要把 `pred` 声明为 `Fn(int) => bool`（大写 `F`），否则捕获 `threshold` 会触发 `E0217`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 裸函数指针 | `fn(int) => int`（8B，不可捕获） |
| 捕获闭包 | `Fn(int) => int`（16B，可捕获） |
| 扩展函数 | `fn normSq(this Vec2 v) => float => ...;` |
| `std/scope` | `let(v, f)` / `also(v, sideEffect)` / `run(block)` |
| 关键错误码 | `E0217`（捕获闭包转裸函数指针） |
| 下一步 | [第 12 课：`defer` 与 RAII 确定性清理](12-defer-and-raii-lifetime.md) |

---

## 补充：捕获语义与 `env_ptr` 生命周期（实测行为） `深入` { #supplement-notes }

- **不可变 vs 可变捕获**：
  - 不可变 `val` 变量按**字节拷贝**进闭包环境块；
  - 可变局部变量（`is_boxed == 1`）装箱为**共享堆 cell**，闭包与外层函数读写同一份内存（双方互见修改）。
- **`env_ptr` 释放责任（诚实边界）**：虽然环境头预留了 `{ rc=1, drop_fn=0 }` 字段，但**当前代码生成尚未发出自动 `rc` 递增/递减与释放代码**；因此频繁在长生命周期循环中创建捕获闭包会持续增长堆内存。
- **为何只警告逃逸 `this`（`W0202`）**：普通捕获局部在堆环境/装箱 cell 上存活，而 `this` 是指向接收者（可能在栈上）的**裸指针**；若接收者销毁后再调用逃逸闭包即属 UB。
- **`std/thread::spawn_thread` 签名核实**：`std/thread.zx` 确实要求裸函数指针 `fn(*u8) => void`（不支持 `Fn` 捕获闭包）。
- **捕获方式对比**：Rust 区分 `Fn`/`FnMut`/`FnOnce` 与 `move`/借用；Kotlin 按引用捕获；Zynx 不可变按值、可变共享堆 cell（且无借用检查）。
---

## `v0.6` 预览更新：闭包原子 RC 与 `drop_fn` `深入` { #v06-preview-closures }

- **ABI v1 16B `{code_ptr, env_ptr}` 布局不变**，新增原子引用计数与 per-lambda `drop_fn` stub，减少长生命周期闭包泄漏。
- 捕获带 `~Class()` 析构函数的类型而未标 `@allow("copy")`，在当前 `main` 预演中直接报错 **`E0248`**（原 `v0.6.0-alpha` 为警告 `W0205`）。
