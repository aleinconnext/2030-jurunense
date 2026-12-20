# Assistente de instalacao do totem de autosservico Jurunense.
# Dois cliques em INSTALAR.bat. Modo silencioso so para o teste do gerador.

param(
  [switch]$Silencioso,
  [string]$Destino = "",
  [string]$Serial = "TOTEM-01",
  [int]$Tela = 1,
  [switch]$ApiLocal,
  [string]$UrlApi = "http://127.0.0.1:9000",
  [string]$OracleBanco = "",
  [string]$OracleUsuario = "",
  [string]$OracleSenha = "",
  [string]$AmbienteNfce = "H",
  [int]$LimiteCarga = 0,
  [switch]$IniciarComWindows,
  [switch]$NaoIniciar
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Origem = $PSScriptRoot
$Payload = Join-Path $Origem "payload"
if (-not (Test-Path (Join-Path $Payload "totem\PDV2030Totem.exe"))) {
  [System.Windows.Forms.MessageBox]::Show(
    "Os arquivos do totem nao estao nesta pasta.`nGere o instalador com Gerar-Instalador.ps1 e copie a pasta completa.",
    "Instalar Totem Jurunense",
    "OK",
    "Error"
  ) | Out-Null
  exit 1
}

function IpDaLoja {
  try {
    $ips = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
      Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" })
    $pref = $ips | Where-Object { $_.InterfaceAlias -match "Wi-Fi|Ethernet|Rede" } | Select-Object -First 1
    if ($pref) { return $pref.IPAddress }
    if ($ips.Count -gt 0) { return $ips[0].IPAddress }
  } catch {}
  return "127.0.0.1"
}

function NovoSegredo {
  $chars = 48..57 + 65..90 + 97..122
  -join ($chars | Get-Random -Count 32 | ForEach-Object { [char]$_ })
}

function TelasDisponiveis {
  try {
    Add-Type -AssemblyName System.Windows.Forms | Out-Null
    return @([System.Windows.Forms.Screen]::AllScreens | Sort-Object { $_.Bounds.X }, { $_.Bounds.Y })
  } catch {
    return @()
  }
}

function Atalho($caminho, $alvo, $args, $pasta, $icone) {
  $w = New-Object -ComObject WScript.Shell
  $s = $w.CreateShortcut($caminho)
  $s.TargetPath = $alvo
  if ($args) { $s.Arguments = $args }
  $s.WorkingDirectory = $pasta
  if ($icone -and (Test-Path $icone)) { $s.IconLocation = $icone }
  $s.Save()
}

function CopiarArvore($de, $para) {
  New-Item -ItemType Directory -Force -Path $para | Out-Null
  & robocopy $de $para /E /NFL /NDL /NJH /NJS /nc /ns /np | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "Falha ao copiar $de" }
}

function GravarIniTotem($pastaTotem, $serial, $tela, $urlApi) {
  $ini = @"
; Arquivo local do totem. Nao versionar.

[Servidor]
Porta=9100
Modo=loja

[Api]
Url=$urlApi
Serial=$serial
ChaveRegistro=
Conexao=

[Caixa]
NumCx=804
NumCxFiscal=804
CodFilial=8
NumRegiao=1
CodFunc=0
Senha=
Gaiola=1
FilialNome=Matriz
LojaNome=Jurunense Homecenter

[Totem]
OciosoSegundos=60
AvisoSegundos=15
PixTimeoutSegundos=120
Tela=$tela
TelaCheia=S
"@
  $utf8 = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText((Join-Path $pastaTotem "autosservico.ini"), $ini, $utf8)
}

