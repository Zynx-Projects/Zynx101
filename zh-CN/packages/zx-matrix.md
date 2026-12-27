# `zx-matrix`（`0.2.0`）实战教程

> **包元数据**：版本 `0.2.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/math`、`std/mem`、`std/result`

`zx-matrix` 提供双精度复数 `Complex` 与行主序 IEEE-754 `f64` 稠密 RAII 矩阵 `Matrix`（标量数学辅助函数仍留在 `std/math`）。绘图与动态脚本执行不在本包范围内。

**推荐始终使用模块限定名 `zx_matrix::Matrix` 与 `zx_matrix::Complex`**，既清晰又避免同名冲突。

## 前置条件与两种导入方式

- 已安装 `Zynx >= 0.6.0` 工具链（含 `zynxc` 与 `std/`）。
- 已获取 `zx-matrix-0.2.0.zp`（或本地包目录中的 `zx-matrix.zp`）。

**方式一：`zxpkg import`**（校验 SHA-256，适用于工程项目）：

```text
zxpkg import zx-matrix-0.2.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

**方式二：`zynxc -L <包目录>`**（适用于本地开发与文档验证）：

```text
zynxc build main.zx --std-dir <std目录> -L <包含 zx-matrix.zp 的目录> -o app.exe
```

> **命名参数调用提示**：当前 `zynxc 0.6.0` 对带命名参数的调用（如 `linspace(..., count: 5)`、`sumInto(..., axis: 0)`、`meanInto(..., axis: 1)`）需省略模块前缀直接调用（例如 `linspace(0.0, 1.0, count: 5)`）。

---

## 第 1 步：`Complex` 复数运算与模长

`zx_matrix::Complex` 是值类型结构体（`re` 与 `im` 字段），支持四则运算、共轭 `complexConj`、模平方 `complexAbsSq` 与欧氏模长 `complexAbs`。

```zynx
// requires-pkg: zx-matrix
import "std/console";
import "zx-matrix" as zx_matrix;

fn main() => int {
    zx_matrix::Complex a = zx_matrix::complexNew(3.0, 4.0);
    zx_matrix::Complex b = zx_matrix::complexNew(1.0, 2.0);
    zx_matrix::Complex sum = zx_matrix::complexAdd(a, b);
    zx_matrix::Complex diff = zx_matrix::complexSub(a, b);
    zx_matrix::Complex prod = zx_matrix::complexMul(a, b);
    zx_matrix::Complex quot = zx_matrix::complexDiv(prod, b);
    zx_matrix::Complex conj = zx_matrix::complexConj(a);

    printf("sum=({},{}) diff=({},{})\n", sum.re, sum.im, diff.re, diff.im);
    printf("prod=({},{}) quot=({},{})\n", prod.re, prod.im, quot.re, quot.im);
    printf("conj=({},{}) absSq={} abs={}\n", conj.re, conj.im, zx_matrix::complexAbsSq(a), zx_matrix::complexAbs(a));
    return 0;
}
```

预计输出：

```text
sum=(4,6) diff=(2,2)
prod=(-5,10) quot=(3,4)
conj=(3,-4) absSq=25 abs=5
```

---

## 第 2 步：构造、工厂函数与字面量解析

栈上直接构造 `zx_matrix::Matrix(r, c)` 会随作用域自动析构（负维度会被钳位到 `0`）；工厂函数（`zeros`、`ones`、`eye`、`diag`、`linspace`、`arange`、`fromRows`、`tryFromRows`）返回堆指针 `*zx_matrix::Matrix`，统一用空安全助手 `freeMat` 配合 `defer` 释放。

解析外部输入或用户字面量时优先使用 `tryFromRows`，它会拒绝锯齿行（如 `"[1 2; 3]"`）与未闭合括号（如 `"[1 2"`）并返回诊断信息。

```zynx
// requires-pkg: zx-matrix
import "std/console";
import "std/result";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    zx_matrix::Matrix clamped = zx_matrix::Matrix(-2, 3);
    printf("clamped={}x{}\n", clamped.rows(), clamped.cols());

    *zx_matrix::Matrix z = zx_matrix::zeros(2, 3);
    *zx_matrix::Matrix o = zx_matrix::ones(2, 3);
    *zx_matrix::Matrix id = zx_matrix::eye(3);
    *zx_matrix::Matrix ls = linspace(0.0, 1.0, count: 5);
    *zx_matrix::Matrix ar = zx_matrix::arange(0.0, 0.5, 2.0);
    *zx_matrix::Matrix dMat = zx_matrix::diag(ar);
    *zx_matrix::Matrix dVec = zx_matrix::diag(dMat);
    *zx_matrix::Matrix lit = zx_matrix::fromRows("[1, -2, 3; 4 5.5 6e0]");
    defer freeMat(z); defer freeMat(o); defer freeMat(id);
    defer freeMat(ls); defer freeMat(ar); defer freeMat(dMat);
    defer freeMat(dVec); defer freeMat(lit);

    printf("sumZ={} sumO={} trEye={}\n", zx_matrix::sum(z), zx_matrix::sum(o), zx_matrix::trace(id));
    printf("ls2={} ar3={} dMat33={} dVec4={}\n", ls.get(0, 2), ar.get(0, 3), dMat.get(3, 3), dVec.get(4, 0));
    printf("lit={}x{} lit01={} lit11={}\n", lit.rows(), lit.cols(), lit.get(0, 1), lit.get(1, 1));

    bool jaggedRejected = match zx_matrix::tryFromRows("[1 2; 3]") {
        Ok(m) => { delete m; false },
        Err(msg) => true,
    };
    bool unclosedRejected = match zx_matrix::tryFromRows("[1 2") {
        Ok(m) => { delete m; false },
        Err(msg) => true,
    };
    printf("jagged_rejected={} unclosed_rejected={}\n", jaggedRejected, unclosedRejected);
    return 0;
}
```

预计输出：

```text
clamped=0x3
sumZ=0 sumO=6 trEye=3
ls2=0.5 ar3=1.5 dMat33=1.5 dVec4=2
lit=2x3 lit01=-2 lit11=5.5
jagged_rejected=true unclosed_rejected=true
```

---

## 第 3 步：形状变换、逐元素、广播、归约与向量运算

这一组 API 遵循两个原则：**零额外分配**（`*Into` / `*InPlace`）与**失败不污染原矩阵**（例如 `elemDivInPlace` 遇零提前返回 `false`）。`sliceInto`、`reshapeInto`、`hcatInto`、`vcatInto` 等 `*Into` 操作都会拒绝源与目标别名。

```zynx
// requires-pkg: zx-matrix
import "std/console";
import "zx-matrix" as zx_matrix;

