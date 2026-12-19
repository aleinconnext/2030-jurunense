unit uApi.Setup;

(* QR de configuração do smart POS: um código por caixa do WinThor.

   O técnico abre GET /setup no navegador (PC da loja), imprime ou mostra o QR do caixa desejado.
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
function JsonListaCaixas(AConfig: TApiConfig): TJSONArray;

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

function JsonListaCaixas(AConfig: TApiConfig): TJSONArray;
var
  Cx: TCaixaPOS;
begin
  Result := TJSONArray.Create;
  for Cx in AConfig.ListarCaixas do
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
    '<!DOCTYPE html><html lang="pt-BR"><head><meta charset="utf-8"/>' +
    '<meta name="viewport" content="width=device-width,initial-scale=1"/>' +
    '<title>PDV 2030 - Gestao de caixas POS</title><style>' +
    ':root{--azul:#0E32C8;--navy:#131D52;--verm:#FE3B1F;--fundo:#F4F6FB}' +
    '*{box-sizing:border-box}body{margin:0;font-family:Arial,sans-serif;background:var(--fundo);color:var(--navy)}' +
    'header{background:var(--azul);color:#fff;padding:16px 24px;display:flex;justify-content:space-between;align-items:center}' +
    'header h1{margin:0;font-size:1.25rem}header .sub{opacity:.85;font-size:13px}' +
    'main{max-width:1100px;margin:0 auto;padding:24px}' +
    '.card{background:#fff;border-radius:12px;padding:20px;box-shadow:0 4px 16px rgba(19,29,82,.08);margin-bottom:16px}' +
    'label{display:block;font-size:13px;margin:10px 0 4px}input{width:100%;padding:10px;border:1px solid #c5cae0;border-radius:8px;font-size:15px}' +
    'button{background:var(--azul);color:#fff;border:0;border-radius:8px;padding:10px 16px;font-weight:700;cursor:pointer;margin:4px 4px 4px 0}' +
    'button.sec{background:#e8ebf7;color:var(--navy)}button.danger{background:var(--verm)}button:disabled{opacity:.5}' +
    'table{width:100%;border-collapse:collapse;font-size:14px}th,td{padding:10px 8px;border-bottom:1px solid #e8ebf7;text-align:left;vertical-align:middle}' +
    '.badge{display:inline-block;padding:2px 8px;border-radius:99px;font-size:11px;font-weight:700}' +
    '.b-ok{background:#dcfce7;color:#166534}.b-lib{background:#dbeafe;color:#1e40af}.b-blk{background:#fee2e2;color:#991b1b}' +
    '.err{color:var(--verm);margin-top:8px;min-height:1.2em}.row{display:flex;gap:12px;flex-wrap:wrap}.row>div{flex:1;min-width:140px}' +
    '#modal{display:none;position:fixed;inset:0;background:rgba(0,0,0,.45);align-items:center;justify-content:center;z-index:9}' +
    '#modal.open{display:flex}#modal .box{background:#fff;border-radius:12px;padding:20px;max-width:420px;width:92%;text-align:center}' +
    '#modal svg{width:260px;height:260px;margin:12px auto;display:block}' +
    '.hide{display:none!important}#loginBox{max-width:380px;margin:48px auto;text-align:center}' +
    '#loginBox form,#loginBox label,#loginBox p,#loginBox .err{text-align:left}' +
    '#loginLogo{display:block;margin:4px auto 12px;height:96px;width:auto;border-radius:16px}' +
    '</style></head><body>' +
    '<header><div><h1>Gestao de caixas - smart POS</h1>' +
    '<div class="sub">Servidor ' + EscHtml(AConfig.UrlPublica) + ' - rotina WinThor 551</div></div>' +
    '<div id="who" class="sub"></div></header><main>' +
    '<div id="loginBox" class="card">' +
    '<img id="loginLogo" src="/setup/jota.png" alt="Jurunense"/>' +
    '<h2>Entrar com WinThor</h2>' +
    '<p style="color:#5A5F7A;font-size:14px">Usuario e senha do WinThor (USUARIOBD). Precisa de acesso a rotina 551 na 530.</p>' +
    '<form id="frmLogin" action="/setup" method="post" autocomplete="on" onsubmit="return false">' +
    '<label for="usuario">Usuario</label><input id="usuario" autocomplete="username" required/>' +
    '<label for="senha">Senha</label><input id="senha" type="password" autocomplete="current-password" required/>' +
    '<div style="margin-top:14px"><button type="button" id="btnLogin">Entrar</button></div>' +
    '<div class="err" id="loginErr"></div></form></div>' +
    '<div id="painel" class="hide">' +
    '<div class="card"><div style="display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:8px">' +
    '<h2 style="margin:0">Caixas POS</h2><div><button type="button" id="btnNovo">Novo caixa</button>' +
    '<button type="button" class="sec" id="btnSair">Sair</button></div></div>' +
    '<div id="formNovo" class="hide" style="margin-top:14px;border-top:1px solid #e8ebf7;padding-top:12px">' +
    '<div class="row"><div><label>NUMCAIXA</label><input id="nNum" type="number"/></div>' +
    '<div><label>Serie NFC-e</label><input id="nSerie" type="number"/></div>' +
    '<div><label>Filial</label><input id="nFilial" value="8"/></div>' +
    '<div><label>Nome</label><input id="nNome" placeholder="Ex.: POS balcao 1"/></div></div>' +
    '<label><input id="nLib" type="checkbox" checked/> Liberado para ativar no POS</label>' +
    '<div style="margin-top:8px"><button type="button" id="btnSalvarNovo">Cadastrar</button>' +
    '<button type="button" class="sec" id="btnCancelNovo">Cancelar</button></div>' +
    '<div class="err" id="novoErr"></div></div>' +
    '<div style="overflow:auto;margin-top:12px"><table><thead><tr>' +
    '<th>Caixa</th><th>Serie</th><th>Filial</th><th>Nome</th><th>Status</th><th>Aparelho</th><th></th>' +
    '</tr></thead><tbody id="tb"></tbody></table></div><div class="err" id="listaErr"></div></div></div>' +
    '</main><div id="modal"><div class="box"><h3 id="mTit"></h3><div id="mSvg"></div>' +
    '<p id="mTxt" style="font-size:11px;word-break:break-all;color:#5A5F7A"></p>' +
    '<p style="font-size:13px">No POS: Configurar - Ler QR. O aparelho conecta sozinho com a assinatura.</p>' +
    '<button type="button" class="sec" id="btnFechaModal">Fechar</button> ' +
    '<button type="button" id="btnPrint">Imprimir</button></div></div>' +
    '<script>' +
    '(function(){' +
    'if(location.search){history.replaceState(null,"","/setup");}' +
    'var U=' + UrlJs + ';' +
    'var tok=sessionStorage.getItem("setupTok")||"";' +
    'function $(id){return document.getElementById(id);}' +
    'function api(m,p,b){var o={method:m,headers:{Accept:"application/json"}};' +
    'if(tok)o.headers.Authorization="Bearer "+tok;' +
    'if(b!==undefined){o.headers["Content-Type"]="application/json; charset=utf-8";o.body=JSON.stringify(b);}' +
    'return fetch(p,o).then(function(r){return r.json().catch(function(){return {};}).then(function(j){' +
    'if(!r.ok)throw new Error(j.erro||("HTTP "+r.status));return j;});});}' +
    'function badge(c){if(c.ativo)return ''<span class="badge b-ok">Ativo</span>'';' +
    'if(c.liberado)return ''<span class="badge b-lib">Liberado</span>'';' +
    'return ''<span class="badge b-blk">Bloqueado</span>'';}' +
    'function fecharModal(){$("modal").className="";}' +
    'function mostrarQr(n){api("GET","/setup/caixa/"+n).then(function(c){' +
    '$("mTit").textContent=(c.nome||"")+" - caixa "+c.numcx;' +
    '$("mSvg").innerHTML=c.svg||"";$("mTxt").textContent=c.texto||"";' +
    '$("modal").className="open";}).catch(function(e){alert(e.message);});}' +
    'function cel(tr,html){var td=document.createElement("td");td.innerHTML=html;tr.appendChild(td);return td;}' +
    'function btn(txt,cls,fn,dis){var b=document.createElement("button");b.type="button";b.textContent=txt;' +
    'if(cls)b.className=cls;b.disabled=!!dis;b.onclick=fn;return b;}' +
    'function carregar(){return api("GET","/setup/caixas").then(function(a){' +
    'var tb=$("tb");tb.innerHTML="";$("listaErr").textContent="";' +
    '(a.caixas||[]).forEach(function(c){var tr=document.createElement("tr");' +
    'cel(tr,"<b>"+c.numcx+"</b>");cel(tr,String(c.numcxfiscal));cel(tr,c.codfilial||"");' +
    'cel(tr,c.nome||"");cel(tr,badge(c));cel(tr,c.serialVinculado||"-");' +
    'var td=cel(tr,"");' +
    'td.appendChild(btn("QR","",function(){mostrarQr(c.numcx);}));' +
    'td.appendChild(btn(c.liberado?"Bloquear":"Liberar","sec",function(){' +
    'api("POST","/setup/caixas/"+c.numcx+(c.liberado?"/bloquear":"/liberar")).then(carregar).catch(function(e){alert(e.message);});}));' +
    'td.appendChild(btn("Desvincular","sec",function(){' +
    'if(!confirm("Desvincular aparelho?"))return;' +
    'api("POST","/setup/caixas/"+c.numcx+"/desvincular").then(carregar).catch(function(e){alert(e.message);});},!c.ativo));' +
    'td.appendChild(btn("Editar","sec",function(){' +
    'var nome=prompt("Nome",c.nome||"");if(nome===null)return;' +
    'var serie=prompt("Serie NFC-e",String(c.numcxfiscal));if(serie===null)return;' +
    'var fil=prompt("Filial",c.codfilial||"");if(fil===null)return;' +
    'api("PUT","/setup/caixas/"+c.numcx,{nome:nome,numcxfiscal:+serie,codfilial:fil}).then(carregar).catch(function(e){alert(e.message);});}));' +
    'td.appendChild(btn("Excluir","danger",function(){' +
    'if(!confirm("Excluir caixa "+c.numcx+"?"))return;' +
    'api("DELETE","/setup/caixas/"+c.numcx).then(carregar).catch(function(e){alert(e.message);});},c.ativo));' +
    'tb.appendChild(tr);});});}' +
    'function painel(on,nome){$("loginBox").classList.toggle("hide",on);$("painel").classList.toggle("hide",!on);' +
    '$("who").textContent=on?(nome||""):"";}' +
    'function doLogin(ev){if(ev&&ev.preventDefault)ev.preventDefault();' +
    'var u=($("usuario").value||"").trim();var s=$("senha").value||"";' +
    'var err=$("loginErr");err.textContent="";var b=$("btnLogin");b.disabled=true;' +
    'api("POST","/setup/login",{usuario:u,senha:s}).then(function(j){' +
    'tok=j.token;sessionStorage.setItem("setupTok",tok);' +
    'painel(true,(j.nome||u)+" - mat. "+j.matricula);return carregar();' +
    '}).catch(function(e){err.textContent=e.message||String(e);}).then(function(){b.disabled=false;});' +
    'return false;}' +
    '$("frmLogin").onsubmit=doLogin;$("btnLogin").onclick=doLogin;' +
    '$("senha").onkeydown=function(ev){if(ev.key==="Enter"||ev.keyCode===13){doLogin(ev);}};' +
    '$("usuario").onkeydown=function(ev){if(ev.key==="Enter"||ev.keyCode===13){doLogin(ev);}};' +
    '$("btnFechaModal").onclick=fecharModal;$("btnPrint").onclick=function(){window.print();};' +
    '$("btnSair").onclick=function(){tok="";sessionStorage.removeItem("setupTok");painel(false);};' +
    '$("btnNovo").onclick=function(){$("formNovo").classList.remove("hide");};' +
    '$("btnCancelNovo").onclick=function(){$("formNovo").classList.add("hide");};' +
    '$("btnSalvarNovo").onclick=function(){$("novoErr").textContent="";' +
    'api("POST","/setup/caixas",{numcx:+$("nNum").value,numcxfiscal:+$("nSerie").value,' +
    'codfilial:$("nFilial").value,nome:$("nNome").value,liberado:$("nLib").checked})' +
    '.then(function(){$("formNovo").classList.add("hide");return carregar();})' +
    '.catch(function(e){$("novoErr").textContent=e.message;});};' +
    'if(tok){painel(true,"Sessao");carregar().catch(function(){tok="";sessionStorage.removeItem("setupTok");painel(false);});}' +
    '})();' +
    '</script></body></html>';
end;

end.
