<#
.SYNOPSIS
    Prepara una ACTUALIZACION a PreProduccion: compila, compara con lo que ya esta en
    deploy\publish y deploy\frontend, y deja en deploy\cambios\<fecha> SOLO los archivos
    que hay que copiar al servidor.

.DESCRIPTION
    Se ejecuta EN LA MAQUINA DE DESARROLLO (no requiere Administrador). Hace lo mismo que se
    hacia a mano ("actualizar la carpeta deploy y copiar solo lo que cambio"):

      1. Compila el frontend (npm run build:preproduction) y publica el backend (Release)
         en una carpeta temporal.
      2. Compara con deploy\publish y deploy\frontend (lo que hay hoy en el servidor).
         Los archivos de texto (.json, .config, .html) se comparan sin importar CRLF/LF.
      3. Respalda deploy\publish y deploy\frontend en deploy\backups\artefactos-previos_<fecha>.zip
      4. Actualiza deploy\publish y deploy\frontend con la version nueva.
      5. Crea deploy\cambios\<fecha>\ con:
            publish\    -> solo los archivos nuevos o modificados del backend
            frontend\   -> el frontend completo (pesa ~1.5 MB; los nombres de chunk cambian en cada build)
            LEEME.txt   -> pasos para copiar al servidor y ejecutar Update-PreProduction.ps1

    NO contiene secretos y NO toca el servidor.

.PARAMETER RepoRoot
    Raiz del repositorio a compilar. Default: carpeta padre de deploy\.

.PARAMETER DeployDir
    Carpeta deploy donde estan publish\ y frontend\. Default: la carpeta de este script.

.PARAMETER SoloComparar
    Compila y muestra las diferencias, pero NO modifica deploy\ (sin respaldo, sin sincronizar).

.PARAMETER VerificacionSql
    Ruta (relativa a la raiz del repo) de un script SQL de solo lectura que el DBA debe ejecutar
    ANTES del despliegue (por ejemplo, cuando la version incluye una migracion con claves foraneas).
    Se copia al paquete y se agrega como paso 0 del LEEME.

.EXAMPLE
    .\deploy\Preparar-Actualizacion.ps1
    .\deploy\Preparar-Actualizacion.ps1 -SoloComparar
    .\deploy\Preparar-Actualizacion.ps1 -VerificacionSql database\verificar-huerfanos.sql
#>

[CmdletBinding()]
param(
    [string] $RepoRoot,
    [string] $DeployDir,
    [switch] $SoloComparar,
    [string] $VerificacionSql
)

$ErrorActionPreference = "Stop"

# En Windows PowerShell 5.1 $PSScriptRoot no esta disponible en los defaults de param().
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $DeployDir) { $DeployDir = $scriptDir }
if (-not $RepoRoot)  { $RepoRoot  = Split-Path -Parent $scriptDir }

