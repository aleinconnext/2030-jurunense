unit uApi.Setup;

(* QR de configuração do smart POS: um código por caixa do WinThor.

   O técnico abre GET /setup no navegador (PC da loja), imprime ou mostra o QR do caixa desejado.
   O POS lê o QR (câmera Getnet ou cola o texto no simulado), grava a URL da API e chama
   POST /dispositivo/registro com serial + dados do caixa. O servidor vincula o aparelho ao caixa
   (arquivo .vinculos.json) e devolve o token.

   Payload (texto do QR, sem JSON para caber melhor na bobina/câmera):
     PDV2030|1|<url>|<numcx>|<numcxfiscal>|<codfilial>|<chave>|<sig>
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
{ JSON do payload de um caixa (debug / app que preferir JSON). }
function JsonSetupCaixa(AConfig: TApiConfig; const ACaixa: TCaixaPOS): TJSONObject;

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

function TextoQrCaixa(AConfig: TApiConfig; const ACaixa: TCaixaPOS): string;
var
  Url, Chave, Sig: string;
begin
  Url := AConfig.UrlPublica;
  Chave := AConfig.ChaveRegistro;
  Sig := AssinarQr(AConfig, Url, ACaixa.NumCx, ACaixa.NumCxFiscal, ACaixa.CodFilial, Chave);
  Result := Format('PDV2030|1|%s|%d|%d|%s|%s|%s',
    [Url, ACaixa.NumCx, ACaixa.NumCxFiscal, ACaixa.CodFilial, Chave, Sig]);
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
    QR.Encoding := qrUTF8BOM;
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

function JsonSetupCaixa(AConfig: TApiConfig; const ACaixa: TCaixaPOS): TJSONObject;
var
  Url, Chave, Sig, Texto: string;
begin
  Url := AConfig.UrlPublica;
  Chave := AConfig.ChaveRegistro;
  Sig := AssinarQr(AConfig, Url, ACaixa.NumCx, ACaixa.NumCxFiscal, ACaixa.CodFilial, Chave);
  Texto := TextoQrCaixa(AConfig, ACaixa);
  Result := TJSONObject.Create;
  Result.AddPair('v', TJSONNumber.Create(1));
  Result.AddPair('url', Url);
  Result.AddPair('numcx', TJSONNumber.Create(ACaixa.NumCx));
  Result.AddPair('numcxfiscal', TJSONNumber.Create(ACaixa.NumCxFiscal));
  Result.AddPair('codfilial', ACaixa.CodFilial);
  Result.AddPair('chave', Chave);
  Result.AddPair('sig', Sig);
  Result.AddPair('texto', Texto);
  Result.AddPair('serialVinculado', AConfig.SerialDoCaixa(ACaixa.NumCx));
end;

function HtmlPaginaSetup(AConfig: TApiConfig): string;
var
  SB: TStringBuilder;
  Lista: TArray<TCaixaPOS>;
  Cx: TCaixaPOS;
  Texto, Svg, Serial: string;
begin
  Lista := AConfig.ListarCaixas;
  SB := TStringBuilder.Create;
  try
    SB.Append('<!DOCTYPE html><html lang="pt-BR"><head><meta charset="utf-8"/>');
    SB.Append('<meta name="viewport" content="width=device-width, initial-scale=1"/>');
    SB.Append('<title>PDV 2030 · QR de configuração dos caixas</title>');
    SB.Append('<style>');
    SB.Append('body{font-family:Arial,sans-serif;background:#0E32C8;color:#131D52;margin:0;padding:24px;}');
    SB.Append('h1,h2{color:#fff;margin:0 0 8px;}');
    SB.Append('p.lead{color:#dbe4ff;max-width:720px;}');
    SB.Append('.grid{display:flex;flex-wrap:wrap;gap:20px;margin-top:20px;}');
    SB.Append('.card{background:#fff;border-radius:12px;padding:16px 18px;width:280px;box-shadow:0 8px 24px rgba(0,0,0,.2);}');
    SB.Append('.card h2{color:#131D52;font-size:1.1rem;}');
    SB.Append('.card .meta{font-size:13px;color:#445;margin:6px 0 12px;word-break:break-all;}');
    SB.Append('.card svg{display:block;margin:0 auto;width:220px;height:220px;}');
    SB.Append('.ok{color:#0a7;font-weight:bold;} .livre{color:#888;}');
    SB.Append('@media print{body{background:#fff;color:#000;} h1,h2,p.lead{color:#000;} .card{box-shadow:none;border:1px solid #ccc;page-break-inside:avoid;}}');
    SB.Append('</style></head><body>');
    SB.Append('<h1>Configuração dos smart POS</h1>');
    SB.Append('<p class="lead">Mostre ou imprima o QR do caixa. No aparelho: Configurar → Ler QR. ');
    SB.Append('Servidor: <strong style="color:#fff">');
    SB.Append(EscHtml(AConfig.UrlPublica));
    SB.Append('</strong></p>');
    if Length(Lista) = 0 then
    begin
      SB.Append('<div class="card"><p>Nenhum caixa em <code>[Caixas]</code> nem em <code>[Terminais]</code> ');
      SB.Append('do PDV2030Api.ini.</p></div>');
    end
    else
    begin
      SB.Append('<div class="grid">');
      for Cx in Lista do
      begin
        Texto := TextoQrCaixa(AConfig, Cx);
        Svg := SvgQr(Texto);
        Serial := AConfig.SerialDoCaixa(Cx.NumCx);
        SB.Append('<div class="card">');
        SB.AppendFormat('<h2>Caixa %d · série %d · filial %s</h2>',
          [Cx.NumCx, Cx.NumCxFiscal, EscHtml(Cx.CodFilial)]);
        if Serial <> '' then
          SB.AppendFormat('<div class="meta ok">Vinculado: %s</div>', [EscHtml(Serial)])
        else
          SB.Append('<div class="meta livre">Aguardando aparelho</div>');
        SB.Append(Svg);
        SB.Append('<div class="meta">');
        SB.Append(EscHtml(Texto));
        SB.Append('</div></div>');
      end;
      SB.Append('</div>');
    end;
    SB.Append('</body></html>');
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

end.
