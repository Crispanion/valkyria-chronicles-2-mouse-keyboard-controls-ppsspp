param([string]$Version = '1.0.0')

$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^\d+\.\d+\.\d+(?:-[a-zA-Z0-9.-]+)?$') { throw 'Invalid version.' }
$projectRoot = $PSScriptRoot
$manifest = Get-Content -LiteralPath (Join-Path $projectRoot 'release-files.json') -Raw | ConvertFrom-Json
$dist = Join-Path $projectRoot 'dist'
$stage = Join-Path $dist ('source-stage-' + [guid]::NewGuid().ToString('N'))
$bundle = Join-Path $stage ('VC2-Controls-v' + $Version + '-source')
New-Item -ItemType Directory -Path $bundle -Force | Out-Null
# The manifest is explicit: local settings, logs, backups and research never enter it.
foreach ($relative in $manifest.files) {
    if ($relative -eq 'VC2-Controls.exe') { continue }
    if ([System.IO.Path]::IsPathRooted($relative) -or $relative -match '(^|[/\\])\.\.([/\\]|$)') {
        throw "Invalid release path: $relative"
    }
    $source = Join-Path $projectRoot $relative
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing release file: $relative" }
    $destination = Join-Path $bundle $relative
    New-Item -ItemType Directory -Path (Split-Path -Parent $destination) -Force | Out-Null
    Copy-Item -LiteralPath $source -Destination $destination
}
$archive = Join-Path $dist ('VC2-Controls-v' + $Version + '-source.zip')
Compress-Archive -LiteralPath $bundle -DestinationPath $archive -Force
Write-Output "Source archive: $archive"
Write-Output "SHA-256: $((Get-FileHash -LiteralPath $archive).Hash)"
