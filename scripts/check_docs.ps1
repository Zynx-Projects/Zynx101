param(
    [string]$Zynxc = "",
    [string]$StdDir = "",
    [string]$TmpRoot = ""
)

$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

if (-not $Zynxc) {
    $cmd = Get-Command zynxc -ErrorAction SilentlyContinue
    if ($cmd) { $Zynxc = $cmd.Source }
}
if (-not $Zynxc -or -not (Test-Path $Zynxc)) {
    throw "zynxc not found. Pass -Zynxc <path> or add zynxc to PATH."
}
$Zynxc = (Resolve-Path $Zynxc).Path

if ($StdDir) {
    $StdDir = (Resolve-Path $StdDir).Path
}

Write-Host "check_docs: root=$root"
Write-Host "check_docs: zynxc=$Zynxc"
if ($StdDir) { Write-Host "check_docs: std_dir=$StdDir" }

# 1. Verify zh-CN/ and en/ file parity (recursive, incl. packages/)
$zhFiles = @(Get-ChildItem (Join-Path $root "zh-CN") -Filter "*.md" -Recurse | ForEach-Object { $_.FullName.Substring((Join-Path $root "zh-CN").Length + 1).Replace('\', '/') } | Sort-Object)
$enFiles = @(Get-ChildItem (Join-Path $root "en") -Filter "*.md" -Recurse | ForEach-Object { $_.FullName.Substring((Join-Path $root "en").Length + 1).Replace('\', '/') } | Sort-Object)
$diff = Compare-Object -ReferenceObject $zhFiles -DifferenceObject $enFiles
if ($diff) {
    Write-Host "[FAIL] zh-CN/ and en/ file lists differ:"
    $diff | ForEach-Object { Write-Host "  $($_.SideIndicator) $($_.InputObject)" }
    exit 1
}
Write-Host "[PASS] zh-CN/ and en/ parity ($($zhFiles.Count) pages each)"

# 1b. Verify frozen stable/ snapshot parity (REMOVE-AT-RELEASE: stable-check)
$stableRoot = Join-Path $root "stable"
if (Test-Path $stableRoot) {
    $szh = @(Get-ChildItem (Join-Path $stableRoot "zh-CN") -Filter "*.md" -Recurse | ForEach-Object { $_.FullName.Substring((Join-Path $stableRoot "zh-CN").Length + 1).Replace('\', '/') } | Sort-Object)
    $sen = @(Get-ChildItem (Join-Path $stableRoot "en") -Filter "*.md" -Recurse | ForEach-Object { $_.FullName.Substring((Join-Path $stableRoot "en").Length + 1).Replace('\', '/') } | Sort-Object)
    $sdiff = Compare-Object -ReferenceObject $szh -DifferenceObject $sen
    if ($sdiff) {
        Write-Host "[FAIL] stable/ zh-CN/ and en/ file lists differ:"
        $sdiff | ForEach-Object { Write-Host "  $($_.SideIndicator) $($_.InputObject)" }
        exit 1
    }
    Write-Host "[PASS] stable/ zh-CN/ and en/ parity ($($szh.Count) pages each)"
}

# 2. Gather all markdown files (compile checks skip frozen stable/ snapshot)
$mdFiles = @()
$compileFiles = @()
foreach ($top in @("README.md", "README.en.md", "index.md", "index.en.md", "SUMMARY.md")) {
    $p = Join-Path $root $top
    if (Test-Path $p) { $mdFiles += $p; $compileFiles += $p }
}
$activeZh = Get-ChildItem (Join-Path $root "zh-CN") -Filter "*.md" -Recurse | Sort-Object FullName | Select-Object -ExpandProperty FullName
$activeEn = Get-ChildItem (Join-Path $root "en") -Filter "*.md" -Recurse | Sort-Object FullName | Select-Object -ExpandProperty FullName
$mdFiles += $activeZh; $compileFiles += $activeZh
$mdFiles += $activeEn; $compileFiles += $activeEn
if (Test-Path $stableRoot) {
    $mdFiles += (Get-ChildItem $stableRoot -Filter "*.md" -Recurse | Sort-Object FullName | Select-Object -ExpandProperty FullName)
}

# 3. Check relative links and forbid cross-repo coupling links to Zynx main repo
$linkErrors = 0
$linkRegex = [regex]'\[[^\]]*\]\(([^)]+)\)'
$forbiddenRegex = [regex]'(creationwong/Zynx(\.git)?/|\.\./Zynx|(?<!github\.com/Zynx-Projects)/Zynx/)'
foreach ($file in $mdFiles) {
    $dir = Split-Path -Parent $file
    $raw = [System.IO.File]::ReadAllText($file, [System.Text.Encoding]::UTF8)
    # Strip fenced code blocks before checking links
    $lines = $raw -split "`r?`n"
    $inFence = $false
    $lineNo = 0
    foreach ($ln in $lines) {
        $lineNo += 1
        if ($ln -match '^\s*```') {
            $inFence = -not $inFence
            continue
        }
        if ($inFence) { continue }
        if ($forbiddenRegex.IsMatch($ln)) {
            Write-Host "[FAIL] Forbidden main-repo reference at ${file}:${lineNo}: $ln"
            $linkErrors += 1
        }
        foreach ($m in $linkRegex.Matches($ln)) {
            $target = $m.Groups[1].Value.Trim()
            if ($target -match '^(https?://|mailto:|#)') { continue }
            $pathPart = ($target -split '#')[0]
            if (-not $pathPart) { continue }
            $resolved = Join-Path $dir $pathPart
            if (-not (Test-Path $resolved)) {
                Write-Host "[FAIL] Broken relative link at ${file}:${lineNo} -> $target"
                $linkErrors += 1
            }
        }
    }
}
if ($linkErrors -gt 0) {
    Write-Host "[FAIL] $linkErrors link/coupling errors found"
    exit 1
}
Write-Host "[PASS] All relative links valid and zero main-repo coupling links ($($mdFiles.Count) markdown files)"

# 4. Extract and compile every complete ```zynx block containing `fn main(`
$baseTmp = if ($TmpRoot) { $TmpRoot } else { [System.IO.Path]::GetTempPath() }
$tmpDir = Join-Path $baseTmp ("zynx101_check_" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
$compiled = 0
$failed = 0
try {
    foreach ($file in $compileFiles) {
        $raw = [System.IO.File]::ReadAllText($file, [System.Text.Encoding]::UTF8)
        $lines = $raw -split "`r?`n"
        $inZynx = $false
        $buf = New-Object System.Text.StringBuilder
        $blockIdx = 0
        foreach ($ln in $lines) {
            if (-not $inZynx) {
                if ($ln -eq '```zynx') {
                    $inZynx = $true
                    [void]$buf.Clear()
                    $blockIdx += 1
                }
            } else {
                if ($ln -eq '```') {
                    $inZynx = $false
                    $code = $buf.ToString()
                    if ($code.Contains("fn main(") -and $code.Contains("}") -and (-not $code.Contains("// no-compile")) -and (-not $code.Contains('import "./'))) {
                        $src = Join-Path $tmpDir "block.zx"
                        $out = Join-Path $tmpDir "block.exe"
                        [System.IO.File]::WriteAllText($src, $code, (New-Object System.Text.UTF8Encoding($false)))
                        $argsList = @("build")
                        if ($StdDir) { $argsList += @("--std-dir", $StdDir) }
                        $argsList += @($src, "-o", $out)
                        $errOut = & $Zynxc @argsList 2>&1
                        if ($LASTEXITCODE -ne 0) {
                            Write-Host "[FAIL] $file block#$blockIdx"
                            Write-Host ($errOut -join "`n")
                            $failed += 1
                        } else {
                            $compiled += 1
                        }
                        if (Test-Path $out) { Remove-Item $out -Force }
                    }
                } else {
                    [void]$buf.AppendLine($ln)
                }
            }
        }
    }
} finally {
    if (Test-Path $tmpDir) { Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
}

if ($failed -gt 0) {
    Write-Host "[FAIL] $failed code block(s) failed to compile ($compiled passed)"
    exit 1
}
Write-Host ('[PASS] All {0} complete ```zynx code blocks compiled cleanly' -f $compiled)