function GravarIniApi($pastaApi, $oracleBanco, $oracleUsuario, $oracleSenha, $ambiente, $limite) {
  $ip = IpDaLoja
  $segredo = NovoSegredo
  $schemas = Join-Path $pastaApi "nfce\Schemas"
  $hab = if (Test-Path $schemas) { "S" } else { "N" }
  $pdv = @"
; Configuracao local da API. Nao versionar.

[Firebird]
Servidor=localhost
Porta=3050
Banco=
Usuario=SYSDBA
Senha=
VendorLib=fbclient.dll

[Oracle]
Banco=$oracleBanco
Usuario=$oracleUsuario
Senha=$oracleSenha
VendorLib=oci.dll

[PDV]
ModoSenha=TextoPlano
DiasPedidosVA=30
SenhaADM=PCINF1979
DirAtualizacao=

[WinThor]
VersaoRotina=PDV2030-JURUNENSE0.3

[NFCe]
Habilitado=$hab
Ambiente=$ambiente
Certificado=
SenhaCertificado=
IdCSC=
CSC=
Serie=
PathSchemas=$schemas
PathXML=
PathPDF=
SSLLib=4
Timeout=30000
ImprimirDANFE=N
"@
  $api = @"
; Configuracao local da API. Nao versionar.

[Servidor]
Porta=9000
UrlPublica=http://${ip}:9000
ConfigPDV=
Segredo=$segredo
ChaveRegistro=
ConexoesOracle=10

[Carga]
LimiteRegistros=$limite

[Cobrancas]
Dinheiro=D
Credito=CAR
Debito=CAR
Voucher=TK
Pix=PIX

[ParametroCaixa]
TIPOIMP=E
CODBANCO=800
SENHASANGSUPR=S
VALORMAIORSANGRIA=0

[Caixas]

[Terminais]
"@
  $utf8 = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText((Join-Path $pastaApi "PDV2030.ini"), $pdv, $utf8)
  [System.IO.File]::WriteAllText((Join-Path $pastaApi "PDV2030Api.ini"), $api, $utf8)
}

function Instalar($cfg) {
  $destino = $cfg.Destino
  $totemDst = Join-Path $destino "Totem"
  $apiDst = Join-Path $destino "Api"
  New-Item -ItemType Directory -Force -Path $destino | Out-Null
  New-Item -ItemType Directory -Force -Path (Join-Path $totemDst "dados") | Out-Null

  CopiarArvore (Join-Path $Payload "totem") $totemDst
  $urlApi = $cfg.UrlApi
  if ($cfg.ApiLocal) {
    if (-not (Test-Path (Join-Path $Payload "api\PDV2030Api.exe"))) {
      throw "Este instalador nao trouxe o servidor da loja. Escolha um servidor que ja esteja em outro computador."
    }
    CopiarArvore (Join-Path $Payload "api") $apiDst
    New-Item -ItemType Directory -Force -Path (Join-Path $apiDst "Certificado") | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $apiDst "nfce\xml") | Out-Null
    GravarIniApi $apiDst $cfg.OracleBanco $cfg.OracleUsuario $cfg.OracleSenha $cfg.AmbienteNfce $cfg.LimiteCarga
    $urlApi = "http://127.0.0.1:9000"
    try {
      netsh advfirewall firewall delete rule name="PDV2030 API Totem" | Out-Null
      netsh advfirewall firewall add rule name="PDV2030 API Totem" dir=in action=allow protocol=TCP localport=9000 | Out-Null
    } catch {}
  }

  GravarIniTotem $totemDst $cfg.Serial $cfg.Tela $urlApi

  Copy-Item (Join-Path $Origem "Iniciar-Totem.ps1") (Join-Path $destino "Iniciar-Totem.ps1") -Force
  Copy-Item (Join-Path $Origem "Abrir-Painel.ps1") (Join-Path $destino "Abrir-Painel.ps1") -Force
  Copy-Item (Join-Path $Origem "LEIA-ME.txt") (Join-Path $destino "LEIA-ME.txt") -Force

  $iniciarCmd = Join-Path $destino "Abrir Totem.bat"
  @"
