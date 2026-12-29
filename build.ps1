# Script de compilation pour Opal sur Windows (MinGW64 + Zig 0.17)
[CmdletBinding()]
param(
    [ValidateSet('safe', 'fast', 'small', 'debug')]
    [string]$Optimize = 'safe'
)

$ErrorActionPreference = 'Stop'

# Configuration de l'environnement MSYS2 / MINGW64
$env:MSYSTEM = "MINGW64"
$msysBin = "C:\msys64\mingw64\bin;C:\msys64\usr\bin"
if ($env:Path -notlike "*C:\msys64\mingw64\bin*") {
    $env:Path = "$msysBin;$env:Path"
}

Write-Host "> Compilation d'Opal (mode $Optimize, cible x86_64-windows-gnu)..." -ForegroundColor Cyan
zig build -Dtarget=x86_64-windows-gnu -Doptimize=$Optimize

if ($LASTEXITCODE -eq 0 -or $? -eq $true) {
    Write-Host "> Compilation réussie ! Exécutable disponible dans : zig-out\bin\opal.exe" -ForegroundColor Green
}