fn freeMat(*zx_matrix::Matrix m) => void {
    if m != null {
        delete m;
    }
}

fn main() => int {
    *zx_matrix::Matrix a = zx_matrix::fromRows("[1, 4; 9, 16]");
    *zx_matrix::Matrix b = zx_matrix::fromRows("[2, 2; 3, 4]");
    *zx_matrix::Matrix o = zx_matrix::ones(2, 2);
    *zx_matrix::Matrix work = zx_matrix::zeros(2, 2);
    *zx_matrix::Matrix resh = zx_matrix::zeros(1, 4);
    *zx_matrix::Matrix sub = zx_matrix::zeros(1, 2);
    *zx_matrix::Matrix hc = zx_matrix::zeros(2, 4);
    *zx_matrix::Matrix vc = zx_matrix::zeros(4, 2);
    *zx_matrix::Matrix tr = zx_matrix::zeros(2, 2);
    defer freeMat(a); defer freeMat(b); defer freeMat(o); defer freeMat(work);
    defer freeMat(resh); defer freeMat(sub); defer freeMat(hc); defer freeMat(vc); defer freeMat(tr);

    // 形状变换、切片、拼接、转置
    a.reshapeInto(resh);
    a.sliceInto(1, 2, 0, 2, sub);
    zx_matrix::hcatInto(a, o, hc);
    zx_matrix::vcatInto(a, o, vc);
    zx_matrix::transposeInto(a, tr);
    printf("resh03={} sub01={} hc03={} vc31={} tr01={}\n", resh.get(0, 3), sub.get(0, 1), hc.get(0, 3), vc.get(3, 1), tr.get(0, 1));

    // 逐元素运算与零除保护
    work.copyFrom(a);
    work.elemSqrtInPlace();
    work.hadamardInPlace(b);
    *zx_matrix::Matrix badZero = zx_matrix::fromRows("[1, 0; 2, 3]");
    defer freeMat(badZero);
    bool divZeroSafe = !work.elemDivInPlace(badZero);
    printf("had01={} div_zero_safe={}\n", work.get(1, 1), divZeroSafe);

    // 广播：标量 + 行向量 + 列向量
    *zx_matrix::Matrix rv = zx_matrix::fromRows("[10, 20]");
    *zx_matrix::Matrix cv = zx_matrix::fromRows("[1; 2]");
    defer freeMat(rv); defer freeMat(cv);
    work.copyFrom(a);
    work.addScalar(1.0);
    work.addRowVecInPlace(rv);
    work.addColVecInPlace(cv);
    printf("bc00={} bc11={}\n", work.get(0, 0), work.get(1, 1));

    // 按轴归约与矩阵范数
    *zx_matrix::Matrix colSum = zx_matrix::zeros(1, 2);
    *zx_matrix::Matrix rowMean = zx_matrix::zeros(2, 1);
    defer freeMat(colSum); defer freeMat(rowMean);
    sumInto(a, colSum, axis: 0);
    meanInto(a, rowMean, axis: 1);
    printf("colSum0={} rowMean1={} n1={} nInf={} fNorm={}\n",
        colSum.get(0, 0), rowMean.get(1, 0), a.norm1(), a.normInf(), a.frobeniusNorm());

    // 向量点积、叉积、外积
    *zx_matrix::Matrix u = zx_matrix::fromRows("[1, 2, 3]");
    *zx_matrix::Matrix v = zx_matrix::fromRows("[4, 5, 6]");
    *zx_matrix::Matrix cr = zx_matrix::zeros(1, 3);
    *zx_matrix::Matrix out = zx_matrix::zeros(3, 3);
    defer freeMat(u); defer freeMat(v); defer freeMat(cr); defer freeMat(out);
    zx_matrix::crossInto(u, v, cr);
    zx_matrix::outerInto(u, v, out);
    printf("dot={} cross=({},{},{}) outer22={}\n", u.dot(v), cr.get(0, 0), cr.get(0, 1), cr.get(0, 2), out.get(2, 2));
    return 0;
}
```

预计输出：

```text
resh03=16 sub01=16 hc03=1 vc31=1 tr01=9
had01=16 div_zero_safe=true
bc00=13 bc11=39
colSum0=10 rowMean1=12.5 n1=20 nInf=25 fNorm=18.814887
dot=32 cross=(-3,6,-3) outer22=18
```

---

## 第 4 步：线性方程组求解与 LU / QR / Cholesky 分解

所有分解与求解接口都显式检查**奇异阈值 `MATRIX_SINGULAR_EPS = 1e-12`**（相对 `maxAbs`）、矩阵形状与输出指针别名：

- **带主元 LU（`luInto`）**：满足 `P * A == L * U`；
- **Householder QR（`qrInto`）**：对高矩阵 `m x n` 生成正交 `Q`（`m x m`，`Q^T * Q == I`）与上三角 `R`（`m x n`，`Q * R == M`）；
- **Cholesky（`cholInto`）**：仅接受对称正定矩阵（`A == L * L^T`），拒绝非对称或不定矩阵；
- 奇异矩阵或零矩阵的 `det` 返回 `0.0`，`solveInto` / `invInto` / `cholInto` 返回 `false`。

```zynx
// requires-pkg: zx-matrix
import "std/console";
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
import "std/console";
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

