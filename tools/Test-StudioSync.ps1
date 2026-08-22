[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$rojoPath = Join-Path $repositoryRoot '.tools\rojo-7.7.0\rojo.exe'
$projectPath = Join-Path $repositoryRoot 'default.project.json'
$outputPath = Join-Path $repositoryRoot 'tmp\source-sync-test.rbxlx'
$sourceMapPath = Join-Path $repositoryRoot 'tmp\source-map.json'

if (-not (Test-Path -LiteralPath $rojoPath)) {
    throw 'Pinned Rojo is not installed. Run tools\Install-Rojo.ps1 first.'
}

New-Item -ItemType Directory -Force -Path (Split-Path -Parent $outputPath) | Out-Null
& $rojoPath build $projectPath --output $outputPath
if ($LASTEXITCODE -ne 0) { throw 'Rojo build validation failed.' }
& $rojoPath sourcemap $projectPath --output $sourceMapPath
if ($LASTEXITCODE -ne 0) { throw 'Rojo sourcemap validation failed.' }

Write-Output "Deterministic source mapping passed: $outputPath"
