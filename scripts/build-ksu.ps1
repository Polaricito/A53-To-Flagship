param(
    [string]$OutputZip = (Join-Path (Split-Path -Parent $PSScriptRoot) "releases\A53-To-Flagship-OneUI8-v1.7.zip")
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$modDir = Join-Path $repoRoot "ksu-module"

if (!(Test-Path $modDir)) {
    throw "KernelSU module directory not found: $modDir"
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# Normalize .sh and .prop files to UTF-8 without BOM + Unix LF
$scriptFiles = Get-ChildItem -Recurse -File $modDir | Where-Object { $_.Extension -in '.sh', '.prop' }
foreach ($f in $scriptFiles) {
    $raw = [System.IO.File]::ReadAllText($f.FullName)
    $lf = $raw.Replace("`r`n", "`n").Replace("`r", "`n")
    [System.IO.File]::WriteAllText($f.FullName, $lf, $utf8NoBom)
    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
    if ($bytes -contains 13) {
        throw "CRLF detected in $($f.Name)"
    }
    Write-Output "[LF OK] $($f.FullName.Substring($modDir.Length + 1))"
}

# Validate XML overlays
$xmlFiles = @(
    (Join-Path $modDir "system\etc\floating_feature.xml"),
    (Join-Path $modDir "files\vendor_floating_feature.xml"),
    (Join-Path $modDir "system\etc\sysconfig\com.google.android.mainline.patchlevel.2.xml")
)
foreach ($xf in $xmlFiles) {
    $null = [xml](Get-Content -Raw $xf)
    Write-Output "[XML OK] $($xf.Substring($modDir.Length + 1))"
}

$outParent = Split-Path -Parent $OutputZip
if (!(Test-Path $outParent)) {
    New-Item -ItemType Directory -Force -Path $outParent | Out-Null
}
if (Test-Path $OutputZip) {
    Remove-Item -Force $OutputZip
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($OutputZip, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($f in (Get-ChildItem -Recurse -File $modDir)) {
        $rel = $f.FullName.Substring($modDir.Length + 1).Replace('\', '/')
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zip, $f.FullName, $rel, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
} finally {
    $zip.Dispose()
}

Get-Item $OutputZip | Select-Object FullName, Length
