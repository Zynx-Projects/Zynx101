param(
    [Parameter(Mandatory = $true)][string]$ZynxWebDir,
    [string]$WasmPath = ""
)

$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$srcWeb = (Resolve-Path $ZynxWebDir).Path
$srcPg = Join-Path $srcWeb "playground"
$dstPg = Join-Path $root "playground"

New-Item -ItemType Directory -Path $dstPg -Force | Out-Null

foreach ($f in @("index.html", "playground.mjs", "codec.mjs", "worker.mjs")) {
    $src = Join-Path $srcPg $f
    if (-not (Test-Path $src)) { throw "Missing source file: $src" }
    Copy-Item -Force $src (Join-Path $dstPg $f)
}

Copy-Item -Force (Join-Path $srcWeb "zynx-host.mjs") (Join-Path $dstPg "zynx-host.mjs")
Copy-Item -Force (Join-Path $srcWeb "zynx-run.mjs") (Join-Path $dstPg "zynx-run.mjs")

# Rewrite relative host import so playground/ is completely self-contained.
$workerPath = Join-Path $dstPg "worker.mjs"
$workerText = [System.IO.File]::ReadAllText($workerPath, [System.Text.Encoding]::UTF8)
$workerText = $workerText.Replace('"../zynx-host.mjs"', '"./zynx-host.mjs"')
[System.IO.File]::WriteAllText($workerPath, $workerText, (New-Object System.Text.UTF8Encoding($false)))

$wasmSrc = if ($WasmPath) { $WasmPath } else { Join-Path $srcPg "zynxc.wasm" }
if (Test-Path $wasmSrc) {
    Copy-Item -Force $wasmSrc (Join-Path $dstPg "zynxc.wasm")
    Write-Host "copied zynxc.wasm ($((Get-Item (Join-Path $dstPg 'zynxc.wasm')).Length) B)"
} else {
    Write-Warning "zynxc.wasm not found at $wasmSrc"
}

$stdBundleSrc = Join-Path $srcPg "std-bundle.json"
if (Test-Path $stdBundleSrc) {
    Copy-Item -Force $stdBundleSrc (Join-Path $dstPg "std-bundle.json")
    Write-Host "copied std-bundle.json ($((Get-Item (Join-Path $dstPg 'std-bundle.json')).Length) B)"
} else {
    Write-Warning "std-bundle.json not found at $stdBundleSrc"
}

Write-Host "Synced self-contained Playground bundle to $dstPg"
