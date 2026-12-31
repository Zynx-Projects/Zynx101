# `zx-bigint`（`0.1.0`）：进阶实战

> **前置条件**：已阅读 [基础教程](basics.md)。

## 1. P-256 素域求逆、`xgcdInto` 贝祖等式与 BPSW 素性测试

```zynx
// requires-pkg: zx-bigint
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-bigint" as bi;

fn main() => int {
    bi::BigInt p256 = bi::BigInt();
    bi::BigInt g = bi::BigInt();
    bi::BigInt inv = bi::BigInt();
    bi::BigInt prod = bi::BigInt();
    bi::BigInt one = bi::BigInt();

    match bi::fromHex("ffffffff00000001000000000000000000000000ffffffffffffffffffffffff", &p256) {
        Ok(_) => {}, Err(_) => { return 1; }
    }
    match bi::fromHex("6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296", &g) {
        Ok(_) => {}, Err(_) => { return 1; }
    }
    match bi::invModPrimeCtInto(&g, &p256, &inv) { Ok(_) => {}, Err(_) => { return 1; } }
    match bi::mulModInto(&g, &inv, &p256, &prod) { Ok(_) => {}, Err(_) => { return 1; } }
    match one.setOne() { Ok(_) => {}, Err(_) => { return 1; } }

    bool pIsPrime = match bi::isProbablePrimeBpsw(&p256) {
        Ok(ok) => ok,
        Err(_) => false,
    };

    // Carmichael number 561 must be rejected by BPSW
    bi::BigInt carm = bi::BigInt();
    match carm.setInt(561) { Ok(_) => {}, Err(_) => { return 1; } }
    bool cIsPrime = match bi::isProbablePrimeBpsw(&carm) {
        Ok(ok) => ok,
        Err(_) => true,
    };

    printf("inv_ok={} p256_prime={} carm561_prime={}\n", prod.cmp(&one) == 0, pIsPrime, cIsPrime);
    return 0;
}
```

## 2. 注意事项

- `MontCtx` 仅接受奇数模数；传入偶数模数会返回 `BigIntError::EvenModulus`，此时请改用 `BarrettCtx` 或 `powModInto`。
- `toHex` 与 `toDecimal` 返回堆所有权 `str`，消费完毕后务必对 `len > 0` 的返回值调用 `str_free`。

下一步：[`zx-dns`（`0.1.1`）简介与 API 总览](../zx-dns/index.md)
