# Assemble une archive portable autonome JeremieTstream pour Windows x86_64
# en récoltant toutes les DLLs MINGW64 transitives via ldd (point fixe).
[CmdletBinding()]
param(
    [string]$Version = "0.9.10",
    [switch]$SmokeTest
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$BinDir = Join-Path $Root "zig-out\bin"
$Stage = Join-Path $Root "dist\JeremieTstream-$Version-windows-x86_64"
$Zip = "$Stage.zip"

if (-not (Test-Path (Join-Path $BinDir "opal.exe"))) {
    throw "zig-out\bin\opal.exe introuvable. Lancez d'abord .\build.ps1."
}

if (Test-Path $Stage) { Remove-Item -Recurse -Force $Stage }
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

# Copie des binaires construits + métadonnées GPL-3.0
foreach ($f in @("opal.exe", "opal-mcp.exe", "zig-bypassdpi.exe", "torrent_wrapper.dll")) {
    $src = Join-Path $BinDir $f
    if (Test-Path $src) { Copy-Item $src -Destination $Stage -Force }
}
Copy-Item (Join-Path $Root "LICENSE") -Destination $Stage -Force
Copy-Item (Join-Path $Root "docs\NOTICE.md") -Destination $Stage -Force

# Récolte des DLLs MINGW64 transitives via BFS sur les en-têtes PE (objdump -p),
# beaucoup plus rapide et déterministe qu'un point fixe ldd répété.
$env:MSYSTEM = "MINGW64"
$stagePosix = (& "C:\msys64\usr\bin\cygpath.exe" -u $Stage).Trim()
$bashScript = @'
set -euo pipefail
cd '__STAGE__'
declare -A seen=()
queue=()
for f in *.exe *.dll; do
    [ -e "$f" ] || continue
    key="${f,,}"
    seen["$key"]=1
    queue+=("$f")
done
idx=0
while [ "$idx" -lt "${#queue[@]}" ]; do
    cur="${queue[$idx]}"
    idx=$((idx + 1))
    while IFS= read -r dll; do
        [ -n "$dll" ] || continue
        key="${dll,,}"
        if [ -n "${seen[$key]:-}" ]; then continue; fi
        seen["$key"]=1
        if [ -f "/mingw64/bin/$dll" ]; then
            cp "/mingw64/bin/$dll" "$dll"
            queue+=("$dll")
        fi
    done < <(objdump -p "$cur" 2>/dev/null | sed -n 's/^[[:space:]]*DLL Name:[[:space:]]*//p' | tr -d '\r')
done
echo "DLL count: $(ls -1 *.dll 2>/dev/null | wc -l)"
missing=0
for f in *.exe *.dll; do
    [ -e "$f" ] || continue
    while IFS= read -r dll; do
        [ -n "$dll" ] || continue
        key="${dll,,}"
        if [ -f "$dll" ] || [ -f "/c/Windows/System32/$dll" ]; then continue; fi
        # Ignorer les DLLs virtuelles api-ms-win-* / ext-ms-win-* gérées par Windows
        if [[ "$key" == api-ms-win-* || "$key" == ext-ms-win-* ]]; then continue; fi
        echo "MISSING in ${f}: $dll"
        missing=1
    done < <(objdump -p "$f" 2>/dev/null | sed -n 's/^[[:space:]]*DLL Name:[[:space:]]*//p' | tr -d '\r')
done
[ "$missing" -eq 0 ] || exit 2
'@
$bashScript = $bashScript.Replace('__STAGE__', $stagePosix).Replace("`r`n", "`n")
$tmpSh = Join-Path $env:TEMP "jt-harvest-dlls.sh"
[System.IO.File]::WriteAllText($tmpSh, $bashScript, (New-Object System.Text.UTF8Encoding($false)))
$tmpShPosix = (& "C:\msys64\usr\bin\cygpath.exe" -u $tmpSh).Trim()
try {
    & "C:\msys64\usr\bin\bash.exe" -l $tmpShPosix
    $harvestExit = $LASTEXITCODE
} finally {
    Remove-Item $tmpSh -ErrorAction SilentlyContinue
}
if ($harvestExit -ne 0) { throw "Échec de la récolte DLL MINGW64 (code $harvestExit)" }

# Création du zip portable
if (Test-Path $Zip) { Remove-Item $Zip -Force }
Compress-Archive -Path "$Stage\*" -DestinationPath $Zip -CompressionLevel Optimal
$sizeMb = [math]::Round((Get-Item $Zip).Length / 1MB, 1)
Write-Host "> Archive portable créée : $Zip ($sizeMb Mo)" -ForegroundColor Green

if ($SmokeTest) {
    # Lance l'exécutable avec un PATH Windows minimal (sans MSYS2) pour vérifier l'autonomie DLL
    $cleanPath = "$env:SystemRoot\System32;$env:SystemRoot"
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = Join-Path $Stage "opal.exe"
    $psi.WorkingDirectory = $Stage
    $psi.UseShellExecute = $false
    $psi.EnvironmentVariables["PATH"] = $cleanPath
    $proc = [System.Diagnostics.Process]::Start($psi)
    Start-Sleep -Seconds 6
    if ($proc.HasExited) {
        throw "Smoke test ÉCHOUÉ : opal.exe s'est fermé avec le code $($proc.ExitCode)"
    }
    $proc.Kill()
    $proc.WaitForExit()
    Write-Host "> Smoke test réussi : opal.exe autonome hors MSYS2 (survie > 6 s)." -ForegroundColor Green
}
