# Script de compilation et de test pour JeremieTstream sur Windows (MinGW64 + Zig 0.17)
[CmdletBinding()]
param(
    [ValidateSet('safe', 'fast', 'small', 'debug')]
    [string]$Optimize = 'safe',
    [switch]$Test,
    [switch]$I18nOnly
)

$ErrorActionPreference = 'Stop'

# Configuration de l'environnement MSYS2 / MINGW64
$env:MSYSTEM = "MINGW64"
$msysBin = "C:\msys64\mingw64\bin;C:\msys64\usr\bin"
if ($env:Path -notlike "*C:\msys64\mingw64\bin*") {
    $env:Path = "$msysBin;$env:Path"
}

# Recharger le PATH utilisateur/machine si zig n'est pas encore visible
if (-not (Get-Command zig -ErrorAction SilentlyContinue)) {
    $machinePath = [System.Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [System.Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$msysBin;$machinePath;$userPath"
}

if (-not (Get-Command zig -ErrorAction SilentlyContinue)) {
    Write-Host "x zig est introuvable dans le PATH." -ForegroundColor Red
    exit 1
}

if ($I18nOnly) {
    Write-Host "> Exécution des tests i18n (Zig + parité des clés)..." -ForegroundColor Cyan
    python -X utf8 scripts/zig-test.py src/core/i18n_pure.zig
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    python -X utf8 scripts/check_i18n.py
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    python -X utf8 scripts/check_architecture.py
    exit $LASTEXITCODE
}

if ($Test) {
    Write-Host "> Exécution des tests unitaires Zig..." -ForegroundColor Cyan
    zig build test -Dtarget=x86_64-windows-gnu
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    Write-Host "> Tests unitaires réussis." -ForegroundColor Green
    exit 0
}

Write-Host "> Compilation de JeremieTstream (mode $Optimize, cible x86_64-windows-gnu)..." -ForegroundColor Cyan
zig build -Dtarget=x86_64-windows-gnu -Doptimize=$Optimize
if ($LASTEXITCODE -ne 0) {
    Write-Host "x Échec de la compilation (code $LASTEXITCODE)." -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host "> Compilation réussie ! Exécutable disponible dans : zig-out\bin\opal.exe" -ForegroundColor Green
