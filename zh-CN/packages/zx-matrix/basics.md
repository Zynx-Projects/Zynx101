# `zx-matrix`（`0.2.1`）：基础教程

> **前置条件**：已安装 `Zynx >= 0.6.0` 工具链并按 [简介与 API 总览](index.md) 中的任一方式引入 `zx-matrix`（`zxpkg import` 或 `zynxc -L <包目录>`）。若需了解 RAII `defer` 与 Move-Only 规则，可先浏览 [12 `defer` 与 RAII](../../tour/12-defer-and-raii.md) 与 [13 类、接口与多态](../../tour/13-classes-and-interfaces.md)。

> **命名参数调用提示**：当前 `zynxc 0.8.0-alpha.1` 对带命名参数的调用（如 `linspace(..., count: 5)`、`sumInto(..., axis: 0)`、`meanInto(..., axis: 1)`）需省略模块前缀直接调用（例如 `linspace(0.0, 1.0, count: 5)`），加前缀会触发 `E0100`。

---

## 第 1 步：`Complex` 复数运算与模长

`zx_matrix::Complex` 是值类型结构体（`re` 与 `im` 字段），支持四则运算、共轭 `complexConj`、模平方 `complexAbsSq` 与欧氏模长 `complexAbs`。

```zynx
// requires-pkg: zx-matrix
import "std/io/console";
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
import "std/io/console";
import "std/core/result";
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
import "std/io/console";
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

## 基础陷阱速查

- **空安全释放**：所有工厂函数（`zeros`、`ones`、`eye`、`diag`、`linspace`、`arange`、`fromRows`、`tryFromRows`）均返回堆指针 `*zx_matrix::Matrix`，配合 `defer freeMat(p)` 防止提前返回泄漏或 `null` 误删。
- **Move-Only（`E0248`）**：`zx_matrix::Matrix` 带有 `~Matrix()` 析构函数，按值拷贝或闭包捕获会触发 `E0248`；跨函数或容器传递时请统一使用 `*zx_matrix::Matrix` 指针。
- **基础 `*Into` 别名拒绝**：`reshapeInto`、`sliceInto`、`hcatInto`、`vcatInto` 均拒绝输出缓冲与输入缓冲重叠（指针相同或共享 `data`）。
- **静默越界**：`get(r, c)` 越界返回 `0.0`，`set(r, c, v)` 越界返回 `false`；开发期请显式校验返回布尔值。
- **命名参数前缀限制（`E0100`）**：调用 `linspace(..., count:)`、`sumInto(..., axis:)`、`meanInto(..., axis:)` 时不要添加 `zx_matrix::` 前缀。

---

## 基础练习

1. **入门（`diag` 与范数）**：构建 `v = linspace(1.0, 4.0, count: 4)`，用 `diag(v)` 生成 4×4 对角阵，验证 `trace(D) == sum(v)` 且 `norm1(D) == normInf(D) == 4`。
   <details><summary>提示</summary>调用 `linspace(1.0, 4.0, count: 4)` 时不要带 `zx_matrix::` 前缀；记得 `defer freeMat(...)`。</details>

---

返回：[简介与 API 总览](index.md) · 下一步：[进阶实战（`advanced.md`）](advanced.md)
