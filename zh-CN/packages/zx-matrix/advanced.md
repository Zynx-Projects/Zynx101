# `zx-matrix`（`0.2.1`）：进阶实战

> **前置条件**：已完成 [基础教程（`basics.md`）](basics.md) 中的 `Complex`、工厂函数、`defer freeMat` 所有权模式与 `*Into` 缓冲复用（完整 API 清单见 [简介与 API 总览](index.md)）。

---

## 第 4 步：线性方程组求解与 LU / QR / Cholesky 分解

所有分解与求解接口都显式检查**奇异阈值 `MATRIX_SINGULAR_EPS = 1e-12`**（相对 `maxAbs`）、矩阵形状与输出指针别名：

- **带主元 LU（`luInto`）**：满足 `P * A == L * U`；
- **Householder QR（`qrInto`）**：对高矩阵 `m x n` 生成正交 `Q`（`m x m`，`Q^T * Q == I`）与上三角 `R`（`m x n`，`Q * R == M`）；
- **Cholesky（`cholInto`）**：仅接受对称正定矩阵（`A == L * L^T`），拒绝非对称或不定矩阵；
- 奇异矩阵或零矩阵的 `det` 返回 `0.0`，`solveInto` / `invInto` / `cholInto` 返回 `false`。

```zynx
// requires-pkg: zx-matrix
import "std/io/console";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    float eps = 1e-9;
    *zx_matrix::Matrix a = zx_matrix::fromRows("[0, 2, 1; 1, -2, -3; -1, 1, 2]");
    *zx_matrix::Matrix rhs = zx_matrix::fromRows("[7, -2; -12, 4; 7, -3]");
    *zx_matrix::Matrix x = zx_matrix::zeros(3, 2);
    *zx_matrix::Matrix inv = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix prod = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix eye3 = zx_matrix::eye(3);
    defer freeMat(a); defer freeMat(rhs); defer freeMat(x);
    defer freeMat(inv); defer freeMat(prod); defer freeMat(eye3);

    bool solveOk = zx_matrix::solveInto(a, rhs, x);
    zx_matrix::invInto(a, inv);
    zx_matrix::matMulInto(a, inv, prod);
    printf("det={} solveOk={} x00={} invOk={}\n", zx_matrix::det(a), solveOk, x.get(0, 0), prod.approxEqual(eye3, eps));

    // LU: P * A == L * U
    *zx_matrix::Matrix l = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix u = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix p = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix pa = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix lu = zx_matrix::zeros(3, 3);
    defer freeMat(l); defer freeMat(u); defer freeMat(p); defer freeMat(pa); defer freeMat(lu);
    a.luInto(l, u, p);
    zx_matrix::matMulInto(p, a, pa);
    zx_matrix::matMulInto(l, u, lu);
    printf("lu_ok={}\n", pa.approxEqual(lu, eps));

    // Householder QR: Q^T * Q == I 与 Q * R == M
    *zx_matrix::Matrix m = zx_matrix::fromRows("[1, -1, 4; 1, 4, -2; 1, 4, 2; 1, -1, 0]");
    *zx_matrix::Matrix q = zx_matrix::zeros(4, 4);
    *zx_matrix::Matrix r = zx_matrix::zeros(4, 3);
    *zx_matrix::Matrix qt = zx_matrix::zeros(4, 4);
    *zx_matrix::Matrix qtq = zx_matrix::zeros(4, 4);
    *zx_matrix::Matrix qr = zx_matrix::zeros(4, 3);
    *zx_matrix::Matrix eye4 = zx_matrix::eye(4);
    defer freeMat(m); defer freeMat(q); defer freeMat(r);
    defer freeMat(qt); defer freeMat(qtq); defer freeMat(qr); defer freeMat(eye4);
    m.qrInto(q, r);
    zx_matrix::transposeInto(q, qt);
    zx_matrix::matMulInto(qt, q, qtq);
    zx_matrix::matMulInto(q, r, qr);
    printf("qr_ortho={} qr_recon={}\n", qtq.approxEqual(eye4, eps), qr.approxEqual(m, eps));

    // Cholesky: SPD 矩阵成功，非对称与不定矩阵拒绝
    *zx_matrix::Matrix spd = zx_matrix::fromRows("[4, 12, -16; 12, 37, -43; -16, -43, 98]");
    *zx_matrix::Matrix chL = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix chLt = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix chP = zx_matrix::zeros(3, 3);
    *zx_matrix::Matrix indef = zx_matrix::fromRows("[1, 2; 2, 1]");
    *zx_matrix::Matrix ch2 = zx_matrix::zeros(2, 2);
    *zx_matrix::Matrix sing = zx_matrix::fromRows("[1, 2, 3; 4, 5, 6; 5, 7, 9]");
    *zx_matrix::Matrix zero = zx_matrix::zeros(3, 3);
    defer freeMat(spd); defer freeMat(chL); defer freeMat(chLt); defer freeMat(chP);
    defer freeMat(indef); defer freeMat(ch2); defer freeMat(sing); defer freeMat(zero);
    spd.cholInto(chL);
    zx_matrix::transposeInto(chL, chLt);
    zx_matrix::matMulInto(chL, chLt, chP);
    printf("chol_ok={} rej_nonsym={} rej_indef={}\n", chP.approxEqual(spd, eps), !a.cholInto(chL), !indef.cholInto(ch2));
    printf("sing_det={} sing_solve={} zero_inv={}\n", sing.det(), sing.solveInto(eye3, chL), zero.inverseInto(chL));
    return 0;
}
```

预计输出：