@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Iniciar-Totem.ps1"
"@ | Set-Content -Path $iniciarCmd -Encoding ASCII

  $painelCmd = Join-Path $destino "Abrir Painel da Loja.bat"
  @"
@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Abrir-Painel.ps1"
"@ | Set-Content -Path $painelCmd -Encoding ASCII

  $icone = Join-Path $totemDst "PDV2030Totem.exe"
  $desktop = [Environment]::GetFolderPath("Desktop")
  $menu = Join-Path ([Environment]::GetFolderPath("StartMenu")) "Programs\Jurunense"
  New-Item -ItemType Directory -Force -Path $menu | Out-Null
  Atalho (Join-Path $desktop "Totem Jurunense.lnk") "powershell.exe" "-NoProfile -ExecutionPolicy Bypass -File `"$destino\Iniciar-Totem.ps1`"" $destino $icone
  Atalho (Join-Path $menu "Totem Jurunense.lnk") "powershell.exe" "-NoProfile -ExecutionPolicy Bypass -File `"$destino\Iniciar-Totem.ps1`"" $destino $icone
  if ($cfg.ApiLocal) {
    Atalho (Join-Path $menu "Painel da Loja.lnk") "powershell.exe" "-NoProfile -ExecutionPolicy Bypass -File `"$destino\Abrir-Painel.ps1`"" $destino $icone
  }
  if ($cfg.IniciarComWindows) {
    $startup = [Environment]::GetFolderPath("Startup")
    Atalho (Join-Path $startup "Totem Jurunense.lnk") "powershell.exe" "-NoProfile -ExecutionPolicy Bypass -File `"$destino\Iniciar-Totem.ps1`"" $destino $icone
  }
}

if ($Silencioso) {
  if (-not $Destino) { throw "Informe -Destino no modo silencioso." }
  Instalar @{
    Destino = $Destino
    Serial = $Serial.ToUpper()
    Tela = $Tela
    ApiLocal = [bool]$ApiLocal
    UrlApi = $UrlApi
    OracleBanco = $OracleBanco
    OracleUsuario = $OracleUsuario
    OracleSenha = $OracleSenha
    AmbienteNfce = $AmbienteNfce
    LimiteCarga = $LimiteCarga
    IniciarComWindows = [bool]$IniciarComWindows
  }
  if (-not $NaoIniciar) {
    Start-Process -FilePath "powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$Destino\Iniciar-Totem.ps1`""
  }
  exit 0
}

$navy = [System.Drawing.Color]::FromArgb(19, 29, 82)
$azul = [System.Drawing.Color]::FromArgb(14, 50, 200)
$fundo = [System.Drawing.Color]::FromArgb(244, 242, 234)
$fonte = New-Object System.Drawing.Font("Segoe UI", 11)
$fonteTitulo = New-Object System.Drawing.Font("Segoe UI", 18, [System.Drawing.FontStyle]::Bold)

$form = New-Object System.Windows.Forms.Form
$form.Text = "Instalar Totem Jurunense"
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false
$form.MinimizeBox = $false
$form.ClientSize = New-Object System.Drawing.Size(720, 520)
$form.BackColor = $fundo
$form.Font = $fonte

$cab = New-Object System.Windows.Forms.Panel
$cab.Dock = "Top"
$cab.Height = 78
$cab.BackColor = $navy
$lblCab = New-Object System.Windows.Forms.Label
$lblCab.Text = "Totem de autosservico"
$lblCab.ForeColor = [System.Drawing.Color]::White
$lblCab.Font = $fonteTitulo
$lblCab.Location = New-Object System.Drawing.Point(24, 12)
$lblCab.AutoSize = $true
$lblPasso = New-Object System.Windows.Forms.Label
$lblPasso.ForeColor = [System.Drawing.Color]::White
$lblPasso.Location = New-Object System.Drawing.Point(26, 48)
$lblPasso.AutoSize = $true
$cab.Controls.AddRange(@($lblCab, $lblPasso))

