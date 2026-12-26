# 第 17 课：数学库、复数与 `Matrix`

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 16 课](16-collections-and-json.md)。
- **本课目标**：
  1. 掌握 `std/math` 的常量（`PI`、`E`）、标量函数（`sqrtFloat`、`powInt`、`clampInt`/`clampFloat`）与复数 `Complex` 运算。
  2. 熟练使用 RAII 稠密行主序矩阵 `Matrix`（创建、读写、缩放、相加、转置、Frobenius 范数与 `mulInto`）。
  3. 理解 `Matrix.mulInto` 为何采用**预分配输出 + 行指针外提 + 4 行复用 `bRow[j]`**（它配合 x64 mini-LSRA 在特定基准上带来了 **69.6×–77.7×** 加速！）。

---

## 2. 核心原理：没有运算符重载，但有清晰的零隐藏分配 API `深入` { #core-model }

Zynx `0.5.0` 不支持 `@operator` 或重载 `+`/`*`。对于矩阵乘法，如果写成 `C = A * B`，每次调用都可能隐式堆分配新矩阵；`std/math::Matrix` 选择把输出缓冲显式传为接收者：

```text
c.mulInto(&a, &b)   // 要求 a、b 与 c 不指向同一块矩阵（非别名契约）
```

行主序存储布局：

```text
Matrix(2, 3):  [ (0,0) (0,1) (0,2) | (1,0) (1,1) (1,2) ]
下标公式：     data[r * colCount + c]
```

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：标量工具函数与复数 `Complex`（`Complex` 已迁至 `zx-matrix`）

```zynx
// no-compile
import "std/console";
import "std/math";

fn main() => int {
    printf("pi={} e={} sqrt2={} pow={}\n",
           PI, E, sqrtFloat(2.0), powInt(3, 5));
    printf("clampI={} clampF={}\n",
           clampInt(15, 0, 10), clampFloat(-0.5, 0.0, 1.0));

    Complex a = complexNew(3.0, 4.0);
    Complex b = complexNew(1.0, -2.0);
    Complex sum = complexAdd(a, b);
    Complex prod = complexMul(a, b);
    Complex cj = complexConj(a);
    printf("sum=({},{}) prod=({},{}) |a|={} conj=({},{})\n",
           sum.re, sum.im, prod.re, prod.im, complexAbs(a), cj.re, cj.im);
    return 0;
}
```

预计输出：

```text
pi=3.141592 e=2.718281 sqrt2=1.414213 pow=243
clampI=10 clampF=0
sum=(4,2) prod=(11,-2) |a|=5 conj=(3,-4)
```

### 示例 2：`Matrix` 运算与 `mulInto`（`Matrix` 已迁至 `zx-matrix`）

```zynx
// no-compile
import "std/console";
import "std/math";

fn main() => int {
    Matrix a = Matrix(2, 3);
    a.set(0, 0, 1.0);
    a.set(0, 1, 2.0);
    a.set(0, 2, 3.0);
    a.set(1, 0, 4.0);
    a.set(1, 1, 5.0);
    a.set(1, 2, 6.0);

    Matrix b = Matrix(3, 2);
    b.set(0, 0, 7.0);
    b.set(0, 1, 8.0);
    b.set(1, 0, 9.0);
    b.set(1, 1, 10.0);
    b.set(2, 0, 11.0);
    b.set(2, 1, 12.0);

    Matrix c = Matrix(2, 2);
    bool ok = c.mulInto(&a, &b);
    printf("ok={} c=[[{} {}], [{} {}]] norm={}\n",
           ok, c.get(0, 0), c.get(0, 1), c.get(1, 0), c.get(1, 1), c.frobeniusNorm());

    Matrix t = Matrix(3, 2);
    t.transposeFrom(&a);
    printf("t(2,1)={}\n", t.get(2, 1)); // 6
    return 0;
}
```

预计输出：

```text
ok=true c=[[58 64], [139 154]] norm=224.715375
t(2,1)=6
```

### 示例 3：`std/math` 超越函数（`0.4.0` FDLIBM）

`0.4.0` 新增 `sin`、`cos`、`tan`、`atan`、`atan2`、`exp`、`log`、`log2`、`pow`、`floor`、`ceil`、`round`、`fmod`、`isnan`、`isinf`：

```zynx
import "std/console";
import "std/math";
import "std/mem";
import "std/string";

fn main() => int {
    str s0 = formatFloat(sin(0.0), 2);
    str c0 = formatFloat(cos(0.0), 2);
    str e1 = formatFloat(exp(1.0), 4);
    str l1 = formatFloat(log(E), 2);
    printf("sin0={} cos0={} exp1={} logE={}\n", s0, c0, e1, l1);
    str_free(s0);
    str_free(c0);
    str_free(e1);
    str_free(l1);
    return 0;
}
```

预计输出：

```text
sin0=0.00 cos0=1.00 exp1=2.7183 logE=1.00
```

> **拆包说明（`v0.6` 预览）**：`Complex` 与 `Matrix` 已从 `std/math.zx` 迁出至官方独立包 [`zx-matrix` `0.2.0`](packages/zx-matrix.md)（仍通过 `import "zx-matrix" as zx_matrix;` 使用）。`std/math` 现仅保留常量与标量 / FDLIBM 超越函数。本课中的 `Complex`/`Matrix` 演示块标注 `// no-compile` 以反映拆包后状态。

