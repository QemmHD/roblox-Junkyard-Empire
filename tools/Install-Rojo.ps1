[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$version = '7.7.0'
$archiveSha256 = '2179c44862a10ecbd725bdfeb4abc64e16dc4aad9b6c8f3e1a7c46a87280b949'
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$toolRoot = Join-Path $repositoryRoot '.tools'
$archivePath = Join-Path $toolRoot "rojo-$version-windows-x86_64.zip"
$installRoot = Join-Path $toolRoot "rojo-$version"
$downloadUrl = "https://github.com/rojo-rbx/rojo/releases/download/v$version/rojo-$version-windows-x86_64.zip"

New-Item -ItemType Directory -Force -Path $toolRoot | Out-Null

if (-not (Test-Path -LiteralPath $archivePath)) {
    Invoke-WebRequest -Uri $downloadUrl -OutFile $archivePath
}

$actualSha256 = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actualSha256 -ne $archiveSha256) {
    throw "Rojo archive checksum mismatch. Expected $archiveSha256, received $actualSha256."
}

if (-not (Test-Path -LiteralPath (Join-Path $installRoot 'rojo.exe'))) {
    New-Item -ItemType Directory -Force -Path $installRoot | Out-Null
    Expand-Archive -LiteralPath $archivePath -DestinationPath $installRoot -Force
}

& (Join-Path $installRoot 'rojo.exe') --version
