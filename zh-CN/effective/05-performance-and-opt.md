# 05 性能优化、`-O0..-O3` 与 ZIR 实践

> **一句话定位**：先测量再优化——理解四级优化标志、`-g` 降级、可选 `--zir` 标量 SSA、mini-LSRA 内层循环外提、`Arena`/`RingBuf` 热路径与 `--unchecked` 风险边界。 · **预计耗时**：12 分钟 · **前置**：[14 泛型容器、JSON 与数学](../tour/14-collections-json-and-math.md)、[16 分层内存与 `Arena`](../tour/16-allocators-and-arena.md)

## 1. 四级优化开关与 `-g` 交互

Zynx 默认永久关闭 AST 优化（`-O0`），确保编译最快且调试直观：

| 标志 | `opt.zx` 优化行为 | 适用场景 |
| --- | --- | --- |
| **`-O0`**（默认） | 跳过全部 AST 优化遍 | 日常开发、最短编译时间 |
| **`-O1`** | 1 轮常量折叠、整数代数化简、短路求值、常量 `if`/`while` 折叠、终止符后截断 + 发射层窥孔 | 轻量调试发布 |
| **`-O` / `-O2`** | 2 轮折叠 + 未使用纯局部/表达式死代码消除（DCE）+ 可执行产物不可达函数裁剪 + 扩展 LSRA / 叶子寄存器提升 | **推荐生产默认** |
| **`-O3`** | `-O2` 基础上增加：安全单表达式纯标量叶子函数内联 + 不可变局部标量常量传播 + 最多 6 轮不动点收敛 | 计算密集型热路径 |

> **`-g` / `--debug` 强制降级为 `-O0`**：开启 DWARF 调试信息时会同时关闭 AST 优化与 mini-LSRA / 叶子寄存器提升，保证断点、行号与局部变量槽位完全对应源码。另外，任何包含 `@asm` 块的函数都会**整体跳过 `opt.zx` 与 ZIR**。

---

## 2. 可选 `--zir` / `--emit=zir` 与浮点不折叠原则

`compiler_zx/zir.zx` 提供**严格可选（opt-in）**的扁平块参数 SSA 中间表示（支持 `i8`–`i64`、`bool`、`ptr`、`f32`/`f64` 标量操作，含 `ZOP_CONST_F64`/`ZOP_FADD`/`ZOP_FSUB`/`ZOP_FMUL`/`ZOP_FDIV`/`ZOP_FNEG`/`ZOP_FCMP_*`）：

```text
# 导出 ZIR 文本检查标量 SSA 结构
zynxc build --emit=zir app.zx -o app.zir

# 启用 ZIR 路径编译并运行
zynxc run --zir app.zx
```

**为什么编译器不对浮点做代数化简或十进制往返折叠？**

- 在 `compiler_zx/opt.zx` 中，代数恒等式与常量折叠**仅作用于整数类型**；浮点仅原样传播 `EX_FLOAT` 字面量的原始文本 `sval`。
- 这样可以避免破坏 IEEE-754 边界语义：`NaN` 比较全为假（仅 `!=` 为真）、`-0.0` 符号位、舍入误差与 `0.0 / 0.0` 行为在 `-O0`–`-O3` 之间保持一致。

```zynx
import "std/io/console";

fn fmath(float a, float b) => float {
    float s = a + b;
    float d = a - b;
    return -(-(s * d / 2.0));
}

fn fcmpMask(float a, float b) => int {
    int m = 0;
    if a == b { m += 1; }
    if a != b { m += 2; }
    if a < b { m += 4; }
    if a <= b { m += 8; }
    if a > b { m += 16; }
    if a >= b { m += 32; }
    return m;
}

fn main() => int {
    float r = fmath(5.0, 3.0);
    float nan = 0.0 / 0.0;
    printf("r={} c_lt={} c_nan={}\n", r as int, fcmpMask(1.5, 2.5), fcmpMask(nan, 1.0));
    return 0;
}
```

