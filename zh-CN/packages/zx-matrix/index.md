# `zx-matrix`（`0.2.1`）：简介与 API 总览

> **包元数据**：版本 `0.2.1` · 适用 **`Zynx >= 0.6.0`**（`v0.8.0-alpha.1` 已验证） · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/math/math`、`std/core/mem`、`std/core/result`

`zx-matrix` 提供双精度复数 `Complex` 与行主序 IEEE-754 `f64` 稠密 RAII 矩阵 `Matrix`（标量数学辅助函数与超越函数仍留在 `std/math/math`，详见 [14 集合、JSON 与标量数学](../../tour/14-collections-json-and-math.md)）。绘图与动态脚本执行不在本包范围内。

## 关键约定与诊断边界

- **推荐类型限定**：始终使用模块限定名 `zx_matrix::Matrix` 与 `zx_matrix::Complex`，既清晰又避免同名冲突。
- **命名参数调用边界（`E0100`）**：在 `zynxc 0.8.0-alpha.1` 中，带命名参数的调用（`linspace(..., count: 5)`、`sumInto(..., axis: 0)`、`meanInto(..., axis: 1)`）必须省略模块前缀直接调用（例如 `linspace(0.0, 1.0, count: 5)`）；若添加模块前缀（如 `zx_matrix::linspace(..., count: 5)`）会触发语法错误 `E0100`（见 [错误码与标准库速查](../../reference/errors-and-stdlib.md)）。
- **奇异阈值 `MATRIX_SINGULAR_EPS`**：默认值为 `1e-12`，按 `maxAbs` 缩放判定（`absFloat(pivot) <= 1e-12 * maxAbs`）。奇异矩阵或零矩阵的 `det` 返回 `0.0`，`solveInto` / `invInto` / `cholInto` 返回 `false`。

## 前置条件与两种导入方式

- 已安装 `Zynx >= 0.6.0` 工具链（含 `zynxc` 与 `std/`）。
- 已获取 `zx-matrix-0.2.1.zp`（或本地包目录中的 `zx-matrix.zp`）。

**方式一：`zxpkg import`**（校验 SHA-256，适用于工程项目）：

```text
zxpkg import zx-matrix-0.2.1.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

**方式二：`zynxc -L <包目录>`**（适用于本地开发与文档验证）：

```text
zynxc build main.zx --std-dir <std目录> -L <包含 zx-matrix.zp 的目录> -o app.exe
```

更多容器格式（`ZPX1` + `ZXA1`）与锁文件说明见 [离线 `.zp` 打包与使用指南](../guide.md)。

## 完整 API 总览

| 分类 | API |
| --- | --- |
| **常量** | `MATRIX_SINGULAR_EPS` (`1e-12`) |
| **`Complex`** | `complexNew`、`complexAdd`、`complexSub`、`complexMul`、`complexDiv`、`complexConj`、`complexAbsSq`、`complexAbs` |
| **构造与工厂** | `Matrix(r, c)`、`zeros`、`ones`、`eye`、`diag`、`linspace(a, b, count:)`、`arange(start, step, stop)`、`fromRows`、`tryFromRows` |
| **基础与查询** | `rows`、`cols`、`isSquare`、`get`、`set`、`fill`、`setIdentity`、`swapRows`、`copyFrom`、`approxEqual`、`rawData` |
| **形状与拼接** | `reshapeInto`、`sliceInto`、`hcatInto`、`vcatInto`、`transposeFrom`、`transposeInto` |
| **逐元素与广播** | `scale`、`addScalar`、`addInPlace`、`subInPlace`、`hadamardInPlace`、`elemDivInPlace`、`elemPowIntInPlace`、`elemSqrtInPlace`、`addRowVecInPlace`、`addColVecInPlace` |
| **归约、范数与向量** | `sum`/`sumAll`/`sumAxisInto`/`sumInto(..., axis:)`、`mean`/`meanAll`/`meanAxisInto`/`meanInto(..., axis:)`、`minVal`、`maxVal`、`norm`/`frobeniusNorm`、`norm1`、`normInf`、`dot`、`crossInto`、`outerInto` |
| **乘法、求解与分解** | `mulInto`/`matMulInto`、`trace`、`det`、`luInto`、`qrInto`、`cholInto`、`solveInto`、`inverseInto`/`invInto` |

## 阅读路线

| 篇章 | 内容概要 | 适用阶段 |
| --- | --- | --- |
| **1. [`basics.md`](basics.md)** | 第 1–3 步：`Complex` 运算、构造与 `tryFromRows`、形状变换/切片/拼接、逐元素与零除保护、广播、按轴归约、范数、向量运算、基础陷阱与入门练习 | 首次使用 `zx-matrix` |
| **2. [`advanced.md`](advanced.md)** | 第 4 步与综合实战：`det`/`solveInto`/`invInto`/LU/QR/Cholesky、奇异与零矩阵、普通最小二乘线性回归、所有权与别名陷阱、4 行展开 `i-k-j` `mulInto` 内部布局、进阶与挑战练习 | 数值求解、分解与性能优化 |

- 相关文档：[官方包总览](../index.md) · [离线 `.zp` 打包与使用指南](../guide.md) · [从 `v0.5.0` 迁移至 `v0.6.0`](../../reference/v05-to-v06-migration.md)
- 开始动手：[基础教程（`basics.md`）](basics.md)