$corpo = New-Object System.Windows.Forms.Panel
$corpo.Location = New-Object System.Drawing.Point(0, 78)
$corpo.Size = New-Object System.Drawing.Size(720, 370)
$corpo.BackColor = $fundo

$rodape = New-Object System.Windows.Forms.Panel
$rodape.Dock = "Bottom"
$rodape.Height = 72
$rodape.BackColor = [System.Drawing.Color]::White
$btnVoltar = New-Object System.Windows.Forms.Button
$btnVoltar.Text = "Voltar"
$btnVoltar.Size = New-Object System.Drawing.Size(120, 40)
$btnVoltar.Location = New-Object System.Drawing.Point(360, 16)
$btnProx = New-Object System.Windows.Forms.Button
$btnProx.Text = "Continuar"
$btnProx.Size = New-Object System.Drawing.Size(160, 40)
$btnProx.Location = New-Object System.Drawing.Point(500, 16)
$btnProx.BackColor = $azul
$btnProx.ForeColor = [System.Drawing.Color]::White
$btnProx.FlatStyle = "Flat"
$rodape.Controls.AddRange(@($btnVoltar, $btnProx))

function NovaPagina {
  $p = New-Object System.Windows.Forms.Panel
  $p.Dock = "Fill"
  $p.Visible = $false
  $corpo.Controls.Add($p)
  return $p
}

function Rotulo($pai, $texto, $x, $y, $w = 660, $h = 28) {
  $l = New-Object System.Windows.Forms.Label
  $l.Text = $texto
  $l.Location = New-Object System.Drawing.Point($x, $y)
  $l.Size = New-Object System.Drawing.Size($w, $h)
  $pai.Controls.Add($l)
  return $l
}

$p1 = NovaPagina
Rotulo $p1 "Este assistente instala o totem em poucos passos." 28 20 660 28 | Out-Null
Rotulo $p1 "Nao e preciso instalar Node.js, Delphi nem o WinThor neste computador." 28 56 660 28 | Out-Null
Rotulo $p1 "Voce vai precisar de:" 28 104 660 24 | Out-Null
Rotulo $p1 "  - este computador ligado na rede da loja" 28 136 660 24 | Out-Null
Rotulo $p1 "  - um serial diferente para cada totem, por exemplo TOTEM-01" 28 164 660 24 | Out-Null
Rotulo $p1 "  - usuario e senha do WinThor, se o servidor ficar neste PC" 28 192 660 24 | Out-Null
Rotulo $p1 "  - o QR do caixa, gerado no painel da loja" 28 220 660 24 | Out-Null
Rotulo $p1 "Clique em Continuar para comecar." 28 272 660 24 | Out-Null

$p2 = NovaPagina
Rotulo $p2 "Onde instalar" 28 20 | Out-Null
$txtDestino = New-Object System.Windows.Forms.TextBox
$txtDestino.Location = New-Object System.Drawing.Point(28, 56)
$txtDestino.Size = New-Object System.Drawing.Size(540, 32)
$txtDestino.Text = Join-Path $env:LOCALAPPDATA "Jurunense\Autosservico"
$btnPasta = New-Object System.Windows.Forms.Button
$btnPasta.Text = "Procurar"
$btnPasta.Location = New-Object System.Drawing.Point(580, 54)
$btnPasta.Size = New-Object System.Drawing.Size(110, 32)
$btnPasta.Add_Click({
  $d = New-Object System.Windows.Forms.FolderBrowserDialog
  $d.SelectedPath = $txtDestino.Text
  if ($d.ShowDialog() -eq "OK") { $txtDestino.Text = $d.SelectedPath }
})
Rotulo $p2 "A pasta padrao nao pede senha de administrador." 28 100 660 24 | Out-Null
$p2.Controls.AddRange(@($txtDestino, $btnPasta))