预计输出（`--zir` 与默认后端一致，`nan != 1.0` 为唯一置位比较掩码 `2`）：

```text
r=8 c_lt=14 c_nan=2
```

---

## 3. 先测量再优化：`--timings` 与 `zxprof`

不要靠猜找瓶颈。先用编译器自带的 `--timings` 归因编译阶段，再用 `std/diag/prof` + `zxprof` 分析运行时热点：

```text
# 1. 输出 load+parse / sema / codegen / emit 阶段耗时
zynxc build --timings -O2 app.zx -o app

# 2. 生成 ZPROF1 跟踪文件并用 zxprof 汇总或导出火焰图
zynxc build --timings --profile app.zprof -O2 app.zx -o app
zxprof summary app.zprof
zxprof flamegraph app.zprof > app.folded
```

在业务代码中也可以用 `std/diag/prof` 手动埋点（`prof_reset`、`prof_begin("stage")`、`prof_end("stage")`、`prof_flush("trace.zprof")`），产出的 `ZPROF1` 文件同样直接喂给 `zxprof`。

---

## 4. 面向 mini-LSRA 的内层循环外提

x64 与 ARM64 后端均内置无调用/无分支内层标量 `while` 寄存器提升（mini-LSRA；ARM64 可用 10 个被调用者保存 GPR `X19`–`X28`）：

- **把不变的指针、行首地址与长度提到内层循环外**（避免反复通过字段/双重指针寻址）。
- **保持最热内层循环简单**：避免在内层循环里插入不必要的函数调用、复杂分支或闭包。
- **注意历史基线仅供参考**：主仓库历史实测记录显示，将 `matmul_1024` 行指针外提并配合 mini-LSRA 后，在当时的 Windows x64 / ARM64 环境取得数十倍提速（绝对耗时随硬件、版本与负载变化，请按第 3 节命令在你的机器上重新实测）。

---

## 5. 热路径分配：`Arena` 与 `RingBuf<T>`

频繁 `alloc`/`free` 或动态扩容会在热点中制造碎片和系统调用开销：

1. **批处理临时数据 → `Arena`**：一次申请大块内存，循环内 bump 分配，结束时统一释放。
2. **固定窗口队列 / 事件缓冲 → `RingBuf<T>`**：预分配环形缓冲区，消除元素平移与重复扩容。

```zynx
import "std/core/arena";
import "std/collections/collections";
import "std/io/console";

fn main() => int {
    Arena scratch = Arena(4096);
    *int tmp = arenaAllocZeroed<int>(&scratch, 16);

    RingBuf<int> q = RingBuf<int>(8);
    int i = 0;
    while i < 4 {
        tmp[i] = i * 10;
        q.push(tmp[i]);
        i += 1;
    }

    int sum = 0;
    while true {
        match q.pop() {
            Some(v) => { sum += v; },
            None => { break; },
        }
    }
    printf("sum={}\n", sum);
    return 0;
}
```

预计输出：

```text
sum=60
```

---

## 6. `--unchecked` 谨慎使用守则

`zynxc build --unchecked` 会**关闭全部编译器插入的运行期安全陷阱**：

- 切片/字符串下标越界检查；
- 整数除零 / 取余零检查；
- `INT_MIN / -1` 溢出检查；
- 后缀 `!!` 的空指针/`None` 检查。

**使用建议**：仅在已经通过基准测试证实安全检查是真实热点、且所有下标/除数前置条件都已显式证明（并附上 `// SAFETY:` 注释）的最终内核中开启；日常测试、CI 与对外服务保持默认开启检查（陷阱退出码 `101`）。

## 下一站

- 进入综合工程实战 → [01 综合实战：词频统计 CLI](../guides/01-capstone-wordcount-cli.md)
- 查看编译器内部流水线与历史基准 → [编译器内部机制、ZIR 与历史性能基线](../reference/compiler-internals.md)