function Write-Step($msg) { Write-Host "`n=== $msg ===" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "  [OK] $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "  [!] $msg" -ForegroundColor Yellow }

$stamp      = Get-Date -Format "yyyyMMdd-HHmmss"
$tmpRoot    = Join-Path $env:TEMP "gb-actualizacion-$stamp"
$newPublish = Join-Path $tmpRoot "publish"
$newFront   = Join-Path $RepoRoot "web\dist\gestion-beneficios-web\browser"
$curPublish = Join-Path $DeployDir "publish"
$curFront   = Join-Path $DeployDir "frontend"
$textExt    = @(".json", ".config", ".html")

foreach ($d in @($curPublish, $curFront)) {
    if (-not (Test-Path $d)) { throw "No existe $d. Para el primer despliegue usar Package-Deploy.ps1." }
}

# ---------------------------------------------------------------------------
# 1. Compilar
# ---------------------------------------------------------------------------
Write-Step "Compilando frontend (build:preproduction)"
# Evita el error 'unable to verify the first certificate' al incrustar fuentes (proxy/CA corporativa).
if (-not $env:NODE_OPTIONS) { $env:NODE_OPTIONS = "--use-system-ca" }
Push-Location (Join-Path $RepoRoot "web")
try {
    if (-not (Test-Path "node_modules")) {
        npm.cmd ci
        if ($LASTEXITCODE -ne 0) { throw "npm ci fallo (exit $LASTEXITCODE)." }
    }
    npm.cmd run build:preproduction
    if ($LASTEXITCODE -ne 0) { throw "El build del frontend fallo (exit $LASTEXITCODE)." }
} finally {
    Pop-Location
}
if (-not (Test-Path $newFront)) { throw "No se encontro la salida del frontend en: $newFront" }
Write-Ok "Frontend compilado"

Write-Step "Publicando backend (Release)"
dotnet publish (Join-Path $RepoRoot "src\GestionBeneficios.Api") -c Release -o $newPublish
if ($LASTEXITCODE -ne 0) { throw "El publish del backend fallo (exit $LASTEXITCODE)." }
Write-Ok "Backend publicado en carpeta temporal"

# ---------------------------------------------------------------------------
# 2. Comparar
# ---------------------------------------------------------------------------
function Get-FileMap($root) {
    $map = @{}
    Get-ChildItem $root -Recurse -File | ForEach-Object { $map[$_.FullName.Substring($root.Length + 1)] = $_.FullName }
    return $map
}

function Test-SameFile($a, $b) {
    $ext = [IO.Path]::GetExtension($a).ToLowerInvariant()
    if ($textExt -contains $ext) {
        $ta = ([IO.File]::ReadAllText($a)) -replace "`r`n", "`n"
        $tb = ([IO.File]::ReadAllText($b)) -replace "`r`n", "`n"
        return ($ta -ceq $tb)
    }
    return ((Get-FileHash $a).Hash -eq (Get-FileHash $b).Hash)
}

function Compare-Folders($oldRoot, $newRoot) {
    $old = Get-FileMap $oldRoot
    $new = Get-FileMap $newRoot
    $r = @{ Nuevos = @(); Modificados = @(); Eliminar = @(); Iguales = 0 }
    foreach ($k in $new.Keys) {
        if (-not $old.ContainsKey($k))                { $r.Nuevos += $k }
        elseif (-not (Test-SameFile $old[$k] $new[$k])) { $r.Modificados += $k }
        else                                           { $r.Iguales++ }
    }
    foreach ($k in $old.Keys) { if (-not $new.ContainsKey($k)) { $r.Eliminar += $k } }
    return $r
}

Write-Step "Comparando con lo que ya esta en deploy\"
$pub = Compare-Folders $curPublish $newPublish
$fe  = Compare-Folders $curFront   $newFront

Write-Host ("  backend : {0} nuevos, {1} modificados, {2} a eliminar, {3} sin cambios" -f $pub.Nuevos.Count, $pub.Modificados.Count, $pub.Eliminar.Count, $pub.Iguales)
Write-Host ("  frontend: {0} nuevos, {1} modificados, {2} a eliminar, {3} sin cambios" -f $fe.Nuevos.Count, $fe.Modificados.Count, $fe.Eliminar.Count, $fe.Iguales)
Write-Host "`n  Backend - archivos a copiar:"
(@($pub.Nuevos) + @($pub.Modificados)) | Sort-Object | ForEach-Object { Write-Host "    $_" }
if ($pub.Eliminar.Count -gt 0) {
    Write-Host "`n  Backend - archivos a ELIMINAR en el servidor:" -ForegroundColor Yellow
    $pub.Eliminar | Sort-Object | ForEach-Object { Write-Host "    $_" }
}

if (($pub.Nuevos.Count + $pub.Modificados.Count + $pub.Eliminar.Count + $fe.Nuevos.Count + $fe.Modificados.Count + $fe.Eliminar.Count) -eq 0) {
    Write-Ok "No hay cambios respecto a deploy\. No se genera paquete de actualizacion."
    Remove-Item $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
    return
}

if ($SoloComparar) {
    Write-Warn "Modo -SoloComparar: no se modifico nada en deploy\."
    Remove-Item $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
    return
}

# ---------------------------------------------------------------------------
# 3. Respaldar artefactos previos
# ---------------------------------------------------------------------------
Write-Step "Respaldando artefactos previos"
$backupDir = Join-Path $DeployDir "backups"
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$zip = Join-Path $backupDir "artefactos-previos_$stamp.zip"
Compress-Archive -Path $curPublish, $curFront -DestinationPath $zip -CompressionLevel Optimal
Write-Ok "Respaldo: $zip"

# ---------------------------------------------------------------------------
# 4. Paquete de cambios (ANTES de sincronizar, con rutas relativas)
# ---------------------------------------------------------------------------
Write-Step "Armando deploy\cambios\$stamp"
$cambios   = Join-Path $DeployDir "cambios\$stamp"
$cPublish  = Join-Path $cambios "publish"
$cFrontend = Join-Path $cambios "frontend"
New-Item -ItemType Directory -Path $cPublish, $cFrontend -Force | Out-Null

foreach ($rel in (@($pub.Nuevos) + @($pub.Modificados))) {
    $dest = Join-Path $cPublish $rel
    New-Item -ItemType Directory -Path (Split-Path -Parent $dest) -Force | Out-Null
    Copy-Item (Join-Path $newPublish $rel) $dest -Force
}
Copy-Item (Join-Path $newFront "*") $cFrontend -Recurse -Force

# ---------------------------------------------------------------------------
# 5. Sincronizar deploy\publish y deploy\frontend con la version nueva
# ---------------------------------------------------------------------------
Write-Step "Actualizando deploy\publish y deploy\frontend"
foreach ($rel in (@($pub.Nuevos) + @($pub.Modificados))) {
    $dest = Join-Path $curPublish $rel
    New-Item -ItemType Directory -Path (Split-Path -Parent $dest) -Force | Out-Null
    Copy-Item (Join-Path $newPublish $rel) $dest -Force
}
foreach ($rel in $pub.Eliminar) { Remove-Item (Join-Path $curPublish $rel) -Force -ErrorAction SilentlyContinue }

Get-ChildItem $curFront -Force | Remove-Item -Recurse -Force
Copy-Item (Join-Path $newFront "*") $curFront -Recurse -Force
Write-Ok "deploy\publish y deploy\frontend actualizados"

# ---------------------------------------------------------------------------
# 6. LEEME con los pasos
# ---------------------------------------------------------------------------
$eliminarTxt = "(ninguno)"
if ($pub.Eliminar.Count -gt 0) { $eliminarTxt = ($pub.Eliminar | Sort-Object) -join "`r`n  " }
$copiarTxt = ((@($pub.Nuevos) + @($pub.Modificados)) | Sort-Object) -join "`r`n  "

$paso0 = ""
if ($VerificacionSql) {
    $sqlOrigen = Join-Path $RepoRoot $VerificacionSql
    if (-not (Test-Path $sqlOrigen)) { throw "No se encontro el script de verificacion: $sqlOrigen" }
    $sqlNombre = Split-Path -Leaf $sqlOrigen
    Copy-Item $sqlOrigen (Join-Path $cambios $sqlNombre) -Force
    $paso0 = @"
0) ANTES DE TODO: VERIFICACION EN LA BASE DE DATOS (DBA, solo lectura)
   Esta version incluye una migracion de base de datos que la API aplica sola al arrancar.
   a. Abrir $sqlNombre (incluido en este paquete) en SSMS, sobre la base de PreProduccion.
   b. Ejecutarlo. Debe devolver TotalHuerfanos = 0 en TODAS las filas.
   c. Si alguna fila es mayor que 0: NO DESPLEGAR. Enviar el resultado a desarrollo.
   d. Recomendado: respaldo (BACKUP DATABASE) de la base antes de continuar.

"@
}