---

## 4. 底层原理：`0.5.0` 矩阵乘从 105 s 提速到 1.35 s 的秘密 `深入` { #under-the-hood }

在 `std/math.zx` 的 `Matrix.mulInto` 中，内层循环做了两件关键优化：
1. **外提行基址指针**：在 `j` 循环外提前计算 `c0..c3`、`a0..a3` 和 `bRow`，避免内层重复做乘法索引。
2. **4 行分块复用 `bRow[j]`**：每次只加载一次 `bv = bRow[j]`，同时更新 4 行输出 `c0[j]..c3[j]`，降低 `B` 行元素的重复加载次数（实际带宽收益受缓存层级与寄存器驻留影响）。

```text
x64 后端 mini-LSRA（非 -g 模式自动启用）：
  - 将无调用、无分支内层标量 while 循环的局部 int / float / 指针提升至物理寄存器
  - 直接生成 SIB [base + idx*8] 与 SSE2 movsd 指令
  - 结果（`--unchecked`、无 `-g`、仅 x64 mini-LSRA；ARM64 暂未实现）：1024×1024 `f64` 从 105,163 ms 降至 1,510 ms（Windows x64 实机）/ 1,380 ms（Linux x64 VM），加速比 **69.6×–77.7×**（约 `1.56 GFLOP/s`，详见[附录 D](appendix-d-internals-and-perf.md)）。
```

> 详见 [附录 D：0.5.0 编译器内部机制与性能优化实战](appendix-d-internals-and-perf.md)。

---

## 5. 常见陷阱与安全提示 `深入` { #safety-and-pitfalls }

- **禁止别名**：`a.mulInto(&a, &b)` 或 `a.transposeFrom(&a)` 会边读边覆写源数据，属于未定义结果。务必准备独立的输出矩阵！
- **越界行为**：`Matrix.get(r, c)` 在越界时静默返回 `0.0`，`Matrix.set` 返回 `false`（不会触发退出码 `101`）；如需极速内层循环可直接通过 `rawData()` 拿 `*float`（需自行确保边界正确）。
- **`complexDiv` 除零**：分母为 `0` 时遵循 IEEE-754 产生 `NaN`/`Inf`。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 操作 | Zynx `std/math` | Python NumPy | C (手写/BLAS) |
| --- | --- | --- | --- |
| 复数 | `Complex` 结构体 + 函数 | 内置 `complex` | `<complex.h>` |
| 矩阵乘 | `c.mulInto(&a, &b)` | `c = a @ b` | `cblas_dgemm` |
| 内存释放 | `~Matrix()` 自动 RAII | GC/引用计数 | 手动 `free` |

### 练习
1. **入门**：构造一个 3×3 单位矩阵（`setIdentity()`），缩放 `3.0`，计算并打印 `frobeniusNorm()`（应接近 `sqrt(27)`）。
2. **进阶**：验证复数乘法恒等式 `|a * b| == |a| * |b|`（比较差值绝对值 `< 1e-12`）。
3. **挑战**：写一个 `mulMatrix64` 小程序用 `std/time::clock_monotonic_ns()` 测量 64×64 矩阵乘耗时（分别测试默认编译与 `--unchecked`）。

<details>
<summary>参考思路（点击展开）</summary>

- 挑战题中 `dtNs = clock_monotonic_ns() - startNs`，除以 `1000000` 即可得到毫秒数。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 常量 | `PI` / `E` |
| 标量 | `absInt`/`minInt`/`maxInt`/`clampInt`、`sqrtFloat`/`powInt` |
| 复数 | `complexNew`/`Add`/`Sub`/`Mul`/`Div`/`Conj`/`AbsSq`/`Abs` |
| 矩阵 | `Matrix(r, c)`、`set`/`get`/`fill`/`setIdentity`/`scale`/`addInPlace` |
| 矩阵乘/转置 | `c.mulInto(&a, &b)` / `t.transposeFrom(&a)`（禁止别名） |
| 下一步 | [第 18 课：模块、`.zm` 清单与 `.zp` 包](18-modules-manifests-and-packages.md) |

---

## 补充：`Matrix` 与标量函数边界 `深入` { #supplement-notes }

- **`Matrix` 为 Move-Only RAII 类**：按值拷贝会触发双重释放，请通过 `*Matrix` 传递；`rawData()` 指针仅在 `Matrix` 存活期间有效。
- **维度与失败语义**：构造时负数维度被钳制为 `0`；`mulInto`/`addInPlace` 维度不匹配返回 `false`；`get` 越界返回 `0.0`、`set` 越界返回 `false`（刻意采用库级静默策略而非触发切片 `101` 陷阱）。
- **标量函数边界**：`complexDiv` 除零产生 IEEE-754 `NaN`/`Inf`（`std/math.zx` 明示）；`sqrtFloat(x <= 0.0)` 返回 `0.0`；`powInt(base, exp <= 0)` 返回 `1` 且整数乘法采用补码回绕。
