# `zx-bigint` (`0.1.0`): Advanced Practice

> **Prerequisites**: Complete the [Basics Tutorial](basics.md) first.

## 1. P-256 Constant-Time Inverse & BPSW Primality Test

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

## 2. Notes

- `MontCtx` requires an odd modulus and returns `BigIntError::EvenModulus` otherwise; use `BarrettCtx` or `powModInto` for even moduli.
- `toHex` and `toDecimal` return heap-owned `str` values — call `str_free` when `len > 0`.

Next: [`zx-dns` (`0.1.1`) Overview & API Reference](../zx-dns/index.md)
