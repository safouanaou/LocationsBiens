# Copies ONLY the inspected teacher DLL, after checking bitness and integrity.
# Run from PowerShell: .\scripts\Stage-WindowsRuntime.ps1
param([string]$Destination = (Join-Path $PSScriptRoot '..\runtime\x86_64-win64'))
$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot '..\Librairie-DLL\libmysql.dll'
$expected = 'c97ef5cfce9b651ac720486b7070b1e08e084a7f70aa69557b4d4b98808b0026'
function Assert-X64PE([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes((Resolve-Path $Path))
    if ($bytes[0] -ne 0x4D -or $bytes[1] -ne 0x5A) { throw "Pas un fichier PE: $Path" }
    $pe = [BitConverter]::ToInt32($bytes, 0x3C)
    if ([BitConverter]::ToUInt32($bytes,$pe) -ne 0x4550) { throw 'Signature PE incorrecte' }
    if ([BitConverter]::ToUInt16($bytes,$pe+4) -ne 0x8664) { throw "Architecture AMD64 requise: $Path" }
}
if ((Get-FileHash $source -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expected) {
    throw 'La DLL diffère de celle inspectée. Refaire le contrôle avant de la charger.'
}
Assert-X64PE $source
New-Item -ItemType Directory -Force $Destination | Out-Null
Copy-Item $source (Join-Path $Destination 'libmysql.dll') -Force
$exe = Join-Path $Destination 'LocationsBiens.exe'
if (Test-Path $exe) { Assert-X64PE $exe }
if (-not (Test-Path (Join-Path $Destination 'config.ini'))) {
    Copy-Item (Join-Path $PSScriptRoot '..\config.example.ini') (Join-Path $Destination 'config.ini')
}
Write-Host 'DLL Win64 staged. Compléter config.ini, puis exécuter la sonde de connexion.'