$p3 = NovaPagina
Rotulo $p3 "Identificacao deste totem" 28 20 | Out-Null
Rotulo $p3 "Serial do totem" 28 64 | Out-Null
$txtSerial = New-Object System.Windows.Forms.TextBox
$txtSerial.Location = New-Object System.Drawing.Point(28, 92)
$txtSerial.Size = New-Object System.Drawing.Size(300, 32)
$txtSerial.Text = "TOTEM-01"
Rotulo $p3 "Tela em que o totem abre" 28 144 | Out-Null
$cmbTela = New-Object System.Windows.Forms.ComboBox
$cmbTela.DropDownStyle = "DropDownList"
$cmbTela.Location = New-Object System.Drawing.Point(28, 172)
$cmbTela.Size = New-Object System.Drawing.Size(420, 32)
$telas = TelasDisponiveis
if ($telas.Count -eq 0) {
  [void]$cmbTela.Items.Add("Tela 1")
} else {
  for ($i = 0; $i -lt $telas.Count; $i++) {
    $b = $telas[$i].Bounds
    $ori = if ($b.Height -gt $b.Width) { "vertical" } else { "horizontal" }
    [void]$cmbTela.Items.Add(("Tela {0}  ({1}x{2}, {3})" -f ($i + 1), $b.Width, $b.Height, $ori))
  }
}
$cmbTela.SelectedIndex = [Math]::Min(1, $cmbTela.Items.Count - 1)
if ($cmbTela.Items.Count -eq 1) { $cmbTela.SelectedIndex = 0 }
$chkInicio = New-Object System.Windows.Forms.CheckBox
$chkInicio.Text = "Abrir o totem sozinho quando o Windows ligar"
$chkInicio.Location = New-Object System.Drawing.Point(28, 230)
$chkInicio.Size = New-Object System.Drawing.Size(520, 28)
$chkInicio.Checked = $true
$p3.Controls.AddRange(@($txtSerial, $cmbTela, $chkInicio))

$p4 = NovaPagina
Rotulo $p4 "Servidor da loja" 28 20 | Out-Null
Rotulo $p4 "O totem precisa da API para carga, login, Pix e NFC-e." 28 52 660 28 | Out-Null
$rbLocal = New-Object System.Windows.Forms.RadioButton
$rbLocal.Text = "Instalar o servidor neste computador (recomendado no primeiro totem)"
$rbLocal.Location = New-Object System.Drawing.Point(28, 100)
$rbLocal.Size = New-Object System.Drawing.Size(660, 28)
$rbLocal.Checked = $true
$rbRemoto = New-Object System.Windows.Forms.RadioButton
$rbRemoto.Text = "O servidor ja esta em outro computador"
$rbRemoto.Location = New-Object System.Drawing.Point(28, 136)
$rbRemoto.Size = New-Object System.Drawing.Size(660, 28)
Rotulo $p4 "Endereco do servidor" 28 180 | Out-Null
$txtUrl = New-Object System.Windows.Forms.TextBox
$txtUrl.Location = New-Object System.Drawing.Point(28, 208)
$txtUrl.Size = New-Object System.Drawing.Size(420, 32)
$txtUrl.Text = "http://127.0.0.1:9000"
$txtUrl.Enabled = $false
$rbLocal.Add_CheckedChanged({ $txtUrl.Enabled = $rbRemoto.Checked })
$rbRemoto.Add_CheckedChanged({ $txtUrl.Enabled = $rbRemoto.Checked })
$p4.Controls.AddRange(@($rbLocal, $rbRemoto, $txtUrl))
if (-not (Test-Path (Join-Path $Payload "api\PDV2030Api.exe"))) {
  $rbLocal.Enabled = $false
  $rbLocal.Checked = $false
  $rbRemoto.Checked = $true
  $txtUrl.Enabled = $true
}

