$Raiz = Split-Path -Parent $MyInvocation.MyCommand.Path
$Porta = "9000"
foreach ($Ini in @(
  (Join-Path $Raiz "Api\PDV2030.ini"),
  (Join-Path $Raiz "Api\PDV2030Api.ini")
)) {
  if (-not (Test-Path $Ini)) { continue }
  $linha = Select-String -Path $Ini -Pattern "^Porta=(.+)$" | Select-Object -First 1
  if ($linha) {
    $Porta = $linha.Matches[0].Groups[1].Value.Trim()
    break
  }
}
Start-Process "http://127.0.0.1:${Porta}/setup"
