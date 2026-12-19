unit uApi.Setup;

(* QR de configuração do smart POS: um código por caixa do WinThor.

   O técnico abre GET /setup no navegador (PC, tablet ou celular), imprime ou mostra o QR do caixa desejado.
   O POS lê o QR (câmera Getnet ou cola o texto no simulado), grava a URL da API e chama
   POST /dispositivo/registro com serial + dados do caixa. O servidor vincula o aparelho ao caixa
   (arquivo .vinculos.json) e devolve o token.

   Payload (connection string no QR — o POS lê e se conecta sozinho):
     pdv2030://conectar?url=<url>&numcx=<n>&numcxfiscal=<n>&codfilial=<f>&chave=<c>&sig=<sig>
   Ainda aceita o formato antigo PDV2030|1|... e o JSON de /setup/caixa/:n.
   sig = 16 primeiros hex do HMAC-SHA256(Segredo, "1|url|numcx|numcxfiscal|codfilial|chave"). *)

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  uApi.Config;

{ Texto compacto que vai dentro do QR Code. }
function TextoQrCaixa(AConfig: TApiConfig; const ACaixa: TCaixaPOS): string;
{ Confere a assinatura do payload (sem o trecho |sig). }
function AssinaturaQrValida(AConfig: TApiConfig; const AUrl: string; ANumCx, ANumCxFiscal: Integer;
  const ACodFilial, AChave, ASig: string): Boolean;
{ Interpreta o texto lido pela câmera. Devolve False se não for um QR PDV2030. }
function InterpretarQr(const ATexto: string; out AUrl: string; out ANumCx, ANumCxFiscal: Integer;
  out ACodFilial, AChave, ASig: string): Boolean;
{ Página HTML com todos os caixas e o QR embutido (SVG), para imprimir/mostrar. }
function HtmlPaginaSetup(AConfig: TApiConfig): string;
{ JSON do payload de um caixa (QR + status). AComSvg=False na listagem (mais leve). }
function JsonSetupCaixa(AConfig: TApiConfig; const ACaixa: TCaixaPOS;
  AComSvg: Boolean = True): TJSONObject;
function JsonListaCaixas(AConfig: TApiConfig; const ACodFilial: string = ''): TJSONArray;

implementation

uses
  System.Hash, System.StrUtils, System.NetEncoding,
  ACBrDelphiZXingQRCode;

