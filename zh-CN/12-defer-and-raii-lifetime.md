# 第 12 课：`defer` 与 RAII 确定性清理

[← 上一课](11-closures-and-scope-helpers.md) | [目录](../README.md) | [下一课 →](13-classes-interfaces-and-oop.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 11 课](11-closures-and-scope-helpers.md)。
- **本课目标**：
  1. 掌握 `defer callExpr;` 的词法作用域、**LIFO（后进先出）** 执行顺序与参数即时求值语义。
  2. 理解 `defer` 与类对象析构 `~ClassName()` 如何在同一清理栈中交织执行。
  3. 明确知道哪些控制流**会**触发清理（块退出、`return`、`try` 提前返回、`break`/`continue`、`goto` 跳出块），哪些**不会**触发清理（`panic`、退出码 `101` 陷阱、`exit_proc`）。
  4. 规避 `E0218`（非法 `defer` 位置、非调用表达式、`goto` 跨越 `defer`）。

> **本课新词（点开看人话解释）**：[作用域](glossary.md#scope) · [LIFO](glossary.md#lifo) · [`defer`](glossary.md#defer) · [RAII](glossary.md#raii)

---

## 2. 核心原理：每个块退出时都有一条确定性的 LIFO 清理链 `深入` { #core-model }

```text
进入块 {
    defer closeA();      // 注册 #1
    Guard g = Guard();   // 注册 #2 (~Guard)
    defer closeB();      // 注册 #3
    if err {
        return 1;        // 按 #3 -> #2 -> #1 执行！
    }
}                        // 正常退出同样按 #3 -> #2 -> #1 执行！
```

与 Go 不同：**Zynx 的 `defer` 是词法块级（不是函数级），且在编译期展开，零运行时链表分配。**

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：LIFO 顺序、块级作用域与参数即时求值

```zynx
import "std/console";

fn logStep(int id) => void {
    printf("step {}\n", id);
}

fn main() => int {
    int x = 1;
    defer logStep(x); // 在此求值 x == 1，函数末尾打印 step 1
    x = 2;
    {
        defer logStep(20);
        defer logStep(30);
        printf("inside inner\n");
    } // 此处立即执行：step 30 -> step 20
    printf("after inner\n");
    return 0;
} // 此处执行：step 1
```

预计输出：
```text
inside inner
step 30
step 20
after inner
step 1
```

### 示例 2：`defer` 保护堆内存与 `try` 提前返回

```zynx
import "std/console";
import "std/mem";
import "std/result";

fn releaseBuf(*u8 p) => void {
    free(p);
    printf("buffer released\n");
}

fn mayFail(bool fail) => Result<int, str> {
    if fail { return Result::Err("boom"); }
    return Result::Ok(42);
}

fn process(bool fail) => Result<int, str> {
    *u8 scratch = allocZeroed<u8>(64);
    defer releaseBuf(scratch); // 无论 Ok 还是 try 提前 Err，都会释放！
    int v = try mayFail(fail);
    printf("got {}\n", v);
    return Result::Ok(v);
}

fn main() => int {
    match process(true) {
        Ok(v) => printf("ok={}\n", v),
        Err(e) => printf("err={}\n", e),
    }
    return 0;
}
```

预计输出：

```text
buffer released
err=boom
```

### 示例 3：`goto` 跳出含 `defer` 的块

`goto` 可以合法地从内层块**跳出**到外层标签——编译器会在跳转前按 LIFO 顺序补齐退出块内已注册的 `defer`：

```zynx
import "std/console";

fn trace(str s) => void {
    printf("{}\n", s);
}

fn main() => int {
    {
        defer trace("inner cleanup");
        trace("before goto");
        goto done;
    }
done:
    trace("at done");
    return 0;
}
```

预计输出：

```text
before goto
inner cleanup
at done
```

---

## 4. 底层原理与边界 `深入` { #under-the-hood }

| 事件 | 是否执行已注册的 `defer` / `~Class()`？ |
| --- | --- |
| 词法块正常结束 `}` | **是**（按 LIFO） |
| `return` / `try` 提前返回 `Err` | **是**（内层到外层按 LIFO） |
| `break` / `continue` / 合法 `goto` 跳出块 | **是**（执行被离开的块的清理） |
| `std/os::panic` / `panicCode`（退出码 `1`） | **否**（直接结束进程） |
| 越界 / 除零 / `!!` 陷阱（退出码 `101`） | **否**（无异常栈展开） |
| `std/os::exit_proc(code)` | **否**（直接退出进程） |

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0218]: invalid defer statement
```
常见触发原因有 3 类：
1. `defer` 后面写的不是函数调用或析构调用（例如 `defer x = 0;`）。
2. 把 `defer` 放进禁止位置（当前 `if` / `while` / `match` 内部禁止直接写 `defer`，报 `E0218`；请放到外层函数或单独辅助函数体内，若需每轮循环清理请在循环内调用辅助函数）。
3. `goto` **跨越**了某个 `defer` 注册点（跳进了 `defer` 之后的标签，导致清理状态不确定）。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 语言 | 清理机制 | 作用域 | 参数求值时机 | 运行时开销 |
| --- | --- | --- | --- | --- |
| **Zynx** | `defer` + `~Class()` | 词法块级 | 注册时求值 | 零（编译期展开） |
| **Go** | `defer` | 函数级 | 注册时求值 | 栈/堆 defer 链表 |
| **Zig** | `defer` / `errdefer` | 词法块级 | 执行时求值 | 零（编译期展开） |
| **Rust** | `Drop` trait | 词法块级 | 析构时 | 零（编译期展开） |

### 练习
1. **入门**：在一个循环体内写 `defer`，观察它是在每次迭代结束时执行，还是函数结束时执行。
2. **进阶**：写一个带 `~ScopeTag()` 析构的类，在同一个函数里和两条 `defer` 语句交错声明，打印验证精确的 LIFO 顺序。
3. **挑战**：写一个故意触发 `E0218` 的 `goto` 跨 `defer` 小程序，用 `zynxc build` 验证诊断码后再修复。

<details>
<summary>参考思路（点击展开）</summary>

- 入门题中因为 Zynx 的 `defer` 是**词法块级**，所以在循环体 `{ ... }` 内注册的 `defer` 会在**每一次迭代末尾**执行！

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 规则 | 结论 |
| --- | --- |
| 执行顺序 | 词法块级 LIFO，与 `~Class()` 交织 |
| 参数求值 | 在 `defer` 语句处立即求值并保存 |
| 合法表达式 | 必须是调用表达式（如 `defer free(p);`） |
| `panic` / `101` | **不**执行 `defer` / 析构 |
| 关键错误码 | `E0218` |
| 下一步 | [第 13 课：类、接口、多态与 `new`/`delete`](13-classes-interfaces-and-oop.md) |

---

[← 上一课](11-closures-and-scope-helpers.md) | [目录](../README.md) | [下一课：类、接口、多态与 `new`/`delete` →](13-classes-interfaces-and-oop.md)

## 补充：`defer` 参数求值、多出口展开与练习说明 `深入` { #supplement-notes }

- **`defer` 参数在注册处即时求值**：若先 `defer free(buf);` 再执行 `buf = realloc_bytes(buf, ...);`，退出时 `defer` 释放的仍是**旧指针**（导致悬垂释放/UAF）！涉及 `realloc` 时应改用 RAII 类或手动管理。
- **`return expr` 顺序**：先将返回值 `expr` 求值写入返回槽，再按 LIFO 执行所有活跃 `defer` 与 `~Class()`；若某个 `defer` 内部调用 `panic` / `exit_proc`，**后续清理会被中断不再执行**。
- **代码体积权衡**：编译期展开没有运行时栈展开表开销，但多个 `return`/`try` 出口会各自内联一份清理指令序列。
- **示例预期输出**：示例 2（LIFO 嵌套）与示例 3（`goto done;`）均在离开内层作用域前按注册逆序打印清理标记。
- **练习 1 提示**：勿在 `while` 循环体内直接写 `defer`（会触发 `E0218`）；请把单轮逻辑抽成 `fn step()` 并在 `step` 内写 `defer`。
