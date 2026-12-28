# Compila Mi Temporada para el Forerunner 165 Music y deja el .prg en watch-temporada\bin.
# Uso: .\build-temporada.ps1 -BaseUrl "https://TU_USUARIO.github.io/hyrox-coach/" -DevKey "C:\ruta\developer_key"
#
# Con el Duelo, el mismo código -Partida en los dos relojes y un -Jugador distinto en cada uno:
#   ... -DueloUrl "https://TU_PROYECTO.vercel.app/api/duelo" -Partida "codigo-secreto" -Jugador 0 -Rival "Nombre"
#   ... lo mismo con -Jugador 1 -Rival "Nombre" -Device fr265s -Inicio "2027-01-07"
# El jugador 1 usa su propia agenda y sus retos (docs\j2) y no lleva las estadísticas del jugador 0.
param(
    [string]$BaseUrl = "",
    [string]$DevKey = "$HOME\.garmin\developer_key",
    [string]$Device = "fr165m",
    [string]$DueloUrl = "",
    [string]$Partida = "",
    [ValidateSet(0, 1)][int]$Jugador = 0,
    [string]$Rival = "Rival",
    [string]$Inicio = "2026-11-04"
)
$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$app = Join-Path $root "watch-temporada"

$sdkRoot = Join-Path $env:APPDATA "Garmin\ConnectIQ\Sdks"
$sdk = Get-ChildItem $sdkRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
if (-not $sdk) { throw "No encuentro el SDK en $sdkRoot. Instálalo con el SDK Manager de Connect IQ." }
$monkeyc = Join-Path $sdk.FullName "bin\monkeyc.bat"
if (-not (Test-Path $DevKey)) { throw "No encuentro la clave de desarrollador en $DevKey." }
if ($DueloUrl -ne "" -and $Partida -notmatch '^[A-Za-z0-9-]{10,64}$') { throw "-Partida debe tener entre 10 y 64 letras, números o guiones." }
if ($Rival -match '["\\$]') { throw "-Rival no puede llevar comillas, barras ni el signo del dólar." }
if ($BaseUrl -ne "" -and -not $BaseUrl.EndsWith("/")) { $BaseUrl += "/" }

# La agenda, los retos y las sugerencias publicados se incluyen como copia inicial para funcionar sin conexión.
$datos = if ($Jugador -eq 1) { "docs\j2" } else { "docs" }
Copy-Item (Join-Path $root "$datos\agenda.json") (Join-Path $app "resources\agenda_inicial.json") -Force
Copy-Item (Join-Path $root "$datos\retos.json") (Join-Path $app "resources\retos_inicial.json") -Force
Copy-Item (Join-Path $root "docs\sugerencias.json") (Join-Path $app "resources\sugerencias_inicial.json") -Force
Copy-Item (Join-Path $root "docs\curiosidades.json") (Join-Path $app "resources\curiosidades_inicial.json") -Force

# Estadísticas privadas (pulso, carga): se generan con tools/analisis.py a partir de los FIT del
# reloj y van dentro de la app, nunca en GitHub. Sin análisis, la app muestra un aviso.
$stats = Join-Path $app "resources\stats.json"
$statsSrc = Join-Path $env:USERPROFILE "Documents\hyrox-datos\stats_reloj.json"
if ($Jugador -eq 1) { Set-Content -Path $stats -Value "{}" -Encoding ascii } elseif (Test-Path $statsSrc) { Copy-Item $statsSrc $stats -Force } elseif (-not (Test-Path $stats)) { Set-Content -Path $stats -Value "{}" -Encoding ascii }

$config = Join-Path $app "source\Config.mc"
$original = Get-Content $config -Raw -Encoding UTF8
try {
    $updated = $original -replace 'const BASE_URL = ".*";', "const BASE_URL = `"$BaseUrl`";"
    $updated = $updated -replace 'const DUELO_URL = ".*";', "const DUELO_URL = `"$DueloUrl`";"
    $updated = $updated -replace 'const PARTIDA = ".*?";', "const PARTIDA = `"$Partida`";"
    $updated = $updated -replace 'const JUGADOR = \d;', "const JUGADOR = $Jugador;"
    $updated = $updated -replace 'const RIVAL = ".*?";', "const RIVAL = `"$Rival`";"
    $updated = $updated -replace 'const INICIO = ".*?";', "const INICIO = `"$Inicio`";"
    [IO.File]::WriteAllText($config, $updated, (New-Object Text.UTF8Encoding $false))

    New-Item -ItemType Directory -Force (Join-Path $app "bin") | Out-Null
    $output = Join-Path $app $(if ($Jugador -eq 1) { "bin\MiTemporada-j2.prg" } else { "bin\MiTemporada.prg" })
    & $monkeyc -d $Device -f (Join-Path $app "monkey.jungle") -o $output -y $DevKey -l 0
    if ($LASTEXITCODE -ne 0) { throw "La compilación ha fallado." }
    Write-Host "Listo: $output"
}
finally {
    [IO.File]::WriteAllText($config, $original, (New-Object Text.UTF8Encoding $false))
}
