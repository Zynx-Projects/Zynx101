# `zx-matrix`（0.2.0）：复数与稠密矩阵

[总览](index.md) | [English](../../en/packages/zx-matrix.md)

`zx-matrix` 迁自原 `std/math.zx` 中的 `Complex` 与 `Matrix`，并在 `0.2.0` 中扩展为涵盖常用工厂、切片/拼接、广播、归约、范数与线性代数分解的纯 Zynx 稠密矩阵库。绘图（`zx-plot`）与动态脚本解释不在范围内。

## 隐式 `std/` 依赖

- `std/math`（复用基础标量与 FDLIBM 超越函数）
- `std/mem`、`std/result`

## 布局与兼容性

- 行主序 IEEE-754 `f64`（`float`）存储，保持与 `0.1.0` `rawData()` 兼容，并保留缓存友好的 4 行展开 `i-k-j` 矩阵乘法路径。
- `std/math.zx` 已移除 `Complex` 与 `Matrix`；在消费者侧推荐显式使用限定类型 **`zx_matrix::Matrix`** 与 **`zx_matrix::Complex`**（需 `Zynx >= 0.6.0-beta.1`）。
- 奇异阈值常量：`MATRIX_SINGULAR_EPS = 1e-12`（主元绝对值 `<= MATRIX_SINGULAR_EPS * maxAbs` 视为奇异/数值零）。

## 公开 API 分类

| 分类 | 主要符号 | 说明 |
| --- | --- | --- |
| 复数 | `Complex`、`complexNew`/`complexAdd`/`complexSub`/`complexMul`/`complexDiv`/`complexConj`/`complexAbsSq`/`complexAbs` | 纯值结构体，无隐藏堆分配 |
| 矩阵构造 | `zeros`/`ones`/`eye`/`diag`/`linspace`/`arange`/`tryFromRows`/`fromRows` | 稠密 RAII `Matrix` 工厂与字面量文本解析 |
| 形状与拼接 | `reshapeInto`/`sliceInto`/`hcatInto`/`vcatInto`/`swapRows` | 显式目标缓冲接口 |
| 逐元素 / 广播 / 向量 | 逐元素运算、广播、`crossInto`/`outerInto`、`transposeInto`/`matMulInto` | 零隐藏分配的 `*Into` 契约 |
| 归约与范数 | `sum`/`sumInto`、`mean`/`meanInto`、`norm`（Frobenius）、`trace` | 支持标量或指定 `axis` 归约 |
| 线性代数 | `det`、`solveInto`、`invInto`、`luInto`、`qrInto`、`cholInto` | 基于相对奇异阈值 `MATRIX_SINGULAR_EPS` |

## 使用示例

```zynx
// no-compile
import "zx-matrix" as zx_matrix;
import "std/console";

fn main() => int {
    *zx_matrix::Matrix a = zx_matrix::fromRows("2 1; 1 3");
    *zx_matrix::Matrix b = zx_matrix::fromRows("1; 2");
    *zx_matrix::Matrix x = zx_matrix::zeros(2, 1);
    defer delete a;
    defer delete b;
    defer delete x;
    if !zx_matrix::solveInto(a, b, x) {
        return 1;
    }
    printf("det=%.1f x0=%.3f\n", zx_matrix::det(a), x.get(0, 0));
    return 0;
}
```

- 标量数学与 FDLIBM 精度说明仍保留在[第 17 课](../17-math-complex-and-matrix.md)。