$p5 = NovaPagina
Rotulo $p5 "Acesso ao WinThor" 28 16 | Out-Null
Rotulo $p5 "Esses dados ficam so neste computador." 28 48 660 24 | Out-Null
Rotulo $p5 "Servidor Oracle  (host:porta/servico)" 28 84 | Out-Null
$txtOra = New-Object System.Windows.Forms.TextBox
$txtOra.Location = New-Object System.Drawing.Point(28, 112)
$txtOra.Size = New-Object System.Drawing.Size(420, 32)
$txtOra.Text = "10.1.1.241:1521/BDTESTE"
Rotulo $p5 "Usuario" 28 156 200 24 | Out-Null
$txtUser = New-Object System.Windows.Forms.TextBox
$txtUser.Location = New-Object System.Drawing.Point(28, 180)
$txtUser.Size = New-Object System.Drawing.Size(240, 32)
Rotulo $p5 "Senha" 290 156 200 24 | Out-Null
$txtPass = New-Object System.Windows.Forms.TextBox
$txtPass.Location = New-Object System.Drawing.Point(290, 180)
$txtPass.Size = New-Object System.Drawing.Size(240, 32)
$txtPass.UseSystemPasswordChar = $true
Rotulo $p5 "Ambiente da NFC-e" 28 228 | Out-Null
$cmbAmb = New-Object System.Windows.Forms.ComboBox
$cmbAmb.DropDownStyle = "DropDownList"
$cmbAmb.Location = New-Object System.Drawing.Point(28, 256)
$cmbAmb.Size = New-Object System.Drawing.Size(240, 32)
[void]$cmbAmb.Items.Add("Homologacao")
[void]$cmbAmb.Items.Add("Producao")
$cmbAmb.SelectedIndex = 0
$chkTeste = New-Object System.Windows.Forms.CheckBox
$chkTeste.Text = "Computador de teste: carregar no maximo 100 registros"
$chkTeste.Location = New-Object System.Drawing.Point(28, 304)
$chkTeste.Size = New-Object System.Drawing.Size(520, 28)
$p5.Controls.AddRange(@($txtOra, $txtUser, $txtPass, $cmbAmb, $chkTeste))

$p6 = NovaPagina
$lblFim = Rotulo $p6 "Pronto para instalar." 28 20 660 80
$barra = New-Object System.Windows.Forms.ProgressBar
$barra.Location = New-Object System.Drawing.Point(28, 120)
$barra.Size = New-Object System.Drawing.Size(660, 28)
$barra.Style = "Marquee"
$barra.Visible = $false
$p6.Controls.Add($barra)

$paginas = @($p1, $p2, $p3, $p4, $p5, $p6)
$script:passo = 0
$script:instalado = $false

function MostrarPasso {
  for ($i = 0; $i -lt $paginas.Count; $i++) { $paginas[$i].Visible = ($i -eq $script:passo) }
  $lblPasso.Text = "Passo $($script:passo + 1) de $($paginas.Count)"
  $btnVoltar.Enabled = ($script:passo -gt 0 -and -not $script:instalado)
  if ($script:passo -eq $paginas.Count - 1) {
    if ($script:instalado) {
      $btnProx.Text = "Abrir o totem"
    } else {
      $btnProx.Text = "Instalar"
    }
  } else {
    $btnProx.Text = "Continuar"
  }
}

