$Raiz = Split-Path -Parent $MyInvocation.MyCommand.Path
$Ini = Join-Path $Raiz "Api\PDV2030Api.ini"
$Url = "http://127.0.0.1:9000/setup"
if (Test-Path $Ini) {
  $linha = Select-String -Path $Ini -Pattern "^UrlPublica=(.+)$" | Select-Object -First 1
  if ($linha) { $Url = ($linha.Matches[0].Groups[1].Value.Trim().TrimEnd("/") + "/setup") }
}
Start-Process $Url
