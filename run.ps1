# Script d'exécution d'Opal compilé localement
$env:MSYSTEM = "MINGW64"
$msysBin = "C:\msys64\mingw64\bin;C:\msys64\usr\bin"
if ($env:Path -notlike "*C:\msys64\mingw64\bin*") {
    $env:Path = "$msysBin;$env:Path"
}

$exe = Join-Path $PSScriptRoot "zig-out\bin\opal.exe"
if (-not (Test-Path $exe)) {
    Write-Host "x opal.exe introuvable dans zig-out\bin. Lancez d'abord .\build.ps1" -ForegroundColor Red
    exit 1
}

Write-Host "> Lancement de $exe..." -ForegroundColor Cyan
& $exe $args
