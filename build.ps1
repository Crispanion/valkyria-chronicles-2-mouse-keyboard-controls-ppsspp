param(
    [string]$Compiler = "$env:ProgramFiles\AutoHotkey\Compiler\Ahk2Exe.exe",
    [string]$Runtime = "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe"
)

$ErrorActionPreference = 'Stop'
$projectRoot = $PSScriptRoot
$sourceRoot = $projectRoot
if (-not (Test-Path -LiteralPath (Join-Path $sourceRoot 'VC2-Mouse.ahk'))) {
    $sourceRoot = Join-Path $projectRoot 'source'
}
foreach ($required in @($Compiler, $Runtime, (Join-Path $sourceRoot 'VC2-Mouse.ahk'))) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Required build file not found: $required" }
}
$runtimeVersion = (Get-Item -LiteralPath $Runtime).VersionInfo.FileVersion
if ($runtimeVersion -ne '2.0.21') {
    throw "This release uses AutoHotkey 2.0.21 x64, with matching runtime source. Found $runtimeVersion."
}
$runtimeSource = Join-Path $projectRoot 'third_party\AutoHotkey-v2.0.21-source.zip'
if ((Get-FileHash -LiteralPath $runtimeSource).Hash -ne '5CB484033B027F4D29E99CDB519A2CFE9F3DF6D99EF02DD3D918B6AA1CBE8C6C') {
    throw 'The bundled AutoHotkey runtime source does not match the release.'
}
$dist = Join-Path $projectRoot 'dist'
New-Item -ItemType Directory -Path $dist -Force | Out-Null
$compiled = Join-Path $dist 'VC2-Controls.new.exe'
$compilerOut = Join-Path $dist 'compile.out.txt'
$compilerErr = Join-Path $dist 'compile.err.txt'
$arguments = @('/in', ('"{0}"' -f (Join-Path $sourceRoot 'VC2-Mouse.ahk')),
    '/out', ('"{0}"' -f $compiled), '/base', ('"{0}"' -f $Runtime),
    '/icon', ('"{0}"' -f (Join-Path $projectRoot 'assets\VC2.ico')),
    '/compress', '0', '/cp', '65001', '/silent', 'verbose')
$compile = Start-Process -FilePath $Compiler -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput $compilerOut -RedirectStandardError $compilerErr
if ($compile.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $compiled)) {
    Get-Content -LiteralPath $compilerOut, $compilerErr
    throw "Ahk2Exe failed with exit code $($compile.ExitCode)."
}
$checkOut = Join-Path $dist 'check.out.txt'
$checkErr = Join-Path $dist 'check.err.txt'
$check = Start-Process -FilePath $compiled -ArgumentList '--check' -Wait -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput $checkOut -RedirectStandardError $checkErr
$checkText = Get-Content -LiteralPath $checkOut -Raw
if ($check.ExitCode -ne 0 -or $checkText -notmatch 'embedded runtime=1; architecture=64-bit') {
    Get-Content -LiteralPath $checkOut, $checkErr
    throw 'The compiled x64 application did not pass its startup check.'
}
Copy-Item -LiteralPath $compiled -Destination (Join-Path $projectRoot 'VC2-Controls.exe') -Force

# Build from an allowlist in a new directory. No personal INIs, game files,
# local backups, absolute shortcuts, or research files enter the download.
$stage = Join-Path $dist ('stage-' + [guid]::NewGuid().ToString('N'))
$bundle = Join-Path $stage 'VC2-Controls'
New-Item -ItemType Directory -Path $bundle, (Join-Path $bundle 'source') -Force | Out-Null
$modules = @('VC2-Mouse.ahk','VC2-Setup.ahk','VC2-UI.ahk','VC2-Config.ahk',
    'VC2-Profile.ahk','VC2-Vision.ahk','VC2-Patterns.ahk','VC2-Aim.ahk',
    'VC2-Analog.ahk','VC2-Input.ahk','VC2-Emulator.ahk','VC2-Preview.ahk')
foreach ($module in $modules) {
    Copy-Item -LiteralPath (Join-Path $sourceRoot $module) -Destination (Join-Path $bundle 'source')
}
foreach ($name in @('VC2-Controls.exe','README.md','README.ru.md','Управление VC2.md','THIRD-PARTY-NOTICES.md','build.ps1')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot $name) -Destination $bundle
}
foreach ($name in @('assets','licenses','third_party')) {
    New-Item -ItemType Directory -Path (Join-Path $bundle $name) -Force | Out-Null
}
Copy-Item -LiteralPath (Join-Path $projectRoot 'assets\VC2.ico') -Destination (Join-Path $bundle 'assets')
Copy-Item -LiteralPath (Join-Path $projectRoot 'licenses\AutoHotkey.txt') -Destination (Join-Path $bundle 'licenses')
Copy-Item -LiteralPath $runtimeSource -Destination (Join-Path $bundle 'third_party')
$binaryHash = (Get-FileHash -LiteralPath (Join-Path $bundle 'VC2-Controls.exe')).Hash
Set-Content -LiteralPath (Join-Path $bundle 'SHA256SUMS.txt') -Value "$binaryHash  VC2-Controls.exe" -Encoding ASCII
$archive = Join-Path $dist 'VC2-Controls-windows-x64.zip'
Compress-Archive -LiteralPath $bundle -DestinationPath $archive -Force
Write-Output $checkText.Trim()
Write-Output "Built: $(Join-Path $projectRoot 'VC2-Controls.exe')"
Write-Output "Portable download: $archive"
Write-Output "EXE SHA-256: $binaryHash"
