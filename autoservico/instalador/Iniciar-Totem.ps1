# Sobe o servidor da loja (se estiver instalado neste PC) e abre o totem.
$ErrorActionPreference = "Stop"
$Raiz = Split-Path -Parent $MyInvocation.MyCommand.Path
$ApiExe = Join-Path $Raiz "Api\PDV2030Api.exe"
$TotemExe = Join-Path $Raiz "Totem\PDV2030Totem.exe"
$PortaApi = 9000

function PortaAberta([int]$Porta) {
  try {
    $c = Get-NetTCPConnection -LocalPort $Porta -State Listen -ErrorAction SilentlyContinue
    return [bool]$c
  } catch {
    return $false
  }
}

if (-not (Test-Path $TotemExe)) {
  throw "Totem nao encontrado em $TotemExe"
}

if ((Test-Path $ApiExe) -and -not (PortaAberta $PortaApi)) {
  Start-Process -FilePath $ApiExe -WorkingDirectory (Split-Path $ApiExe) -WindowStyle Minimized
  $limite = (Get-Date).AddSeconds(20)
  while ((Get-Date) -lt $limite -and -not (PortaAberta $PortaApi)) {
    Start-Sleep -Milliseconds 400
  }
}

Start-Process -FilePath $TotemExe -WorkingDirectory (Split-Path $TotemExe)