```text
det=1 solveOk=true x00=1 invOk=true
lu_ok=true
qr_ortho=true qr_recon=true
chol_ok=true rej_nonsym=true rej_indef=true
sing_det=0 sing_solve=false zero_inv=false
```

---

## 综合实战：普通最小二乘线性回归

给定 5 个带噪声采样点 `(1, 3.1), (2, 4.9), (3, 7.2), (4, 8.8), (5, 11.0)`，使用正规方程 `A^T A θ = A^T y` 拟合直线 `y = m*x + b`，同时计算残差向量 `r = A*θ - y` 的 Frobenius 范数。

```zynx
// requires-pkg: zx-matrix
import "std/io/console";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    // 设计矩阵 A = [x_i, 1.0]，目标向量 y
    *zx_matrix::Matrix a = zx_matrix::fromRows("[1, 1; 2, 1; 3, 1; 4, 1; 5, 1]");
    *zx_matrix::Matrix y = zx_matrix::fromRows("[3.1; 4.9; 7.2; 8.8; 11.0]");
    *zx_matrix::Matrix at = zx_matrix::zeros(2, 5);
    *zx_matrix::Matrix ata = zx_matrix::zeros(2, 2);
    *zx_matrix::Matrix aty = zx_matrix::zeros(2, 1);
    *zx_matrix::Matrix theta = zx_matrix::zeros(2, 1);
    *zx_matrix::Matrix pred = zx_matrix::zeros(5, 1);
    defer freeMat(a); defer freeMat(y); defer freeMat(at);
    defer freeMat(ata); defer freeMat(aty); defer freeMat(theta); defer freeMat(pred);

    zx_matrix::transposeInto(a, at);
    zx_matrix::matMulInto(at, a, ata);
    zx_matrix::matMulInto(at, y, aty);

    if !zx_matrix::solveInto(ata, aty, theta) {
        printf("regression failed: singular normal matrix\n");
        return 1;
    }
    zx_matrix::matMulInto(a, theta, pred);
    pred.subInPlace(y);
    printf("slope={} intercept={} residual_norm={}\n",
        theta.get(0, 0), theta.get(1, 0), pred.frobeniusNorm());
    return 0;
}
```

预计输出：

```text
slope=1.969999 intercept=1.09 residual_norm=0.301662
```

---

## 所有权与常见陷阱

- **空安全释放**：所有工厂函数（`zeros`、`ones`、`eye`、`diag`、`linspace`、`arange`、`fromRows`、`tryFromRows`）均返回堆指针 `*zx_matrix::Matrix`，配合 `defer freeMat(p)` 防止提前返回泄漏或 `null` 误删。
- **Move-Only（`E0248`）**：`zx_matrix::Matrix` 带有 `~Matrix()` 析构函数，按值拷贝或闭包捕获会触发 `E0248`；跨函数或容器传递时请统一使用 `*zx_matrix::Matrix` 指针。
- **`*Into` 别名拒绝**：`reshapeInto`、`sliceInto`、`hcatInto`、`vcatInto`、`luInto`、`qrInto`、`cholInto`、`solveInto`、`invInto` 均拒绝输出缓冲与输入缓冲重叠（指针相同或共享 `data`）。
- **奇异阈值 `MATRIX_SINGULAR_EPS = 1e-12`**：主元判定为 `absFloat(pivot) <= 1e-12 * maxAbs`；高条件数矩阵（`cond >= 1e12`）可能损失精度或被判为奇异。
- **静默越界**：`get(r, c)` 越界返回 `0.0`，`set(r, c, v)` 越界返回 `false`；开发期请显式校验返回布尔值。
- **`rawData()` 生命周期**：仅在对应 `Matrix` 对象存活期内有效，下标访问不做边界检查。

<details>
<summary>内部实现：行主序与 4 行展开 `i-k-j` 乘法布局</summary>

`Matrix` 采用连续行主序 `f64` 存储（`data[r * cols + c]`），保留 `0.1.0` 的 `rawData()` 兼容布局。`mulInto` 在每次内层循环前同时提升 4 行 `A` 与 4 行 `C` 的指针，按 `i-k-j` 顺序遍历，使每个 `bRow[j]` 加载被 4 次乘加复用，剩余 `< 4` 行走尾部单行路径。

```mermaid
flowchart LR
    A["A (m x k): 行 i..i+3 提取 a0..a3[k]"] --> K["内层 k 循环"]
    B["B (k x n): 连续行 bRow[j]"] --> K
    K --> C["C (m x n): 单次加载 bv 复用至 c0..c3[j]"]
```

</details>

---

## 进阶与挑战练习

> 入门练习（`diag` 与范数）见 [基础教程（`basics.md`）](basics.md)。

1. **进阶（用 Cholesky 解正规方程）**：在综合实战中，验证 `A^T A` 对称正定，使用 `ata.cholInto(l)` 得到 `L`，通过两次三角回代求出 `theta`，核对与 `solveInto` 一致。
   <details><summary>提示</summary>先解下三角 `L * z = A^T y`（正向代换），再解上三角 `L^T * theta = z`（反向代换）。</details>
2. **挑战（多项式二次拟合）**：将综合实战的设计矩阵扩展为 `[x_i^2, x_i, 1.0]`（5×3），拟合二次曲线 `y = a*x^2 + b*x + c` 并比较残差范数变化。
   <details><summary>提示</summary>注意调整 `at`（3×5）、`ata`（3×3）、`aty`（3×1）与 `theta`（3×1）维度。</details>

---

返回：[简介与 API 总览](index.md) · [基础教程（`basics.md`）](basics.md) · [官方包总览](../index.md) · 下一步：[zx-http（0.2.1）](../zx-http/index.md)
