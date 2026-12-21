$Raiz = Split-Path -Parent $MyInvocation.MyCommand.Path
$Ini = Join-Path $Raiz "Api\PDV2030Api.ini"
$Porta = "9000"
if (Test-Path $Ini) {
  $linha = Select-String -Path $Ini -Pattern "^Porta=(.+)$" | Select-Object -First 1
  if ($linha) { $Porta = $linha.Matches[0].Groups[1].Value.Trim() }
}
Start-Process "http://127.0.0.1:${Porta}/setup"
