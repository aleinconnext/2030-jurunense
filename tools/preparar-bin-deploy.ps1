# Preenche bin\ com Instant Client Oracle 32-bit + fbclient + VC++ x86.
# Uso: powershell -ExecutionPolicy Bypass -File tools\preparar-bin-deploy.ps1

$ErrorActionPreference = 'Stop'
$Root = Split-Path (Split-Path $PSScriptRoot -Parent) -ErrorAction SilentlyContinue
if (-not $Root) { $Root = Resolve-Path (Join-Path $PSScriptRoot '..') }
$Bin = Join-Path $Root 'bin'
$OraSrc = 'C:\instantclient_19_28'
$FbSrc = 'C:\Program Files (x86)\Firebird\Firebird_2_5\bin'
$Wow = 'C:\Windows\SysWOW64'

if (-not (Test-Path $OraSrc)) { throw "Instant Client 32-bit não encontrado: $OraSrc" }
New-Item -ItemType Directory -Force -Path $Bin | Out-Null
$Ic = Join-Path $Bin 'instantclient'
New-Item -ItemType Directory -Force -Path $Ic | Out-Null

Write-Host "Destino: $Bin"
Get-ChildItem $OraSrc -Filter '*.dll' | Where-Object { $_.Name -ne 'oraocci19d.dll' } | ForEach-Object {
  Copy-Item $_.FullName (Join-Path $Bin $_.Name) -Force
  Copy-Item $_.FullName (Join-Path $Ic $_.Name) -Force
}
$Vc = @('vcruntime140.dll','msvcp140.dll','msvcp140_1.dll','msvcp140_2.dll','concrt140.dll','vccorlib140.dll','ucrtbase.dll')
foreach ($d in $Vc) {
  $s = Join-Path $Wow $d
  if (Test-Path $s) {
    Copy-Item $s (Join-Path $Bin $d) -Force
    Copy-Item $s (Join-Path $Ic $d) -Force
  }
}
$fb = Join-Path $FbSrc 'fbclient.dll'
if (Test-Path $fb) { Copy-Item $fb (Join-Path $Bin 'fbclient.dll') -Force }

$obrig = @('oci.dll','oraociei19.dll','orannzsbb19.dll','oraons.dll','fbclient.dll','vcruntime140.dll')
foreach ($o in $obrig) {
  if (-not (Test-Path (Join-Path $Bin $o))) { throw "Faltou $o em $Bin" }
  Write-Host "OK $o"
}
Write-Host "Pronto. Copie a pasta bin inteira para o PC do caixa (ex.: C:\2030\bin)."
