# Build the Forever zip WowUp-CF installs and updates from a GitHub release.
# WowUp accepts a zip whose name ends in -forever.zip or -camelot.zip.
# The zip must contain an AAB folder with AAB_Forever.toc.
# Entry names use forward slashes so WowUp can unpack the folder on Windows.

$ErrorActionPreference = "Stop"

$source = Split-Path -Parent $MyInvocation.MyCommand.Path
$tocPath = Join-Path $source "AAB_Forever.toc"
if (-not (Test-Path $tocPath)) {
    throw "AAB_Forever.toc is missing: $tocPath"
}

$versionLine = Select-String -Path $tocPath -Pattern '^## Version:\s*(.+)$' | Select-Object -First 1
if (-not $versionLine) {
    throw "AAB_Forever.toc has no Version line."
}
$version = $versionLine.Matches[0].Groups[1].Value.Trim()
if (-not $version) {
    throw "AAB version is empty."
}

$files = @(
    "AAB.toc",
    "AAB_Forever.toc",
    "AAB_Camelot.toc",
    "Profiles.lua",
    "Build.lua",
    "Actions.lua",
    "Layouts.lua",
    "Priority.lua",
    "Bindings.lua",
    "UI.lua",
    "README.md"
)

$dist = Join-Path $source "dist"
$zipName = "AAB-$version-forever.zip"
$zipPath = Join-Path $dist $zipName

if (-not (Test-Path $dist)) {
    New-Item -ItemType Directory -Path $dist -Force | Out-Null
}
if (Test-Path $zipPath) {
    Remove-Item -Path $zipPath -Force
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($name in $files) {
        $path = Join-Path $source $name
        if (-not (Test-Path $path)) {
            throw "AAB file is missing: $path"
        }
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $path, "AAB/$name") | Out-Null
    }
}
finally {
    $zip.Dispose()
}

Write-Host "Wrote $zipPath"
Write-Host "Attach that zip to a GitHub release. In WowUp-CF, use Get Addons, Install from URL, and paste the repository URL."
