# Crea un zip para jugar en otro PC sin instalar Godot.
# Contiene el propio Godot y el juego empaquetado; no necesita plantillas.
# Uso: powershell -ExecutionPolicy Bypass -File herramientas/empaquetar.ps1 [-Destino CARPETA]
param([string]$Destino = "")
$ErrorActionPreference = "Stop"
$raiz = Split-Path $PSScriptRoot -Parent
$superior = Split-Path $raiz -Parent
if (-not $Destino) { $Destino = Join-Path $superior "RobotHeist" }
$consola = Join-Path $superior "Godot_v4.7.1-stable_win64_console.exe"
$ventana = Join-Path $superior "Godot_v4.7.1-stable_win64.exe"
New-Item -ItemType Directory -Force $Destino | Out-Null
$paquete = Join-Path $Destino "RobotHeist.pck"
if (Test-Path $paquete) { Remove-Item $paquete }

# Godot escribe avisos por stderr; mandan el codigo de salida y el archivo creado.
$ErrorActionPreference = "Continue"
& $consola --headless --path $raiz --export-pack PC $paquete
$codigo = $LASTEXITCODE
$ErrorActionPreference = "Stop"
if ($codigo -ne 0 -or -not (Test-Path $paquete)) { throw "No se pudo crear el paquete (codigo $codigo)." }

# Godot carga solo el .pck que se llama igual que el ejecutable.
Copy-Item $ventana (Join-Path $Destino "RobotHeist.exe") -Force
$zip = "$Destino.zip"
Compress-Archive -Path $Destino -DestinationPath $zip -Force
"Listo: $zip"