function ValidarPasso {
  if ($script:passo -eq 1 -and [string]::IsNullOrWhiteSpace($txtDestino.Text)) {
    [System.Windows.Forms.MessageBox]::Show("Escolha a pasta de instalacao.", "Instalar Totem Jurunense") | Out-Null
    return $false
  }
  if ($script:passo -eq 2 -and [string]::IsNullOrWhiteSpace($txtSerial.Text)) {
    [System.Windows.Forms.MessageBox]::Show("Informe o serial do totem.", "Instalar Totem Jurunense") | Out-Null
    return $false
  }
  if ($script:passo -eq 3 -and $rbRemoto.Checked -and [string]::IsNullOrWhiteSpace($txtUrl.Text)) {
    [System.Windows.Forms.MessageBox]::Show("Informe o endereco do servidor da loja.", "Instalar Totem Jurunense") | Out-Null
    return $false
  }
  if ($script:passo -eq 4 -and $rbLocal.Checked) {
    if ([string]::IsNullOrWhiteSpace($txtOra.Text) -or [string]::IsNullOrWhiteSpace($txtUser.Text) -or [string]::IsNullOrWhiteSpace($txtPass.Text)) {
      [System.Windows.Forms.MessageBox]::Show("Informe o servidor, o usuario e a senha do WinThor.", "Instalar Totem Jurunense") | Out-Null
      return $false
    }
  }
  return $true
}

$btnVoltar.Add_Click({
  try {
    if ($script:passo -eq 5 -and $rbRemoto.Checked) { $script:passo = 3 }
    elseif ($script:passo -gt 0) { $script:passo-- }
    MostrarPasso
  } catch {
    [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "Instalar Totem Jurunense", "OK", "Error") | Out-Null
  }
})

$btnProx.Add_Click({
  try {
  if ($script:instalado) {
    Start-Process -FilePath "powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$($txtDestino.Text)\Iniciar-Totem.ps1`""
    $form.Close()
    return
  }
  if (-not (ValidarPasso)) { return }
  if ($script:passo -eq 3 -and $rbRemoto.Checked) { $script:passo = 5; MostrarPasso; return }
  if ($script:passo -lt 5) { $script:passo++; MostrarPasso; return }

  $btnProx.Enabled = $false
  $btnVoltar.Enabled = $false
  $barra.Visible = $true
  $lblFim.Text = "Instalando o totem. Isso pode levar alguns minutos..."
  $form.Refresh()
  try {
    $amb = if ($cmbAmb.SelectedIndex -eq 1) { "P" } else { "H" }
    $limite = if ($chkTeste.Checked) { 100 } else { 0 }
    Instalar @{
      Destino = $txtDestino.Text.Trim()
      Serial = $txtSerial.Text.Trim().ToUpper()
      Tela = ($cmbTela.SelectedIndex + 1)
      ApiLocal = $rbLocal.Checked
      UrlApi = $txtUrl.Text.Trim()
      OracleBanco = $txtOra.Text.Trim()
      OracleUsuario = $txtUser.Text.Trim()
      OracleSenha = $txtPass.Text
      AmbienteNfce = $amb
      LimiteCarga = $limite
      IniciarComWindows = $chkInicio.Checked
    }
    $script:instalado = $true
    $barra.Visible = $false
    $ip = IpDaLoja
    $txt = "Instalacao concluida.`r`n`r`n1. Abra o totem.`r`n2. No painel da loja, libere o caixa e mostre o QR."
    if ($rbLocal.Checked) {
      $txt += "`r`n   Painel: http://${ip}:9000/setup"
    } else {
      $txt += "`r`n   Painel: $($txtUrl.Text.Trim().TrimEnd('/'))/setup"
    }
    $txt += "`r`n3. No totem, leia o QR.`r`n4. Entre com a matricula e a senha do operador."
    $lblFim.Text = $txt
    $lblFim.Height = 220
    $btnProx.Text = "Abrir o totem"
    $btnProx.Enabled = $true
  } catch {
    $barra.Visible = $false
    $btnProx.Enabled = $true
    $btnVoltar.Enabled = $true
    [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "Nao foi possivel instalar", "OK", "Error") | Out-Null
  }
  } catch {
    [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "Instalar Totem Jurunense", "OK", "Error") | Out-Null
  }
})

$form.Controls.AddRange(@($corpo, $cab, $rodape))
$form.AcceptButton = $btnProx
MostrarPasso
[void]$form.ShowDialog()