function EscHtml(const S: string): string;
begin
  Result := StringReplace(S, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
end;

function BaseAssinatura(const AUrl: string; ANumCx, ANumCxFiscal: Integer;
  const ACodFilial, AChave: string): string;
begin
  Result := Format('1|%s|%d|%d|%s|%s',
    [AUrl, ANumCx, ANumCxFiscal, ACodFilial, AChave]);
end;

function AssinarQr(AConfig: TApiConfig; const AUrl: string; ANumCx, ANumCxFiscal: Integer;
  const ACodFilial, AChave: string): string;
var
  Full: string;
begin
  Full := LowerCase(THashSHA2.GetHMAC(
    BaseAssinatura(AUrl, ANumCx, ANumCxFiscal, ACodFilial, AChave),
    AConfig.Segredo, SHA256));
  Result := Copy(Full, 1, 16);
end;

function AssinaturaQrValida(AConfig: TApiConfig; const AUrl: string; ANumCx, ANumCxFiscal: Integer;
  const ACodFilial, AChave, ASig: string): Boolean;
begin
  Result := SameText(Trim(ASig),
    AssinarQr(AConfig, Trim(AUrl), ANumCx, ANumCxFiscal, Trim(ACodFilial), Trim(AChave)));
end;

function EncQuery(const S: string): string;
begin
  Result := TNetEncoding.URL.Encode(S);
end;

function TextoQrCaixa(AConfig: TApiConfig; const ACaixa: TCaixaPOS): string;
{ Connection string lida pelo POS: URL da API + caixa + assinatura HMAC. }
var
  Url, Chave, Sig: string;
begin
  Url := AConfig.UrlPublica;
  Chave := AConfig.ChaveRegistro;
  Sig := AssinarQr(AConfig, Url, ACaixa.NumCx, ACaixa.NumCxFiscal, ACaixa.CodFilial, Chave);
  Result := Format(
    'pdv2030://conectar?url=%s&numcx=%d&numcxfiscal=%d&codfilial=%s&chave=%s&sig=%s',
    [EncQuery(Url), ACaixa.NumCx, ACaixa.NumCxFiscal, EncQuery(ACaixa.CodFilial),
     EncQuery(Chave), EncQuery(Sig)]);
end;

function JsonStr(O: TJSONObject; const N: string): string;
var
  V: TJSONValue;
begin
  Result := '';
  V := O.GetValue(N);
  if V <> nil then
    Result := Trim(V.Value);
end;

function JsonInt(O: TJSONObject; const N: string): Integer;
begin
  Result := StrToIntDef(JsonStr(O, N), 0);
end;

function InterpretarQrJson(const ATexto: string; out AUrl: string; out ANumCx, ANumCxFiscal: Integer;
  out ACodFilial, AChave, ASig: string): Boolean;
var
  V: TJSONValue;
  O: TJSONObject;
begin
  Result := False;
  V := TJSONObject.ParseJSONValue(ATexto);
  try
    if not (V is TJSONObject) then
      Exit;
    O := TJSONObject(V);
    if JsonInt(O, 'v') <> 1 then
      Exit;
    AUrl := JsonStr(O, 'url');
    ANumCx := JsonInt(O, 'numcx');
    ANumCxFiscal := JsonInt(O, 'numcxfiscal');
    ACodFilial := JsonStr(O, 'codfilial');
    AChave := JsonStr(O, 'chave');
    ASig := JsonStr(O, 'sig');
    Result := (AUrl <> '') and (ANumCx > 0) and (ANumCxFiscal > 0) and (ACodFilial <> '');
  finally
    V.Free;
  end;
end;

function QueryCampo(const AQuery, ANome: string): string;
var
  Resto, Item, Chave, Valor: string;
  P: Integer;
begin
  Result := '';
  Resto := AQuery;
  while Resto <> '' do
  begin
    P := Pos('&', Resto);
    if P > 0 then
    begin
      Item := Copy(Resto, 1, P - 1);
      Delete(Resto, 1, P);
    end
    else
    begin
      Item := Resto;
      Resto := '';
    end;
    P := Pos('=', Item);
    if P <= 0 then
      Continue;
    Chave := Copy(Item, 1, P - 1);
    Valor := Copy(Item, P + 1, MaxInt);
    if SameText(Chave, ANome) then
      Exit(TNetEncoding.URL.Decode(Valor));
  end;
end;

function InterpretarQrConexao(const ATexto: string; out AUrl: string; out ANumCx, ANumCxFiscal: Integer;
  out ACodFilial, AChave, ASig: string): Boolean;
var
  T, Query: string;
  P: Integer;
begin
  Result := False;
  T := Trim(ATexto);
  P := Pos('?', T);
  if P <= 0 then
    Exit;
  if not (StartsText('pdv2030://', T) or (Pos('numcx=', LowerCase(T)) > 0)) then
    Exit;
  Query := Copy(T, P + 1, MaxInt);
  AUrl := Trim(QueryCampo(Query, 'url'));
  ANumCx := StrToIntDef(Trim(QueryCampo(Query, 'numcx')), 0);
  ANumCxFiscal := StrToIntDef(Trim(QueryCampo(Query, 'numcxfiscal')), 0);
  ACodFilial := Trim(QueryCampo(Query, 'codfilial'));
  AChave := Trim(QueryCampo(Query, 'chave'));
  ASig := Trim(QueryCampo(Query, 'sig'));
  Result := (AUrl <> '') and (ANumCx > 0) and (ANumCxFiscal > 0) and (ACodFilial <> '') and
    (ASig <> '');
end;

function InterpretarQr(const ATexto: string; out AUrl: string; out ANumCx, ANumCxFiscal: Integer;
  out ACodFilial, AChave, ASig: string): Boolean;
var
  P: TArray<string>;
  T: string;
begin
  Result := False;
  AUrl := '';
  ANumCx := 0;
  ANumCxFiscal := 0;
  ACodFilial := '';
  AChave := '';
  ASig := '';
  T := Trim(ATexto);
  if T = '' then
    Exit;
  (* Aceita também o JSON de /setup/caixa/:n. *)
  if (Length(T) > 0) and (T[1] = '{') then
  begin
    Result := InterpretarQrJson(T, AUrl, ANumCx, ANumCxFiscal, ACodFilial, AChave, ASig);
    Exit;
  end;
  if InterpretarQrConexao(T, AUrl, ANumCx, ANumCxFiscal, ACodFilial, AChave, ASig) then
    Exit(True);
  P := T.Split(['|']);
  if (Length(P) < 8) or not SameText(P[0], 'PDV2030') or (P[1] <> '1') then
    Exit;
  AUrl := Trim(P[2]);
  ANumCx := StrToIntDef(Trim(P[3]), 0);
  ANumCxFiscal := StrToIntDef(Trim(P[4]), 0);
  ACodFilial := Trim(P[5]);
  AChave := Trim(P[6]);
  ASig := Trim(P[7]);
  Result := (AUrl <> '') and (ANumCx > 0) and (ANumCxFiscal > 0) and (ACodFilial <> '') and
    (Pos('|', AUrl) = 0);
end;

function SvgQr(const ATexto: string; AModuloPx: Integer = 4): string;
var
  QR: TDelphiZXingQRCode;
  R, C, N: Integer;
  SB: TStringBuilder;
begin
  QR := TDelphiZXingQRCode.Create;
  SB := TStringBuilder.Create;
  try
    QR.Data := ATexto;
    { ISO-8859-1: payload e ASCII (PDV2030|1|http...). UTF8BOM quebrava leitores Android/ZXing. }
    QR.Encoding := qrISO88591;
    QR.QuietZone := 2;
    QR.Update;
    N := QR.Rows;
    SB.AppendFormat(
      '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" shape-rendering="crispEdges">',
      [N * AModuloPx, N * AModuloPx, N, N]);
    SB.Append('<rect width="100%" height="100%" fill="#fff"/>');
    for R := 0 to QR.Rows - 1 do
      for C := 0 to QR.Columns - 1 do
        if QR.IsBlack[R, C] then
          SB.AppendFormat('<rect x="%d" y="%d" width="1" height="1" fill="#000"/>', [C, R]);
    SB.Append('</svg>');
    Result := SB.ToString;
  finally
    SB.Free;
    QR.Free;
  end;
end;

function JsonSetupCaixa(AConfig: TApiConfig; const ACaixa: TCaixaPOS;
  AComSvg: Boolean): TJSONObject;
var
  Url, Chave, Sig, Texto, Serial: string;
begin
  Url := AConfig.UrlPublica;
  Chave := AConfig.ChaveRegistro;
  Sig := AssinarQr(AConfig, Url, ACaixa.NumCx, ACaixa.NumCxFiscal, ACaixa.CodFilial, Chave);
  Texto := TextoQrCaixa(AConfig, ACaixa);
  Serial := AConfig.SerialDoCaixa(ACaixa.NumCx);
  Result := TJSONObject.Create;
  Result.AddPair('v', TJSONNumber.Create(1));
  Result.AddPair('url', Url);
  Result.AddPair('numcx', TJSONNumber.Create(ACaixa.NumCx));
  Result.AddPair('numcxfiscal', TJSONNumber.Create(ACaixa.NumCxFiscal));
  Result.AddPair('codfilial', ACaixa.CodFilial);
  Result.AddPair('nome', ACaixa.Nome);
  Result.AddPair('liberado', TJSONBool.Create(ACaixa.Liberado));
  Result.AddPair('ativo', TJSONBool.Create(Serial <> ''));
  Result.AddPair('chave', Chave);
  Result.AddPair('sig', Sig);
  Result.AddPair('texto', Texto);
  if AComSvg then
    Result.AddPair('svg', SvgQr(Texto));
  Result.AddPair('serialVinculado', Serial);
end;

function JsonListaCaixas(AConfig: TApiConfig; const ACodFilial: string): TJSONArray;
var
  Cx: TCaixaPOS;
begin
  Result := TJSONArray.Create;
  for Cx in AConfig.ListarCaixas do
    if (Trim(ACodFilial) = '') or SameText(Cx.CodFilial, Trim(ACodFilial)) then
      Result.AddElement(JsonSetupCaixa(AConfig, Cx, False));
end;

function HtmlPaginaSetup(AConfig: TApiConfig): string;
{ Painel SPA: login WinThor (rotina 551) + CRUD de caixas e QR.
  JS so com ASCII (sem template literal / acentos) para o dcc32 nao corromper o script. }
var
  UrlJs: string;
  JsUrl: TJSONString;
begin
  JsUrl := TJSONString.Create(AConfig.UrlPublica);
  try
    UrlJs := JsUrl.ToString;
  finally
    JsUrl.Free;
  end;
  Result :=
    '<!DOCTYPE html><html lang="pt-BR" data-bs-theme="light"><head><meta charset="utf-8"/>' +
    '<meta name="viewport" content="width=device-width,initial-scale=1"/>' +
    '<title>PDV 2030 - Gestao de caixas POS</title>' +
    '<link rel="stylesheet" href="/setup/bootstrap.min.css"/>' +
    '<link rel="stylesheet" href="/setup/tema.css"/>' +
    '</head><body>' +
    '<nav class="navbar juru-topo"><div class="container py-2 juru-topo-linha">' +
    '<img class="juru-logo" src="/setup/logo.png" alt="Jurunense Homecenter"/>' +
    '<div class="juru-topo-txt"><div class="navbar-brand mb-0">' +
    '<i data-lucide="monitor-smartphone" aria-hidden="true"></i>Gestao de caixas · smart POS</div>' +
    '<small><i data-lucide="server" aria-hidden="true"></i>Servidor ' +
    EscHtml(AConfig.UrlPublica) + ' · rotina WinThor 551</small></div>' +
    '<div id="who" class="navbar-text"></div></div></nav>' +
    '<main class="container py-3 md:py-4">' +
    '<div id="loginBox" class="juru-login"><div class="card"><div class="card-body p-3 md:p-4 text-center">' +
    '<img id="loginLogo" src="/setup/jota.png" alt="Jurunense"/>' +
    '<h2 class="h4 mb-2">Entrar com WinThor</h2>' +
    '<p class="text-secondary small text-start">Usuario e senha do WinThor (USUARIOBD). Precisa de acesso a rotina 551 na 530.</p>' +
    '<form id="frmLogin" action="/setup" method="post" autocomplete="on" onsubmit="return false" class="text-start">' +
    '<div class="mb-3"><label for="usuario" class="form-label"><i data-lucide="user" aria-hidden="true"></i>Usuario</label>' +
    '<input id="usuario" class="form-control" autocomplete="username" required/></div>' +
    '<div class="mb-3"><label for="senha" class="form-label"><i data-lucide="lock" aria-hidden="true"></i>Senha</label>' +
    '<input id="senha" class="form-control" type="password" autocomplete="current-password" required/></div>' +
    '<button type="button" class="btn-solid theme-primary w-100" id="btnLogin">' +
    '<i data-lucide="log-in" aria-hidden="true"></i>Entrar</button>' +
    '<div class="err" id="loginErr"></div></form></div></div></div>' +
    '<div id="filialBox" class="hide juru-painel">' +
    '<div class="card mb-3"><div class="card-body p-3 md:p-4">' +
    '<div class="juru-cabeca d-flex justify-content-between align-items-center flex-wrap gap-2 mb-3">' +
    '<h2 class="h4 mb-0"><i data-lucide="building" aria-hidden="true"></i>Escolha a filial</h2>' +
    '<button type="button" class="btn-outline theme-secondary" id="btnSairFilial">' +
    '<i data-lucide="log-out" aria-hidden="true"></i>Sair</button></div>' +
    '<p class="text-secondary small">Os caixas de cada filial vem do PCCAIXA do WinThor.</p>' +
    '<div id="listaFiliais" class="juru-filiais"></div>' +
    '<div class="err" id="filialErr"></div></div></div></div>' +
    '<div id="painel" class="hide juru-painel">' +
    '<div class="card mb-3"><div class="card-body p-3 md:p-4">' +
    '<div class="juru-cabeca d-flex justify-content-between align-items-center flex-wrap gap-2 mb-3">' +
    '<h2 class="h4 mb-0"><i data-lucide="store" aria-hidden="true"></i><span id="titCaixas">Caixas POS</span></h2>' +
    '<div class="juru-cabeca-btns d-flex gap-2">' +
    '<button type="button" class="btn-outline theme-secondary" id="btnTrocarFilial">' +
    '<i data-lucide="building" aria-hidden="true"></i>Trocar filial</button>' +
    '<button type="button" class="btn-outline theme-secondary" id="btnSair">' +
    '<i data-lucide="log-out" aria-hidden="true"></i>Sair</button></div></div>' +
    '<div class="juru-filial-atual mb-3"><label class="form-label" for="selFilial">' +
    '<i data-lucide="building" aria-hidden="true"></i>Filial em trabalho</label>' +
    '<select id="selFilial" class="form-control"></select></div>' +
    '<p class="text-secondary small">Selecione o caixa para ver o cadastro completo do WinThor.</p>' +
    '<div class="table-responsive mt-3 juru-tabela"><table class="table table-hover align-middle mb-0 lg:table-stacked"><thead><tr>' +
    '<th>Caixa</th><th>Nome</th><th>Serie</th><th>Documento</th><th>Posicao</th><th>Operador</th><th>POS</th><th>Aparelho</th><th></th>' +
    '</tr></thead><tbody id="tb"></tbody></table></div><div class="err" id="listaErr"></div>' +
    '</div></div></div>' +
    '<div id="detalhe" class="hide juru-painel"><div class="card mb-3"><div class="card-body p-3 md:p-4">' +
    '<div class="juru-cabeca d-flex justify-content-between align-items-center flex-wrap gap-2 mb-3">' +
    '<h2 class="h4 mb-0"><i data-lucide="store" aria-hidden="true"></i><span id="detTit">Caixa</span></h2>' +
    '<div class="juru-cabeca-btns d-flex gap-2">' +
    '<button type="button" class="btn-outline theme-secondary" id="btnVoltarLista">' +
    '<i data-lucide="arrow-left" aria-hidden="true"></i>Voltar</button>' +
    '<button type="button" class="btn-solid theme-primary" id="btnDetQr">' +
    '<i data-lucide="qr-code" aria-hidden="true"></i>QR</button>' +
    '<button type="button" class="btn-outline theme-secondary" id="btnDetLib"></button>' +
    '<button type="button" class="btn-outline theme-secondary" id="btnDetDesv">' +
    '<i data-lucide="unlink" aria-hidden="true"></i>Desvincular</button></div></div>' +
    '<p class="text-secondary small" id="detResumo"></p>' +
    '<div id="detCampos" class="juru-campos"></div><div class="err" id="detErr"></div>' +
    '</div></div></div>' +
    '</main><div id="modal"><div class="box"><h3 id="mTit" class="h5"></h3><div id="mSvg"></div>' +
    '<p id="mTxt"></p>' +
    '<p class="small text-secondary">No POS: Configurar - Ler QR. O aparelho conecta sozinho com a assinatura.</p>' +
    '<div class="juru-modal-btns d-flex flex-wrap gap-2 justify-content-center">' +
    '<button type="button" class="btn-outline theme-secondary" id="btnFechaModal">' +
    '<i data-lucide="x" aria-hidden="true"></i>Fechar</button>' +
    '<button type="button" class="btn-solid theme-primary" id="btnPrint">' +
    '<i data-lucide="printer" aria-hidden="true"></i>Imprimir</button></div></div></div>' +
    '<script src="/setup/lucide.min.js"></script>' +
    '<script>' +
    '(function(){' +
    'if(location.search){history.replaceState(null,"","/setup");}' +
    'var U=' + UrlJs + ';' +
    'var tok=sessionStorage.getItem("setupTok")||"";' +
    'var filial=sessionStorage.getItem("setupFilial")||"";' +
    'var filiais=[];' +
    'function $(id){return document.getElementById(id);}' +
    'function api(m,p,b){var o={method:m,headers:{Accept:"application/json"}};' +
    'if(tok)o.headers.Authorization="Bearer "+tok;' +
    'if(b!==undefined){o.headers["Content-Type"]="application/json; charset=utf-8";o.body=JSON.stringify(b);}' +
    'return fetch(p,o).then(function(r){return r.json().catch(function(){return {};}).then(function(j){' +
    'if(!r.ok)throw new Error(j.erro||("HTTP "+r.status));return j;});});}' +
    'function badge(c){if(c.ativo)return ''<span class="badge badge-subtle theme-success">Ativo</span>'';' +
    'if(c.liberado)return ''<span class="badge badge-subtle theme-primary">Liberado</span>'';' +
    'return ''<span class="badge badge-subtle theme-danger">Bloqueado</span>'';}' +
    'function fecharModal(){$("modal").className="";}' +
    'function mostrarQr(n){api("GET","/setup/caixa/"+n).then(function(c){' +
    '$("mTit").textContent=(c.nome||"")+" - caixa "+c.numcx;' +
    '$("mSvg").innerHTML=c.svg||"";$("mTxt").textContent=c.texto||"";' +
    '$("modal").className="open";}).catch(function(e){alert(e.message);});}' +
    'function icone(n){return n?''<i data-lucide="''+n+''" aria-hidden="true"></i>'':"";}' +
    'function pintar(){if(window.lucide&&lucide.createIcons)lucide.createIcons();}' +
    'function cel(tr,html,rotulo){var td=document.createElement("td");td.innerHTML=html;' +
    'if(rotulo)td.setAttribute("data-cell",rotulo);tr.appendChild(td);return td;}' +
    'function btn(txt,cls,fn,dis,ic){var b=document.createElement("button");b.type="button";' +
    'b.innerHTML=icone(ic)+"<span>"+txt+"</span>";' +
    'b.className=cls||"btn-solid theme-primary btn-sm";b.disabled=!!dis;b.onclick=fn;return b;}' +
    'function nomeFilial(cod){var i,f;for(i=0;i<filiais.length;i++){f=filiais[i];' +
    'if(String(f.codigo)===String(cod))return (f.nome||("Filial "+cod));}return "Filial "+cod;}' +
    'function preencherSelect(){var s=$("selFilial");s.innerHTML="";' +
    'filiais.forEach(function(f){var o=document.createElement("option");o.value=f.codigo;' +
    'o.textContent=f.codigo+" - "+(f.nome||"");if(String(f.codigo)===String(filial))o.selected=true;s.appendChild(o);});}' +
    'function mostrarFiliais(){$("loginBox").classList.add("hide");$("painel").classList.add("hide");$("detalhe").classList.add("hide");' +
    '$("filialBox").classList.remove("hide");var box=$("listaFiliais");box.innerHTML="";$("filialErr").textContent="";' +
    'filiais.forEach(function(f){var b=document.createElement("button");b.type="button";b.className="juru-filial";' +
    'b.innerHTML=icone("building")+"<b></b><span></span><small></small>";' +
    'b.querySelector("b").textContent="Filial "+f.codigo;' +
    'b.querySelector("span").textContent=f.nome||"";' +
    'b.querySelector("small").textContent=((f.cidade||"")+(f.uf?"/"+f.uf:""))+((f.caixas||0)?" · "+f.caixas+" caixa(s)":"");' +
    'b.onclick=function(){escolherFilial(f.codigo);};box.appendChild(b);});pintar();}' +
    'function escolherFilial(cod){filial=String(cod||"");sessionStorage.setItem("setupFilial",filial);' +
    '$("filialBox").classList.add("hide");$("detalhe").classList.add("hide");$("painel").classList.remove("hide");' +
    '$("titCaixas").textContent="Caixas PCCAIXA · filial "+filial+" · "+nomeFilial(filial);' +
    'preencherSelect();return carregar();}' +
    'function carregarFiliais(){return api("GET","/setup/filiais").then(function(a){' +
    'filiais=a.filiais||[];if(filial){var ok=false,i;for(i=0;i<filiais.length;i++)if(String(filiais[i].codigo)===String(filial))ok=true;' +
    'if(ok)return escolherFilial(filial);}mostrarFiliais();});}' +
    'var caixaAtual=0;' +
    'function gerenciar(n){caixaAtual=n;$("detErr").textContent="";' +
    'return api("GET","/setup/caixa/"+n).then(function(c){' +
    '$("painel").classList.add("hide");$("detalhe").classList.remove("hide");' +
    '$("detTit").textContent=(c.nome||("Caixa "+c.numcx))+" · "+c.numcx;' +
    '$("detResumo").textContent="Filial "+(c.codfilial||"")+(c.filialNome?" · "+c.filialNome:"")+' +
    '" · POS "+(c.ativo?"ativo":(c.liberado?"liberado":"bloqueado"))+(c.serialVinculado?" · "+c.serialVinculado:"")+' +
    '(c.operador?" · operador "+c.operador:"");' +
    'var box=$("detCampos");box.innerHTML="";' +
    '(c.campos||[]).forEach(function(f){var d=document.createElement("div");d.className="juru-campo";' +
    'd.innerHTML="<b></b><span></span>";d.querySelector("b").textContent=f.nome;' +
    'd.querySelector("span").textContent=f.valor||"-";box.appendChild(d);});' +
    'var lib=$("btnDetLib");lib.innerHTML=icone(c.liberado?"lock":"lock-open")+"<span>"+(c.liberado?"Bloquear":"Liberar")+"</span>";' +
    'lib.onclick=function(){api("POST","/setup/caixas/"+c.numcx+(c.liberado?"/bloquear":"/liberar")).then(function(){return gerenciar(c.numcx);}).catch(function(e){$("detErr").textContent=e.message;});};' +
    '$("btnDetQr").onclick=function(){mostrarQr(c.numcx);};' +
    '$("btnDetDesv").disabled=!c.ativo;' +
    '$("btnDetDesv").onclick=function(){if(!confirm("Desvincular aparelho?"))return;' +
    'api("POST","/setup/caixas/"+c.numcx+"/desvincular").then(function(){return gerenciar(c.numcx);}).catch(function(e){$("detErr").textContent=e.message;});};' +
    'pintar();}).catch(function(e){$("detErr").textContent=e.message;});}' +
    'function carregar(){if(!filial){mostrarFiliais();return Promise.resolve();}' +
    'return api("GET","/setup/caixas?filial="+encodeURIComponent(filial)).then(function(a){' +
    'var tb=$("tb");tb.innerHTML="";$("listaErr").textContent="";' +
    'if(!(a.caixas||[]).length)$("listaErr").textContent="Nenhum caixa no PCCAIXA desta filial.";' +
    '(a.caixas||[]).forEach(function(c){var tr=document.createElement("tr");tr.style.cursor="pointer";' +
    'tr.onclick=function(ev){if(ev.target.closest("button"))return;gerenciar(c.numcx);};' +
    'cel(tr,"<b>"+c.numcx+"</b>","Caixa");cel(tr,c.nome||"","Nome");cel(tr,String(c.numcxfiscal),"Serie");' +
    'cel(tr,c.tipodocfiscal||"-","Documento");cel(tr,c.posicao||"-","Posicao");' +
    'cel(tr,c.operador||"-","Operador");cel(tr,badge(c),"POS");cel(tr,c.serialVinculado||"-","Aparelho");' +
    'var td=cel(tr,"","Acoes");td.className="acoes";' +
    'td.appendChild(btn("Gerenciar","btn-solid theme-primary btn-sm",function(){gerenciar(c.numcx);},false,"settings"));' +
    'td.appendChild(btn("QR","btn-outline theme-secondary btn-sm",function(){mostrarQr(c.numcx);},false,"qr-code"));' +
    'tb.appendChild(tr);});pintar();}).catch(function(e){$("listaErr").textContent=e.message||String(e);});}' +
    'function painel(on,nome){$("loginBox").classList.toggle("hide",on);' +
    'if(!on){$("painel").classList.add("hide");$("filialBox").classList.add("hide");$("detalhe").classList.add("hide");}' +
    '$("who").innerHTML=on?(icone("user")+"<span>"+(nome||"")+"</span>"):"";pintar();}' +
    'function sair(){tok="";filial="";sessionStorage.removeItem("setupTok");sessionStorage.removeItem("setupFilial");painel(false);}' +
    'function doLogin(ev){if(ev&&ev.preventDefault)ev.preventDefault();' +
    'var u=($("usuario").value||"").trim();var s=$("senha").value||"";' +
    'var err=$("loginErr");err.textContent="";var b=$("btnLogin");b.disabled=true;' +
    'api("POST","/setup/login",{usuario:u,senha:s}).then(function(j){' +
    'tok=j.token;sessionStorage.setItem("setupTok",tok);' +
    'painel(true,(j.nome||u)+" - mat. "+j.matricula);return carregarFiliais().catch(function(e){' +
    'mostrarFiliais();$("filialErr").textContent=e.message||String(e);});' +
    '}).catch(function(e){err.textContent=e.message||String(e);}).then(function(){b.disabled=false;});' +
    'return false;}' +
    '$("frmLogin").onsubmit=doLogin;$("btnLogin").onclick=doLogin;' +
    '$("senha").onkeydown=function(ev){if(ev.key==="Enter"||ev.keyCode===13){doLogin(ev);}};' +
    '$("usuario").onkeydown=function(ev){if(ev.key==="Enter"||ev.keyCode===13){doLogin(ev);}};' +
    '$("btnFechaModal").onclick=fecharModal;$("btnPrint").onclick=function(){window.print();};' +
    '$("btnSair").onclick=sair;$("btnSairFilial").onclick=sair;' +
    '$("btnTrocarFilial").onclick=function(){filial="";sessionStorage.removeItem("setupFilial");mostrarFiliais();};' +
    '$("selFilial").onchange=function(){escolherFilial($("selFilial").value);};' +
    '$("btnVoltarLista").onclick=function(){$("detalhe").classList.add("hide");$("painel").classList.remove("hide");carregar();};' +
    'pintar();' +
    'if(tok){painel(true,"Sessao");carregarFiliais().catch(function(e){' +
    'if(!tok)return;mostrarFiliais();$("filialErr").textContent=e.message||String(e);});}' +
    '})();' +
    '</script></body></html>';
end;

end.
