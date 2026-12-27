# `zx-matrix`（`0.2.0`）

> **包元数据**：版本 `0.2.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/math`、`std/mem`、`std/result`

`Complex` 复数与行主序 IEEE-754 `f64` 稠密 RAII `Matrix` 库（承接并扩展自早期 `std/math.zx` 中的复数与矩阵类型；标量数学函数仍留在 `std/math`）。不包含绘图与动态脚本求值。

推荐使用模块限定名 **`zx_matrix::Matrix`** 与 **`zx_matrix::Complex`**，保持调用点清晰且避免同名冲突。

## 1. 导入方式

```text
zxpkg import zx-matrix-0.2.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

```zynx
// no-compile: 需先导入 zx-matrix (0.2.0)
import "zx-matrix" as zx_matrix;
```

## 2. 常量与 `Complex` 复数 API

- **`MATRIX_SINGULAR_EPS` (`1e-12`)**：默认相对奇异阈值；当 `math::absFloat(pivot) <= MATRIX_SINGULAR_EPS * maxAbs` 时视作奇异/数值零。
- **`Complex`**：`complexNew(re, im)`、`complexAdd`、`complexSub`、`complexMul`、`complexDiv`、`complexConj`、`complexAbsSq`、`complexAbs`。

## 3. `Matrix` 核心 API 速查

| 分类 | API | 说明 |
| --- | --- | --- |
| **构造与工厂** | `Matrix(rows, cols)`、`zeros`、`ones`、`eye`、`diag`、`linspace(a, b, count: n)`、`arange(start, step, stop)`、`fromRows`、`tryFromRows` | 工厂返回堆 `*zx_matrix::Matrix`（需 `delete` 释放）；`tryFromRows` 拒绝锯齿字面量与未闭合 `[` |
| **形状与拼接** | `reshapeInto`、`sliceInto`、`hcatInto`、`vcatInto`、`transposeFrom` / `transposeInto`、`swapRows` | `*Into` API 拒绝非法别名（如 `sliceInto` 目标等于源） |
| **逐元素与广播** | `elemSqrtInPlace`、`elemPowIntInPlace`、`hadamardInPlace`、`elemDivInPlace`、`addScalar`、`addRowVecInPlace`、`addColVecInPlace` | `elemDivInPlace` 遇零返回 `false` 且不破坏原矩阵 |
| **归约、范数与向量** | `sum` / `sumInto(..., axis: 0\|1)`、`mean` / `meanInto(..., axis: 0\|1)`、`minVal`、`maxVal`、`norm` / `frobeniusNorm`、`norm1`、`normInf`、`dot`、`crossInto`、`outerInto` | 支持命名参数 `axis:` 与 `count:` |
| **矩阵乘法** | `mulInto(&a, &b)`、`matMulInto(a, b, out)` | 行主序 4 行展开 `i-k-j` 乘法，兼容 `0.1.0` `rawData()` 布局 |
| **分解与求解** | `trace`、`det`、`luInto(l, u, p)`、`qrInto(q, r)`、`cholInto(l)`、`solveInto(b, x)`、`invInto` / `inverseInto` | 带主元 LU（`P*A == L*U`）、Householder QR（`Q*R == M`）、对称正定 Cholesky（`A == L*L^T`）；拒绝奇异矩阵、零矩阵与源/目标别名 |

## 4. 最小用法示例

```zynx
// no-compile: 需要官方包 zx-matrix (0.2.0)
import "std/console";
import "std/result";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    zx_matrix::Complex z = zx_matrix::complexNew(3.0, 4.0);
    printf("|z|={}\n", zx_matrix::complexAbs(z)); // 5.0

    *zx_matrix::Matrix a = zx_matrix::fromRows("[0, 2, 1; 1, -2, -3; -1, 1, 2]");
    *zx_matrix::Matrix rhs = zx_matrix::fromRows("[7, -2; -12, 4; 7, -3]");
    *zx_matrix::Matrix x = zx_matrix::zeros(3, 2);
    *zx_matrix::Matrix l = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix u = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix p = zx_matrix::zeros(3, 3);
    defer freeMat(a);
    defer freeMat(rhs);
    defer freeMat(x);
    defer freeMat(l);
    defer freeMat(u);
    defer freeMat(p);

    if zx_matrix::solveInto(a, rhs, x) && a.luInto(l, u, p) {
        printf("det={} x00={}\n", zx_matrix::det(a), x.get(0, 0)); // det=1.0 x00=1.0
        return 0;
    }
    return 1;
}
```
