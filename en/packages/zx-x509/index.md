# `zx-x509` (`0.1.0`): Overview & API Reference

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: multi-module `ZXA1` package (7 modules, `exports = ["src/lib.zx"]`) · **Package deps: `zx-core 0.1.0, zx-bigint 0.1.0, zx-crypto 0.2.0`**

> **Security notice**: Pure-Zynx reference implementation; **NOT independently audited by a third-party cryptographer**. Constant-time primitives express source-level intent only—evaluate carefully against your threat model.

Strict ASN.1 DER and multi-block PEM decoding, RSA PKCS#1 v1.5 / PSS (`RSA_MIN_MODULUS_BITS = 2048`), X.509 v3 parsing and chain verification, RFC 6125 DNS/IP SAN matching, and cross-platform system root `TrustStore`. Back to [Official Packages Overview](../index.md) · [Offline `.zp` Guide](../guide.md)

## 1. Install & Import

```text
# Option A: zxpkg install (in topological dependency order)
zxpkg install zx-core-0.1.0.zp   --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-bigint-0.1.0.zp --project --dir my_app --sha256 <sha256-bigint>
zxpkg install zx-crypto-0.2.0.zp --project --dir my_app --sha256 <sha256-crypto>
zxpkg install zx-x509-0.1.0.zp   --project --dir my_app --sha256 <sha256-x509>

# Option B: zynxc -L direct load
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Import with `import "zx-core" as zx_core;` and `import "zx-x509" as zx_x509;`.

## 2. Quickstart

```zynx
// no-compile: requires official packages zx-core, zx-bigint, zx-crypto (0.2.0), and zx-x509
import "zx-core" as zx_core;
import "zx-x509" as zx_x509;

TrustStore roots = TrustStore();
roots.loadSystemRoots();
```

## 3. Errors & Core API

- **Modules**: `src/asn1.zx`, `src/pem.zx`, `src/rsa.zx`, `src/hostname.zx`, `src/x509.zx`, `src/trust.zx`, `src/lib.zx`.
- **`X509Error` (12 variants)**: `InvalidDer`, `InvalidPem`, `UnsupportedAlgorithm`, `SignatureInvalid`, `Expired`, `NotYetValid`, `HostnameMismatch`, `NotCa`, `PathLenExceeded`, `UntrustedRoot`, `ChainTooDeep`, `OutOfMemory` (with `errorMessage` / `x509ErrorMessage`).
- **Key & sig constants**: `X509_KEY_{RSA,EC_P256,EC_P384,ED25519}`; `X509_SIG_RSA_{PKCS1,PSS}_SHA{256,384,512}`, `X509_SIG_ECDSA_SHA{256,384}`, `X509_SIG_ED25519`; `RSA_MIN_MODULUS_BITS = 2048`.

| Area | API |
| --- | --- |
| **ASN.1 DER / PEM** | `derReadNext`, `derReadExact`, `derReadBool`, `derReadUnsignedIntSlice`, `derReadSmallInt`, `derOidEq`, `derOidEqHex`, `derSigToRaw`/`rawSigToDer`, `pemDecodeFirst`, `pemDecodeNext`, `decodePemFirst` |
| **RSA** | `rsaVerifyPkcs1v15`, `rsaVerifyPss`/`verifyRsaPss`, `rsaSignPss`/`signRsaPss` |
| **Certificates & SAN** | `X509Cert`, `parseDer`/`x509ParseDer`, `verifyHostname`/`x509VerifyHostname`, `x509MatchDnsPattern`, `x509MatchIpSan`, `verifySig`/`x509VerifySignatureWithAlg`, `x509VerifyIssuedBy`, `x509CheckValidity` |
| **Trust store & chain** | `TrustStore` (`addDerCert` / `addPemStr` / `addPemFile` / `loadSystemRoots` / `verifyServerChain` / `count` / `rootAt` / `clear`) |
