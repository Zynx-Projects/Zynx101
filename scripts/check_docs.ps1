param(
    [string]$Zynxc = "",
    [string]$StdDir = "",
    [string]$LibDir = "",
    [string]$TmpRoot = "",
    [switch]$Run,
    [switch]$StrictTerms,
    [switch]$StrictWarnings,
    [switch]$Wasm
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
if ($LibDir) {
    $LibDir = (Resolve-Path $LibDir).Path
}

$hostArch = if ([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture -eq [System.Runtime.InteropServices.Architecture]::Arm64) { "arm64" } else { "x64" }

Write-Host "check_docs: root=$root"
Write-Host "check_docs: zynxc=$Zynxc"
Write-Host "check_docs: host_arch=$hostArch run=$Run strict_terms=$StrictTerms strict_warnings=$StrictWarnings wasm=$Wasm"
if ($StdDir) { Write-Host "check_docs: std_dir=$StdDir" }
if ($LibDir) { Write-Host "check_docs: lib_dir=$LibDir" }

# 1. Verify zh-CN/ and en/ file parity (recursive, all tracks)
$zhRoot = Join-Path $root "zh-CN"
$enRoot = Join-Path $root "en"
$zhFiles = @(Get-ChildItem $zhRoot -Filter "*.md" -Recurse | ForEach-Object { $_.FullName.Substring($zhRoot.Length + 1).Replace('\', '/') } | Sort-Object)
$enFiles = @(Get-ChildItem $enRoot -Filter "*.md" -Recurse | ForEach-Object { $_.FullName.Substring($enRoot.Length + 1).Replace('\', '/') } | Sort-Object)
$diff = Compare-Object -ReferenceObject $zhFiles -DifferenceObject $enFiles
if ($diff) {
    Write-Host "[FAIL] zh-CN/ and en/ file lists differ:"
    $diff | ForEach-Object { Write-Host "  $($_.SideIndicator) $($_.InputObject)" }
    exit 1
}
Write-Host "[PASS] zh-CN/ and en/ parity ($($zhFiles.Count) pages each)"

# 2. Gather all markdown files
$mdFiles = @()
foreach ($top in @("README.md", "README.en.md", "index.md", "index.en.md", "SUMMARY.md")) {
    $p = Join-Path $root $top
    if (Test-Path $p) { $mdFiles += $p }
}
$mdFiles += (Get-ChildItem $zhRoot -Filter "*.md" -Recurse | Sort-Object FullName | Select-Object -ExpandProperty FullName)
$mdFiles += (Get-ChildItem $enRoot -Filter "*.md" -Recurse | Sort-Object FullName | Select-Object -ExpandProperty FullName)

# 3. Check relative links and forbid cross-repo coupling links to Zynx main repo
$linkErrors = 0
$linkRegex = [regex]'\[[^\]]*\]\(([^)]+)\)'
$forbiddenRegex = [regex]'(creationwong/Zynx(\.git)?/|\.\./Zynx|(?<!github\.com/Zynx-Projects)/Zynx/)'
foreach ($file in $mdFiles) {
    $dir = Split-Path -Parent $file
    $raw = [System.IO.File]::ReadAllText($file, [System.Text.Encoding]::UTF8)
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

# 3b. Optional stale-term / removed-API regression check
if ($StrictTerms) {
    $termErrors = 0
    $globalBanned = @(
        'v0\.6\.0-beta',
        'main 预演',
        'main preview',
        '不含\s*`?zxpkg`?',
        'omits\s+`?zxpkg`?',
        'does not ship\s+`?zxpkg`?',
        '7,452',
        'appendix-e-version-status',
        'REMOVE-AT-RELEASE'
    )
    $removedApiBanned = @(
        '\bOptionInt\b',
        '\bResultInt\b',
        '\bResultStr\b',
        '\bIntList\b',
        '\bStrIntMap\b',
        '\bIntChannel\b',
        '\bchan_new\b',
        '\blastDlError\b',
        '\bW0205\b'
    )
    foreach ($file in $mdFiles) {
        $normRel = $file.Substring($root.Length + 1).Replace('\', '/')
        $isMigration = ($normRel -match 'reference/v05-to-v06-migration\.md$')
        $raw = [System.IO.File]::ReadAllText($file, [System.Text.Encoding]::UTF8)
        $lines = $raw -split "`r?`n"
        $lineNo = 0
        foreach ($ln in $lines) {
            $lineNo += 1
            foreach ($pat in $globalBanned) {
                if ($ln -match $pat) {
                    Write-Host "[FAIL] Stale term ($pat) at ${normRel}:${lineNo}: $ln"
                    $termErrors += 1
                }
            }
            if (-not $isMigration) {
                foreach ($pat in $removedApiBanned) {
                    if ($ln -match $pat) {
                        Write-Host "[FAIL] Removed API/diag ($pat) at ${normRel}:${lineNo}: $ln"
                        $termErrors += 1
                    }
                }
            }
        }
    }
    if ($termErrors -gt 0) {
        Write-Host "[FAIL] $termErrors stale-term / removed-API errors found"
        exit 1
    }
    Write-Host "[PASS] Zero stale terms or removed v0.5 APIs across $($mdFiles.Count) files"
}

# 4. Extract, compile, optionally run, and assert negative diagnostics for ```zynx blocks
$baseTmp = if ($TmpRoot) { $TmpRoot } else { [System.IO.Path]::GetTempPath() }
$tmpDir = Join-Path $baseTmp ("zynx101_check_" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
$effectiveLibDir = $LibDir
if ($LibDir) {
    $stageLibs = Join-Path $tmpDir "libs"
    New-Item -ItemType Directory -Path $stageLibs -Force | Out-Null
    Get-ChildItem -Path $LibDir -Filter "*.zp" -File | ForEach-Object {
        Copy-Item -Force $_.FullName (Join-Path $stageLibs $_.Name)
        if ($_.BaseName -match '^(.+)-\d+\.\d+\.\d+(?:[-+].+)?$') {
            $aliasPath = Join-Path $stageLibs ($Matches[1] + ".zp")
            if (-not (Test-Path $aliasPath)) {
                Copy-Item -Force $_.FullName $aliasPath
            }
        }
    }
    $effectiveLibDir = $stageLibs
}

$compiled = 0
$ran = 0
$negPassed = 0
$skipped = 0
$failed = 0
$wasmCompiled = 0
$wasmRan = 0
$wasmSkipped = 0
$w0108Hits = 0
$wasmRunner = Join-Path $root "playground/zynx-run.mjs"
$hasNode = $null -ne (Get-Command node -ErrorAction SilentlyContinue)
$wasmNativeImportRe = 'import\s+"std/(net/net|sync/thread|sys/ffi|sys/process|sync/poll|io/fs|io/dir|math/entropy)"'
$wasmNativeCallRe = '\b(TcpListener|UdpSocket|tcpConnectFd|tcpConnectTimeout|L2Socket|dl_open|openLib|openLibResult|ffi_call6|ffi_call_abi|ffi_call_abi_f64|run_cmd|run_capture|run_capture_clean|runProcessInto|write_file|append_file|remove_file|rename_file|mkdir|mkdir_all|rmdir|remove_dir_all|read_dir|chdir|linux_syscall6|spawnThread|thread_spawn)\s*\('

function Invoke-ProcessWithTimeout {
    param(
        [string]$FileName,
        [string[]]$Arguments = @(),
        [int]$TimeoutMs = 5000
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $FileName
    foreach ($a in $Arguments) { [void]$psi.ArgumentList.Add($a) }
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $proc = [System.Diagnostics.Process]::Start($psi)
    $ok = $proc.WaitForExit($TimeoutMs)
    if (-not $ok) {
        try { $proc.Kill($true) } catch {}
        return @{ TimedOut = $true; ExitCode = -1; Stdout = ""; Stderr = "timed out after ${TimeoutMs}ms" }
    }
    $so = $proc.StandardOutput.ReadToEnd()
    $se = $proc.StandardError.ReadToEnd()
    return @{ TimedOut = $false; ExitCode = $proc.ExitCode; Stdout = $so; Stderr = $se }
}

function Invoke-WithTimeout {
    param(
        [string]$ExePath,
        [int]$TimeoutMs = 5000
    )
    return Invoke-ProcessWithTimeout -FileName $ExePath -TimeoutMs $TimeoutMs
}

$interactivePattern = '\b(input|read_line|read_line_checked|read_byte|TcpListener|UdpSocket|tcpConnectFd|tcpConnectTimeout|write_file|append_file|remove_file|rename_file|mkdir|mkdir_all|rmdir|remove_dir_all|run_cmd|run_capture|run_capture_clean|runProcessInto|openLib|dl_open|chdir|exit_proc|sleep_ms|L2Socket)\s*\('

try {
    foreach ($file in $mdFiles) {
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
                    if ($code.Contains("// no-compile") -or $code.Contains('import "./')) {
                        $skipped += 1
                        continue
                    }

                    $reqPkgMatch = [regex]::Match($code, '(?m)^//\s*requires-pkg:\s*(.+?)\s*$')
                    $useLibDir = $false
                    if ($reqPkgMatch.Success) {
                        if (-not $LibDir) {
                            $skipped += 1
                            continue
                        }
                        $pkgs = @($reqPkgMatch.Groups[1].Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
                        $missingPkg = $false
                        foreach ($pk in $pkgs) {
                            if (-not (Test-Path (Join-Path $effectiveLibDir "$pk.zp"))) {
                                Write-Host "[FAIL] $file block#$blockIdx requires package '$pk.zp' not found in $LibDir"
                                $missingPkg = $true
                            }
                        }
                        if ($missingPkg) {
                            $failed += 1
                            continue
                        }
                        $useLibDir = $true
                    }

                    $archMatch = [regex]::Match($code, '(?m)^//\s*arch:\s*(x64|arm64)\s*$')
                    if ($archMatch.Success -and $archMatch.Groups[1].Value -ne $hostArch) {
                        $skipped += 1
                        continue
                    }

                    $expectErrMatch = [regex]::Match($code, '(?m)^//\s*expect-error:\s*(\S+)\s*$')
                    $flagsMatch = [regex]::Match($code, '(?m)^//\s*flags:\s*(.+?)\s*$')
                    $extraFlags = @()
                    if ($flagsMatch.Success) {
                        $extraFlags = @($flagsMatch.Groups[1].Value -split '\s+' | Where-Object { $_ })
                    }

                    if ($expectErrMatch.Success) {
                        $wantCode = $expectErrMatch.Groups[1].Value
                        $src = Join-Path $tmpDir "neg.zx"
                        $out = Join-Path $tmpDir "neg.exe"
                        [System.IO.File]::WriteAllText($src, $code, (New-Object System.Text.UTF8Encoding($false)))
                        $argsList = @("build")
                        if ($StdDir) { $argsList += @("--std-dir", $StdDir) }
                        if ($useLibDir) { $argsList += @("-L", $effectiveLibDir) }
                        if ($extraFlags.Count -gt 0) { $argsList += $extraFlags }
                        $argsList += @($src, "-o", $out)
                        $diagOut = (& $Zynxc @argsList 2>&1) -join "`n"
                        if ($LASTEXITCODE -eq 0) {
                            Write-Host "[FAIL] $file block#$blockIdx expected error $wantCode but compiled cleanly"
                            $failed += 1
                        } elseif (-not $diagOut.Contains($wantCode)) {
                            Write-Host "[FAIL] $file block#$blockIdx expected error $wantCode, got:`n$diagOut"
                            $failed += 1
                        } else {
                            $negPassed += 1
                        }
                        if (Test-Path $out) { Remove-Item $out -Force }
                        continue
                    }

                    if ($code.Contains("fn main(") -and $code.Contains("}")) {
                        $src = Join-Path $tmpDir "block.zx"
                        $out = Join-Path $tmpDir "block.exe"
                        [System.IO.File]::WriteAllText($src, $code, (New-Object System.Text.UTF8Encoding($false)))
                        $argsList = @("build")
                        if ($StdDir) { $argsList += @("--std-dir", $StdDir) }
                        if ($useLibDir) { $argsList += @("-L", $effectiveLibDir) }
                        if ($extraFlags.Count -gt 0) { $argsList += $extraFlags }
                        $argsList += @($src, "-o", $out)
                        $errOut = (& $Zynxc @argsList 2>&1) -join "`n"
                        if ($LASTEXITCODE -ne 0) {
                            Write-Host "[FAIL] $file block#$blockIdx"
                            Write-Host $errOut
                            $failed += 1
                        } else {
                            if ($StrictWarnings -and $errOut.Contains("W0108")) {
                                $docW0108 = $false
                                if (-not $useLibDir) {
                                    $docW0108 = $true
                                } else {
                                    foreach ($wm in [regex]::Matches($errOut, "deprecated std module path '([^']+)'")) {
                                        if ($code.Contains('"' + $wm.Groups[1].Value + '"')) {
                                            $docW0108 = $true
                                            break
                                        }
                                    }
                                }
                                if ($docW0108) {
                                    Write-Host "[FAIL] W0108 deprecated import at $file block#$blockIdx"
                                    Write-Host $errOut
                                    $w0108Hits += 1
                                    $failed += 1
                                }
                            }
                            $compiled += 1
                            if ($Run) {
                                $skipRun = $code.Contains("// compile-only") -or $code.Contains("// skip-run")
                                $exitMatch = [regex]::Match($code, '(?m)^//\s*expect-exit:\s*(-?\d+)\s*$')
                                $isInteractive = (-not $exitMatch.Success) -and ($code -match $interactivePattern)
                                if (-not $skipRun -and -not $isInteractive) {
                                    $wantExit = if ($exitMatch.Success) { [int]$exitMatch.Groups[1].Value } else { 0 }
                                    $runRes = Invoke-WithTimeout -ExePath $out -TimeoutMs 5000
                                    if ($runRes.TimedOut -or $runRes.ExitCode -ne $wantExit) {
                                        Write-Host "[FAIL] RUN $file block#$blockIdx expected exit=$wantExit got=$($runRes.ExitCode) timedOut=$($runRes.TimedOut)"
                                        if ($runRes.Stdout) { Write-Host "  stdout: $($runRes.Stdout)" }
                                        if ($runRes.Stderr) { Write-Host "  stderr: $($runRes.Stderr)" }
                                        $failed += 1
                                    } else {
                                        $ran += 1
                                    }
                                }
                            }
                            if ($Wasm) {
                                $isWasmBlocked = $useLibDir -or $code.Contains("@asm") -or $code.Contains("// native-only") -or ($code -match '\bgoto\b') -or ($code -match $wasmNativeImportRe) -or ($code -match $wasmNativeCallRe)
                                if ($isWasmBlocked) {
                                    $wasmSkipped += 1
                                } else {
                                    $wasmOut = Join-Path $tmpDir "block.wasm"
                                    $wArgs = @("build")
                                    if ($StdDir) { $wArgs += @("--std-dir", $StdDir) }
                                    $wArgs += @("--target", "wasm32-browser")
                                    if ($extraFlags.Count -gt 0) {
                                        $wArgs += @($extraFlags | Where-Object { $_ -ne "--zir" -and $_ -ne "-g" })
                                    }
                                    $wArgs += @($src, "-o", $wasmOut)
                                    $wDiag = (& $Zynxc @wArgs 2>&1) -join "`n"
                                    if ($LASTEXITCODE -ne 0) {
                                        Write-Host "[FAIL] WASM $file block#$blockIdx"
                                        Write-Host $wDiag
                                        $failed += 1
                                    } else {
                                        $wasmCompiled += 1
                                        if ($Run -and $hasNode -and (Test-Path $wasmRunner)) {
                                            $skipRun = $code.Contains("// compile-only") -or $code.Contains("// skip-run")
                                            $exitMatch = [regex]::Match($code, '(?m)^//\s*expect-exit:\s*(-?\d+)\s*$')
                                            $isInteractive = (-not $exitMatch.Success) -and ($code -match $interactivePattern)
                                            if (-not $skipRun -and -not $isInteractive) {
                                                $wantExit = if ($exitMatch.Success) { [int]$exitMatch.Groups[1].Value } else { 0 }
                                                $wRun = Invoke-ProcessWithTimeout -FileName "node" -Arguments @($wasmRunner, $wasmOut) -TimeoutMs 5000
                                                if ($wRun.TimedOut -or $wRun.ExitCode -ne $wantExit) {
                                                    Write-Host "[FAIL] WASM RUN $file block#$blockIdx expected exit=$wantExit got=$($wRun.ExitCode) timedOut=$($wRun.TimedOut)"
                                                    if ($wRun.Stdout) { Write-Host "  stdout: $($wRun.Stdout)" }
                                                    if ($wRun.Stderr) { Write-Host "  stderr: $($wRun.Stderr)" }
                                                    $failed += 1
                                                } else {
                                                    $wasmRan += 1
                                                }
                                            }
                                        }
                                    }
                                    if (Test-Path $wasmOut) { Remove-Item $wasmOut -Force }
                                }
                            }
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
    Write-Host "[FAIL] $failed block(s) failed ($compiled compiled, $negPassed neg-ok, $ran ran, $skipped skipped, wasm=$wasmCompiled compiled/$wasmRan ran/$wasmSkipped skipped, w0108=$w0108Hits)"
    exit 1
}
$wasmSummary = if ($Wasm) { ", wasm=$wasmCompiled compiled/$wasmRan ran/$wasmSkipped skipped" } else { "" }
Write-Host ("[PASS] {0} compiled, {1} negative assertions passed, {2} executed, {3} skipped{4}" -f $compiled, $negPassed, $ran, $skipped, $wasmSummary)