$leeme = @"
ACTUALIZACION A PREPRODUCCION - generada $stamp
================================================

$paso0
1) COPIAR AL SERVIDOR (escritorio remoto), a la carpeta C:\deploy
   a. publish\   -> copiar SOBRE C:\deploy\publish  (reemplazar los archivos existentes).
                    Solo contiene los archivos que cambiaron:
  $copiarTxt

   b. frontend\  -> BORRAR el contenido de C:\deploy\frontend y copiar aqui TODO el contenido
                    de esta carpeta frontend\ (los nombres de chunk cambian en cada build).

   c. Eliminar en C:\deploy\publish (si existen):
  $eliminarTxt

2) EJECUTAR EN EL SERVIDOR (PowerShell COMO ADMINISTRADOR), en C:\deploy
   cd C:\deploy
   .\Update-PreProduction.ps1 -PublishSource ".\publish" -FrontendSource ".\frontend" -WhatIf   # simulacion
   .\Update-PreProduction.ps1 -PublishSource ".\publish" -FrontendSource ".\frontend"           # aplicar

   El script detiene el sitio, respalda la version actual en C:\deploy\backups, reemplaza los
   archivos, reinicia y verifica http://localhost:9020/api/health.
   NO toca IIS, el Application Pool ni las variables de entorno (secretos).

3) VERIFICAR
   - http://localhost:9020/api/health  -> status ok
   - Abrir la aplicacion y probar las pantallas afectadas por el cambio.

4) REVERTIR (si algo falla)
   Copiar el respaldo mas reciente de C:\deploy\backups\ sobre la carpeta del sitio
   (C:\inetpub\sites\gestion-beneficios) y reiniciar el Application Pool GestionBeneficiosPool.

NOTAS
 - Si el cambio incluye una migracion EF Core nueva, la API la aplica sola al arrancar (MigrateAsync).
 - Los secretos (connection string, JWT key, SMTP) ya estan en el Application Pool; no se tocan.
"@
Set-Content -Path (Join-Path $cambios "LEEME.txt") -Value $leeme -Encoding UTF8

Remove-Item $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue

Write-Step "Listo"
Write-Host "Paquete para copiar al servidor: $cambios" -ForegroundColor Cyan
Write-Host "Siga los pasos de LEEME.txt (copiar por escritorio remoto y ejecutar Update-PreProduction.ps1 como Administrador)." -ForegroundColor Cyan
