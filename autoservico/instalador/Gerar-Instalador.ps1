# Monta a pasta do instalador do totem. Nao copia .ini, senha, certificado nem banco.
# Uso: powershell -ExecutionPolicy Bypass -File autoservico\instalador\Gerar-Instalador.ps1

$ErrorActionPreference = "Stop"
$Inst = $PSScriptRoot
$Repo = (Resolve-Path (Join-Path $Inst "..\..")).Path
$Electron = Join-Path $Repo "autoservico\electron"
$ApiBin = Join-Path $Repo "smartpos\api\bin"
$Saida = Join-Path $Inst "saida\Totem-Jurunense"
$Payload = Join-Path $Saida "payload"
$SchemasSrc = "D:\Delphi\componentes\ACBrLib\Exemplos\ACBrDFe\Schemas\NFe"

function Exigir($caminho, $msg) {
  if (-not (Test-Path $caminho)) { throw $msg }
}

Exigir (Join-Path $Electron "node_modules\electron\dist\electron.exe") "Electron nao encontrado. Rode npm install em autoservico\electron."
Exigir (Join-Path $Electron "node_modules\better-sqlite3\build\Release\better_sqlite3.node") "SQLite do Electron nao compilado. Rode npm run rebuild em autoservico\electron."
Exigir (Join-Path $ApiBin "PDV2030Api.exe") "PDV2030Api.exe nao encontrado. Compile a API com smartpos\api\compilar-api.bat."
Exigir (Join-Path $ApiBin "oci.dll") "Instant Client Oracle 32-bit nao encontrado em smartpos\api\bin."

if (Test-Path $Saida) { Remove-Item $Saida -Recurse -Force }
New-Item -ItemType Directory -Force -Path $Payload | Out-Null

Write-Host "Copiando o totem..."
$Totem = Join-Path $Payload "totem"
New-Item -ItemType Directory -Force -Path $Totem | Out-Null
& robocopy (Join-Path $Electron "node_modules\electron\dist") $Totem /E /NFL /NDL /NJH /NJS /nc /ns /np | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Falha ao copiar o Electron." }
Rename-Item (Join-Path $Totem "electron.exe") "PDV2030Totem.exe"
$app = Join-Path $Totem "resources\app"
New-Item -ItemType Directory -Force -Path $app | Out-Null
Copy-Item (Join-Path $Electron "main.js") $app
Copy-Item (Join-Path $Electron "package.json") $app
Copy-Item (Join-Path $Electron "src") (Join-Path $app "src") -Recurse
Copy-Item (Join-Path $Electron "renderer") (Join-Path $app "renderer") -Recurse

Write-Host "Copiando as bibliotecas do totem..."
$mods = Join-Path $app "node_modules"
New-Item -ItemType Directory -Force -Path $mods | Out-Null
& robocopy (Join-Path $Electron "node_modules") $mods /E /NFL /NDL /NJH /NJS /nc /ns /np /XD electron "@electron" | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Falha ao copiar node_modules do totem." }

Write-Host "Copiando o servidor da loja..."
$Api = Join-Path $Payload "api"
New-Item -ItemType Directory -Force -Path $Api | Out-Null
Get-ChildItem $ApiBin -File | Where-Object {
  $_.Extension -match '\.(exe|dll|png)$' -and $_.Name -notmatch '\.ini$'
} | ForEach-Object { Copy-Item $_.FullName $Api }
if (Test-Path (Join-Path $ApiBin "instantclient")) {
  Copy-Item (Join-Path $ApiBin "instantclient") (Join-Path $Api "instantclient") -Recurse
}
if (Test-Path (Join-Path $ApiBin "www")) {
  Copy-Item (Join-Path $ApiBin "www") (Join-Path $Api "www") -Recurse
}
New-Item -ItemType Directory -Force -Path (Join-Path $Api "Certificado") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $Api "nfce\xml") | Out-Null
if (Test-Path $SchemasSrc) {
  Copy-Item $SchemasSrc (Join-Path $Api "nfce\Schemas") -Recurse
} else {
  Write-Warning "Schemas da NFC-e nao encontrados em $SchemasSrc. A emissao fica desligada ate copiar os XSD."
}

Copy-Item (Join-Path $Inst "INSTALAR.bat") $Saida
Copy-Item (Join-Path $Inst "Instalar-Totem.ps1") $Saida
Copy-Item (Join-Path $Inst "Iniciar-Totem.ps1") $Saida
Copy-Item (Join-Path $Inst "Abrir-Painel.ps1") $Saida
Copy-Item (Join-Path $Inst "LEIA-ME.txt") $Saida

$zip = Join-Path $Inst "saida\Totem-Jurunense-Instalador.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
Write-Host "Compactando o instalador..."
Compress-Archive -Path $Saida -DestinationPath $zip -CompressionLevel Fastest

$tam = [math]::Round(((Get-ChildItem $Saida -Recurse -File | Measure-Object Length -Sum).Sum / 1MB), 1)
Write-Host "Instalador pronto: $Saida  ($tam MB)"
Write-Host "Pacote para copiar: $zip"
Write-Host "No computador novo: abra a pasta e de dois cliques em INSTALAR.bat"