## 分级练习

1. **入门（`diag` 与范数）**：构建 `v = linspace(1.0, 4.0, count: 4)`，用 `diag(v)` 生成 4×4 对角阵，验证 `trace(D) == sum(v)` 且 `norm1(D) == normInf(D) == 4`。
   <details><summary>提示</summary>调用 `linspace(1.0, 4.0, count: 4)` 时不要带 `zx_matrix::` 前缀；记得 `defer freeMat(...)`。</details>
2. **进阶（用 Cholesky 解正规方程）**：在综合实战中，验证 `A^T A` 对称正定，使用 `ata.cholInto(l)` 得到 `L`，通过两次三角回代求出 `theta`，核对与 `solveInto` 一致。
   <details><summary>提示</summary>先解下三角 `L * z = A^T y`（正向代换），再解上三角 `L^T * theta = z`（反向代换）。</details>
3. **挑战（多项式二次拟合）**：将综合实战的设计矩阵扩展为 `[x_i^2, x_i, 1.0]`（5×3），拟合二次曲线 `y = a*x^2 + b*x + c` 并比较残差范数变化。
   <details><summary>提示</summary>注意调整 `at`（3×5）、`ata`（3×3）、`aty`（3×1）与 `theta`（3×1）维度。</details>

---

## 完整 API 速查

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

下一步：[zx-http（0.1.0）实战教程](zx-http.md)
