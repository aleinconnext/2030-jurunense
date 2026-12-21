unit uApi.Rotas;

(* Rotas REST do servidor da loja para os smart POS (Horse).

   O servidor não tem banco nem sessão. Cada POS é um caixa completo com o próprio SQLite (venda,
   numeração da NFC-e, login do operador, sangria e suprimento) e usa o servidor só como ponte:
     - WinThor (Oracle): carga, envio das vendas e dos movimentos, venda assistida;
     - SEFAZ (ACBr, certificado A1 da rotina 535): autorizar, consultar e cancelar a NFC-e que o POS
       montou e assinou;
     - Payment Hub: PIX, cartão e outras carteiras digitais.
   Cada requisição pega uma vaga do pool (uma conexão Oracle e um banco de passagem em memória) e devolve
   no fim, então vários POS são atendidos ao mesmo tempo sem disputar estado no servidor.

   Autenticação: POST /dispositivo/registro devolve um token assinado (HMAC). O aparelho pode já estar
   em [Terminais] ou chegar pelo QR de /setup (vincula serial→caixa). Demais rotas, menos /status e
   /setup*, exigem Authorization: Bearer <token>.

   Erros: 401 token inválido, 403 aparelho não cadastrado, 409 estado, 422 regra de negócio (mensagem do
   PDV), 503 WinThor/servidor ocupado, 500 inesperado. Corpo de erro: {"erro": "mensagem"} *)

interface

procedure RegistrarRotas;
function PortaServidor: Integer;

implementation

uses
  Winapi.ActiveX, System.SysUtils, System.Classes, System.JSON, System.DateUtils, System.StrUtils,
  Horse,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  uPDV.Tipos, uPDV.Venda, uPDV.Config,
  uPDV.Repo.PedidoVA, uPDV.Repo.Operador,
  uPDV.Servico.VendaAssistida, uPDV.Servico.PaymentHub,
  uApi.Config, uApi.Json, uApi.Seguranca, uApi.Passagem, uApi.Carga, uApi.Eventos, uApi.Contingencia,
  uApi.Danfe, uApi.Setup, uApi.SetupAuth, uApi.CaixasWinThor, uApi.WebSocket;

type
  TAcaoCaixa = reference to function(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;

{ ---------- HTTP ---------- }

function Corpo(Req: THorseRequest): TJSONObject;
var
  V: TJSONValue;
begin
  Result := nil;
  if Trim(Req.Body) <> '' then
  begin
    V := TJSONObject.ParseJSONValue(Req.Body);
    if V is TJSONObject then
      Result := TJSONObject(V)
    else
      V.Free;
  end;
  if Result = nil then
    Result := TJSONObject.Create;
end;

procedure Responder(Res: THorseResponse; AStatus: Integer; AConteudo: TJSONValue);
begin
  Res.ContentType('application/json; charset=utf-8');
  Res.Send(AConteudo.ToJSON).Status(AStatus);
  AConteudo.Free;
end;

function TokenDaRequisicao(Req: THorseRequest): string;
begin
  Result := Trim(Req.Headers['Authorization']);
  if SameText(Copy(Result, 1, 7), 'Bearer ') then
    Result := Trim(Copy(Result, 8, MaxInt));
end;

function CaixaDaRequisicao(Req: THorseRequest): TCaixaPOS;
var
  Serial: string;
begin
  Serial := ValidarToken(TokenDaRequisicao(Req), ConfigApi.Segredo);
  if Serial = '' then
    raise EErroApi.Create(401, 'Aparelho sem registro válido. Registre o POS de novo na tela de configuração.');
  if not ConfigApi.CaixaDoTerminal(Serial, Result) then
    raise EErroApi.Create(403, Format('O aparelho %s saiu do [Terminais] do PDV2030.ini.', [Serial]));
end;

{ Roda AAcao numa vaga do pool, para o caixa do token. }
procedure Executar(Req: THorseRequest; Res: THorseResponse; AAcao: TAcaoCaixa);
var
  B: TJSONObject;
  R: TJSONValue;
  Caixa: TCaixaPOS;
begin
  B := nil;
  R := nil;
  { ACBr (SEFAZ) usa COM; cada requisição do Horse roda numa thread própria. }
  CoInitialize(nil);
  try
    try
      Caixa := CaixaDaRequisicao(Req);
      B := Corpo(Req);
      UsarPassagem(Caixa,
        procedure(P: TPassagem)
        begin
          R := AAcao(P, B, Req);
        end);
      if R = nil then
        R := TJSONObject.Create;
      Responder(Res, 200, R);
    except
      on E: EErroApi do
        Responder(Res, E.Status, Erro(E.Message));
      on E: EPDVErro do
        Responder(Res, 422, Erro(E.Message));
      on E: Exception do
        Responder(Res, 500, Erro(E.ClassName + ': ' + E.Message));
    end;
  finally
    B.Free;
    CoUninitialize;
  end;
end;

function Contexto(P: TPassagem; ACodFunc: Integer): TContextoPDV;
var
  Op: TOperador;
begin
  Op := Default(TOperador);
  Op.CodFunc := ACodFunc;
  Result := P.Contexto(Op);
end;

{ ---------- sem token ---------- }

procedure RotaStatus(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  O: TJSONObject;
begin
  O := TJSONObject.Create;
  O.AddPair('servico', 'PDV2030 API smart POS');
  O.AddPair('arquitetura', 'ponte (sem banco no servidor)');
  O.AddPair('horario', DataTexto(Now));
  O.AddPair('versaoRotina', ConfigPDV.VersaoRotina);
  O.AddPair('urlPublica', ConfigApi.UrlPublica);
  O.AddPair('websocket', '/ws');
  Responder(Res, 200, O);
end;

{ Registra o POS: serial já em [Terminais]/vinculos, ou QR (numcx + sig) que vincula o aparelho ao caixa. }
procedure RotaRegistro(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  B, O, CxJson: TJSONObject;
  Caixa, Slot: TCaixaPOS;
  Serial, Chave, Sig, Url: string;
  NumCx, NumCxFiscal: Integer;
  CodFilial: string;
begin
  B := Corpo(Req);
  try
    try
      Serial := UpperCase(Trim(LerStr(B, 'serial')));
      if Serial = '' then
        raise EErroApi.Create(422, 'Informe o número de série do aparelho.');
      Chave := LerStr(B, 'chave');
      NumCx := LerInt(B, 'numcx');
      NumCxFiscal := LerInt(B, 'numcxfiscal');
      CodFilial := Trim(LerStr(B, 'codfilial'));
      Sig := Trim(LerStr(B, 'sig'));
      Url := Trim(LerStr(B, 'url'));
      { Connection string do QR: o POS pode mandar o texto lido em "conexao". }
      if Trim(LerStr(B, 'conexao')) <> '' then
      begin
        if not InterpretarQr(LerStr(B, 'conexao'), Url, NumCx, NumCxFiscal, CodFilial, Chave, Sig) then
          raise EErroApi.Create(422, 'Connection string do QR inválida. Gere de novo em /setup.');
      end;
      if (ConfigApi.ChaveRegistro <> '') and (Chave <> ConfigApi.ChaveRegistro) then
        raise EErroApi.Create(403, 'Chave de registro inválida.');

      if NumCx > 0 then
      begin
        { Provisionamento pelo QR: confere assinatura e encaixa o serial no caixa. }
        if Url = '' then
          Url := ConfigApi.UrlPublica;
        if not CaixaPCCAIXA(ConfigPDV, ConfigApi, NumCx, Slot) then
          raise EErroApi.Create(403, Format('Caixa %d não está cadastrado no PCCAIXA do WinThor.', [NumCx]));
        ConfigApi.GarantirCaixa(Slot);
        ConfigApi.CaixaPorNum(NumCx, Slot);
        if NumCxFiscal <= 0 then
          NumCxFiscal := Slot.NumCxFiscal;
        if CodFilial = '' then
          CodFilial := Slot.CodFilial;
        if (NumCxFiscal <> Slot.NumCxFiscal) or not SameText(CodFilial, Slot.CodFilial) then
          raise EErroApi.Create(403, 'Dados do caixa no QR não conferem com o servidor.');
        if not AssinaturaQrValida(ConfigApi, Url, NumCx, NumCxFiscal, CodFilial, Chave, Sig) then
          raise EErroApi.Create(403, 'QR de configuração inválido ou adulterado. Gere de novo em /setup.');
        Caixa := Slot;
        Caixa.Serial := Serial;
        Caixa.NumCx := NumCx;
        Caixa.NumCxFiscal := NumCxFiscal;
        Caixa.CodFilial := CodFilial;
        try
          ConfigApi.VincularTerminal(Serial, Caixa);
        except
          on E: Exception do
            raise EErroApi.Create(409, E.Message);
        end;
      end
      else if not ConfigApi.CaixaDoTerminal(Serial, Caixa) then
        raise EErroApi.Create(403,
          Format('Aparelho %s não cadastrado. Leia o QR em Configurar ou cadastre o serial em [Terminais].',
            [Serial]));

      O := TJSONObject.Create;
      O.AddPair('token', GerarToken(Serial, ConfigApi.Segredo));
      CxJson := TJSONObject.Create;
      CxJson.AddPair('serial', Serial);
      CxJson.AddPair('numcx', TJSONNumber.Create(Caixa.NumCx));
      CxJson.AddPair('numcxfiscal', TJSONNumber.Create(Caixa.NumCxFiscal));
      CxJson.AddPair('codfilial', Caixa.CodFilial);
      O.AddPair('caixa', CxJson);
      Responder(Res, 200, O);
    except
      on E: EErroApi do
        Responder(Res, E.Status, Erro(E.Message));
      on E: Exception do
        Responder(Res, 500, Erro(E.ClassName + ': ' + E.Message));
    end;
  finally
    B.Free;
  end;
end;

function ExigirSetup(Req: THorseRequest): Integer;
begin
  Result := MatriculaDoTokenSetup(TokenDaRequisicao(Req), ConfigApi.Segredo);
  if Result <= 0 then
    raise EErroApi.Create(401, 'Faca login no /setup com usuario WinThor (rotina 551).');
end;

procedure RotaSetupHtml(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Arq: string;
begin
  { Nunca aceitar usuario/senha na query: redireciona para /setup limpo. }
  if (Req.Query.ContainsKey('senha')) or (Req.Query.ContainsKey('password')) or
     (Req.Query.ContainsKey('usuario')) then
  begin
    Res.AddHeader('Cache-Control', 'no-store');
    Res.AddHeader('Location', '/setup');
    Res.Send('').Status(303);
    Exit;
  end;
  Res.AddHeader('Cache-Control', 'no-store');
  Res.AddHeader('Referrer-Policy', 'no-referrer');
  Arq := ExtractFilePath(ParamStr(0)) + 'www\index.html';
  if FileExists(Arq) then
  begin
    Res.SendFile(Arq, 'text/html; charset=utf-8').Status(200);
    Exit;
  end;
  Res.ContentType('text/html; charset=utf-8');
  Res.Send(HtmlPaginaSetup(ConfigApi)).Status(200);
end;

procedure EnviarPngSetup(Res: THorseResponse; const ANome: string);
var
  Arq: string;
begin
  Arq := ExtractFilePath(ParamStr(0)) + ANome;
  if not FileExists(Arq) then
  begin
    Res.Send('').Status(404);
    Exit;
  end;
  Res.SendFile(Arq, 'image/png').Status(200);
end;

procedure RotaSetupJota(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  EnviarPngSetup(Res, 'jota.png');
end;

procedure RotaSetupLogo(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  EnviarPngSetup(Res, 'logo.png');
end;

procedure EnviarArquivoSetup(Res: THorseResponse; const ANome, ATipo: string);
var
  Arq: string;
begin
  Arq := ExtractFilePath(ParamStr(0)) + 'www\' + ANome;
  if not FileExists(Arq) then
  begin
    Res.Send('').Status(404);
    Exit;
  end;
  Res.AddHeader('Cache-Control', 'no-cache');
  Res.SendFile(Arq, ATipo).Status(200);
end;

procedure RotaSetupBootstrap(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  EnviarArquivoSetup(Res, 'bootstrap.min.css', 'text/css; charset=utf-8');
end;

procedure RotaSetupTema(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  EnviarArquivoSetup(Res, 'tema.css', 'text/css; charset=utf-8');
end;

procedure RotaSetupLucide(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  EnviarArquivoSetup(Res, 'lucide.min.js', 'application/javascript; charset=utf-8');
end;

function NomeArquivoSetupOk(const ANome: string): Boolean;
var
  I: Integer;
  C: Char;
begin
  Result := ANome <> '';
  if not Result then
    Exit;
  for I := 1 to Length(ANome) do
  begin
    C := ANome[I];
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '.', '_', '-']) then
      Exit(False);
  end;
end;

function TipoMimeSetup(const ANome: string): string;
var
  Ext: string;
begin
  Ext := LowerCase(ExtractFileExt(ANome));
  if Ext = '.js' then
    Result := 'application/javascript; charset=utf-8'
  else if Ext = '.css' then
    Result := 'text/css; charset=utf-8'
  else if Ext = '.svg' then
    Result := 'image/svg+xml'
  else if Ext = '.png' then
    Result := 'image/png'
  else if Ext = '.woff2' then
    Result := 'font/woff2'
  else if Ext = '.woff' then
    Result := 'font/woff'
  else if Ext = '.map' then
    Result := 'application/json'
  else
    Result := 'application/octet-stream';
end;

procedure RotaSetupAsset(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Nome, Arq: string;
begin
  Nome := Req.Params['arquivo'];
  if not NomeArquivoSetupOk(Nome) then
  begin
    Res.Send('').Status(404);
    Exit;
  end;
  Arq := ExtractFilePath(ParamStr(0)) + 'www\assets\' + Nome;
  if not FileExists(Arq) then
  begin
    Res.Send('').Status(404);
    Exit;
  end;
  Res.AddHeader('Cache-Control', 'no-cache');
  Res.SendFile(Arq, TipoMimeSetup(Nome)).Status(200);
end;

procedure RotaSetupFavicon(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  EnviarArquivoSetup(Res, 'favicon.svg', 'image/svg+xml');
end;

procedure RotaSetupLogin(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  B: TJSONObject;
  Sessao: TSessaoSetup;
begin
  B := Corpo(Req);
  try
    try
      Sessao := LoginSetupWinThor(ConfigPDV, ConfigApi, LerStr(B, 'usuario'), LerStr(B, 'senha'));
      Responder(Res, 200, JsonSessaoSetup(Sessao));
    except
      on E: EErroApi do
        Responder(Res, E.Status, Erro(E.Message));
      on E: Exception do
        Responder(Res, 403, Erro(E.Message));
    end;
  finally
    B.Free;
  end;
end;

procedure RotaSetupFiliais(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  try
    ExigirSetup(Req);
    Responder(Res, 200, JsonFiliaisSetup(ConfigPDV));
  except
    on E: EErroApi do
      Responder(Res, E.Status, Erro(E.Message));
    on E: Exception do
      Responder(Res, 503, Erro(E.Message));
  end;
end;

procedure RotaSetupFilial535(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Cod: string;
  O: TJSONObject;
begin
  try
    ExigirSetup(Req);
    Cod := Trim(Req.Params['codigo']);
    if Cod = '' then
      raise EErroApi.Create(422, 'Escolha a filial para ver a rotina 535.');
    if not FilialPermitidaSetup(ConfigPDV, ConfigApi, Cod) then
      raise EErroApi.Create(404, 'Filial não encontrada no WinThor.');
    O := JsonConfig535Filial(ConfigPDV, Cod);
    if O = nil then
      raise EErroApi.Create(404, 'Filial não encontrada no WinThor.');
    Responder(Res, 200, O);
  except
    on E: EErroApi do
      Responder(Res, E.Status, Erro(E.Message));
    on E: Exception do
      Responder(Res, 503, Erro(E.Message));
  end;
end;

procedure RotaSetupListar(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  O: TJSONObject;
  Filial: string;
begin
  try
    ExigirSetup(Req);
    Filial := '';
    if Req.Query.ContainsKey('filial') then
      Filial := Trim(Req.Query['filial']);
    if Filial = '' then
      raise EErroApi.Create(422, 'Escolha a filial para listar os caixas.');
    O := TJSONObject.Create;
    O.AddPair('urlPublica', ConfigApi.UrlPublica);
    O.AddPair('codfilial', Filial);
    O.AddPair('caixas', JsonListaCaixasWinThor(ConfigPDV, ConfigApi, Filial));
    Responder(Res, 200, O);
  except
    on E: EErroApi do
      Responder(Res, E.Status, Erro(E.Message));
    on E: Exception do
      Responder(Res, 503, Erro(E.Message));
  end;
end;

procedure RotaSetupCaixaJson(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  NumCx: Integer;
  ODet: TJSONObject;
begin
  try
    ExigirSetup(Req);
    NumCx := StrToIntDef(Req.Params['numcx'], 0);
    ODet := JsonDetalheCaixaWinThor(ConfigPDV, ConfigApi, NumCx);
    if ODet = nil then
      raise EErroApi.Create(404, Format('Caixa %d não está no PCCAIXA do WinThor.', [NumCx]));
    Responder(Res, 200, ODet);
  except
    on E: EErroApi do
      Responder(Res, E.Status, Erro(E.Message));
    on E: Exception do
      Responder(Res, 503, Erro(E.Message));
  end;
end;

procedure RotaSetupCriar(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  try
    ExigirSetup(Req);
    raise EErroApi.Create(422, 'O caixa é cadastrado no WinThor (PCCAIXA). Este painel só gerencia o POS.');
  except
    on E: EErroApi do
      Responder(Res, E.Status, Erro(E.Message));
    on E: Exception do
      Responder(Res, 422, Erro(E.Message));
  end;
end;

procedure RotaSetupAlterar(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  B: TJSONObject;
  NumCx: Integer;
  Campos: TJSONArray;
  ODet: TJSONObject;
  Cx: TCaixaPOS;
begin
  B := Corpo(Req);
  try
    try
      ExigirSetup(Req);
      NumCx := StrToIntDef(Req.Params['numcx'], 0);
      Campos := nil;
      if B.GetValue('campos') is TJSONArray then
        Campos := TJSONArray(B.GetValue('campos'));
      GravarCaixaPCCAIXA(ConfigPDV, NumCx, Campos);
      if CaixaPCCAIXA(ConfigPDV, ConfigApi, NumCx, Cx) then
        ConfigApi.GarantirCaixa(Cx);
      ODet := JsonDetalheCaixaWinThor(ConfigPDV, ConfigApi, NumCx);
      if ODet = nil then
        raise EErroApi.Create(404, Format('Caixa %d não está no PCCAIXA do WinThor.', [NumCx]));
      Responder(Res, 200, ODet);
    except
      on E: EErroApi do
        Responder(Res, E.Status, Erro(E.Message));
      on E: Exception do
        Responder(Res, 422, Erro(E.Message));
    end;
  finally
    B.Free;
  end;
end;

procedure GarantirCaixaSetup(ANumCx: Integer);
var
  Cx: TCaixaPOS;
begin
  if not CaixaPCCAIXA(ConfigPDV, ConfigApi, ANumCx, Cx) then
    raise EErroApi.Create(404, Format('Caixa %d não está no PCCAIXA do WinThor.', [ANumCx]));
  ConfigApi.GarantirCaixa(Cx);
end;

procedure RotaSetupLiberar(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  NumCx: Integer;
  ODet: TJSONObject;
begin
  try
    ExigirSetup(Req);
    NumCx := StrToIntDef(Req.Params['numcx'], 0);
    GarantirCaixaSetup(NumCx);
    ConfigApi.DefinirLiberado(NumCx, True);
    ODet := JsonDetalheCaixaWinThor(ConfigPDV, ConfigApi, NumCx);
    Responder(Res, 200, ODet);
  except
    on E: EErroApi do
      Responder(Res, E.Status, Erro(E.Message));
    on E: Exception do
      Responder(Res, 422, Erro(E.Message));
  end;
end;

procedure RotaSetupBloquear(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  NumCx: Integer;
  ODet: TJSONObject;
begin
  try
    ExigirSetup(Req);
    NumCx := StrToIntDef(Req.Params['numcx'], 0);
    GarantirCaixaSetup(NumCx);
    ConfigApi.DefinirLiberado(NumCx, False);
    ODet := JsonDetalheCaixaWinThor(ConfigPDV, ConfigApi, NumCx);
    Responder(Res, 200, ODet);
  except
    on E: EErroApi do
      Responder(Res, E.Status, Erro(E.Message));
    on E: Exception do
      Responder(Res, 422, Erro(E.Message));
  end;
end;

procedure RotaSetupDesvincular(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  NumCx: Integer;
  ODet: TJSONObject;
begin
  try
    ExigirSetup(Req);
    NumCx := StrToIntDef(Req.Params['numcx'], 0);
    GarantirCaixaSetup(NumCx);
    ConfigApi.DesvincularCaixa(NumCx);
    ODet := JsonDetalheCaixaWinThor(ConfigPDV, ConfigApi, NumCx);
    Responder(Res, 200, ODet);
  except
    on E: EErroApi do
      Responder(Res, E.Status, Erro(E.Message));
    on E: Exception do
      Responder(Res, 422, Erro(E.Message));
  end;
end;

procedure RotaSetupExcluir(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  try
    ExigirSetup(Req);
    raise EErroApi.Create(422, 'O caixa é do WinThor (PCCAIXA) e não se exclui neste painel.');
  except
    on E: EErroApi do
      Responder(Res, E.Status, Erro(E.Message));
    on E: Exception do
      Responder(Res, 422, Erro(E.Message));
  end;
end;

{ ---------- contexto do caixa ---------- }

function ProximaNotaWinThor(P: TPassagem): Integer;
var
  Q: TFDQuery;
begin
  { Só uma sugestão para o POS novo (ou reinstalado): o maior número desta série no WinThor + 1. }
  Q := P.Conexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := 'SELECT NVL(MAX(NUMNOTA), 0) + 1 FROM PCNFSAID WHERE CODFILIAL = :F AND SERIE = :S';
    Q.ParamByName('F').AsString := P.Caixa.CodFilial;
    Q.ParamByName('S').AsString := IntToStr(P.Caixa.NumCxFiscal);
    Q.Open;
    Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

function RegiaoDoCaixa(P: TPassagem; const AParametros: TParametrosPDV): Integer;
var
  Q: TFDQuery;
begin
  Q := P.Conexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT NUMREGIAOTRIBUTACAO FROM PARAMETRO';
    Q.Open;
    Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
  if Result > 0 then
    Exit;
  Q := P.Conexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := 'SELECT NUMREGIAO FROM PCFILIAL WHERE CODIGO = :C';
    Q.ParamByName('C').AsString := P.Caixa.CodFilial;
    Q.Open;
    Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

{ Tudo que o POS precisa para ser o caixa: o PARAMETRO dele (sem o certificado e sem as colunas que
  são do POS), os dados fiscais e o certificado A1 da 535, as formas de pagamento, a estrutura das
  tabelas de movimento e a sugestão do próximo número de nota. }
function AcaoContexto(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
var
  Ctx: TContextoPDV;
  O, Cx, Cob, Par: TJSONObject;
  Forma: string;
  Tira: TArray<string>;
begin
  P.GarantirOracle;
  P.PrepararParametro(nil);
  Ctx := Contexto(P, 0);
  O := ContextoFiscalJson(ConfigPDV, Ctx);
  try
    Par := P.LinhaParametro;
    Tira := TArray<string>.Create('CERTIFICADOA1', 'SENHACERTIFICADO', 'PROXNUMAUX', 'PROXNUMCOO',
      'ULTIMAATUCLI', 'ULTIMAATUPROD', 'ULTIMAATUPRECO', 'DATAHORAULTIMACARGA', 'CODFUNC', 'DTINICIO', 'DTFIM');
    for Forma in Tira do
      Par.RemovePair(Forma).Free;
    O.AddPair('parametro', Par);

    Cx := TJSONObject.Create;
    Cx.AddPair('serial', P.Caixa.Serial);
    Cx.AddPair('codfilial', P.Caixa.CodFilial);
    Cx.AddPair('numcx', TJSONNumber.Create(P.Caixa.NumCx));
    Cx.AddPair('numcxfiscal', TJSONNumber.Create(P.Caixa.NumCxFiscal));
    Cx.AddPair('numregiao', TJSONNumber.Create(RegiaoDoCaixa(P, Ctx.Parametros)));
    Cx.AddPair('consumidorFinal', TJSONNumber.Create(Ctx.Parametros.ConsumidorFinal));
    Cx.AddPair('codVendedor', TJSONNumber.Create(Ctx.Parametros.CodVendedor));
    Cx.AddPair('codContCli', TJSONNumber.Create(Ctx.Parametros.CodContCli));
    Cx.AddPair('cancelarItem', Ctx.Parametros.CancelarItem);
    Cx.AddPair('cancelarVenda', Ctx.Parametros.CancelarVenda);
    Cx.AddPair('senhaSemValidacao', TJSONBool.Create(ConfigPDV.ModoSenha = msSemValidacao));
    Cx.AddPair('pixHabilitado', TJSONBool.Create(TServicoPaymentHub.HubPronto(Ctx.Parametros)));
    Cx.AddPair('proxNumNotaSugerido', TJSONNumber.Create(ProximaNotaWinThor(P)));
    Cx.AddPair('versaoRotina', ConfigPDV.VersaoRotina);
    O.AddPair('caixa', Cx);

    Cob := TJSONObject.Create;
    for Forma in TArray<string>.Create('dinheiro', 'credito', 'debito', 'voucher', 'pix') do
      Cob.AddPair(Forma, ConfigApi.CodCobDaForma(Forma));
    O.AddPair('cobrancas', Cob);
    O.AddPair('estrutura', EstruturaPassagem);
    O.AddPair('horaServidor', FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now));
  except
    O.Free;
    raise;
  end;
  Result := O;
end;

{ ---------- carga ---------- }

function AcaoCargaPlano(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
begin
  Result := PlanoCarga(P, B);
end;

function AcaoCargaPagina(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
begin
  Result := PaginaCarga(P, B);
end;

function AcaoCargaConfirmar(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
begin
  Result := ConfirmarCarga(P, B);
end;

{ ---------- NFC-e (o POS monta e assina; o servidor só fala com a SEFAZ) ---------- }

function ContextoFiscal(P: TPassagem; B: TJSONObject): TContextoPDV;
begin
  P.PrepararParametro(LerObj(B, 'parametro'));
  Result := Contexto(P, LerInt(B, 'codFunc'));
end;

function AcaoAutorizar(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
var
  Ret: TRetornoSefaz;
begin
  if LerStr(B, 'xml') = '' then
    raise EErroApi.Create(422, 'Mande o XML assinado da NFC-e.');
  Ret := TransmitirXml(ConfigPDV, ContextoFiscal(P, B), LerStr(B, 'xml'));
  Result := Ret.ToJSON;
end;

function AcaoConsultar(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
begin
  Result := ConsultarChave(ConfigPDV, ContextoFiscal(P, B), LerStr(B, 'chave')).ToJSON;
end;

function AcaoCancelar(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
begin
  Result := CancelarChave(ConfigPDV, ContextoFiscal(P, B), LerStr(B, 'chave'), LerStr(B, 'protocolo'),
    LerStr(B, 'justificativa')).ToJSON;
end;

{ ---------- eventos do POS → WinThor ---------- }

{ A fila vem em ordem; cada evento usa uma vaga nova (banco de passagem limpo). Para no primeiro que
  falhar, para o POS não pular a ordem (numeração de notas, sangria antes do fechamento...). }
procedure RotaEventos(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  B, Ev, Ret: TJSONObject;
  Lista: TJSONArray;
  Resultados: TJSONArray;
  V: TJSONValue;
  Caixa: TCaixaPOS;
  O: TJSONObject;
begin
  B := nil;
  CoInitialize(nil);
  try
    try
      Caixa := CaixaDaRequisicao(Req);
      B := Corpo(Req);
      Lista := LerArr(B, 'eventos');
      Resultados := TJSONArray.Create;
      O := TJSONObject.Create;
      O.AddPair('resultados', Resultados);
      try
        if Lista <> nil then
          for V in Lista do
          begin
            if not (V is TJSONObject) then
              Continue;
            Ev := TJSONObject(V);
            Ret := nil;
            UsarPassagem(Caixa,
              procedure(P: TPassagem)
              begin
                Ret := ProcessarEvento(P, Ev);
              end);
            Resultados.AddElement(Ret);
            if not LerBool(Ret, 'ok') then
              Break;
          end;
      except
        O.Free;
        raise;
      end;
      Responder(Res, 200, O);
    except
      on E: EErroApi do
        Responder(Res, E.Status, Erro(E.Message));
      on E: Exception do
        Responder(Res, 500, Erro(E.ClassName + ': ' + E.Message));
    end;
  finally
    B.Free;
    CoUninitialize;
  end;
end;

{ ---------- PIX / carteira digital (Payment Hub) ---------- }

function AcaoCriarPix(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
var
  Ctx: TContextoPDV;
  Hub: TServicoPaymentHub;
  Ret: TResultadoPagHub;
  Valor: Currency;
  O: TJSONObject;
  Carteira: string;
  Q: TFDQuery;
begin
  P.GarantirOracle;
  P.PrepararParametro(nil);
  Ctx := Contexto(P, LerInt(B, 'codFunc'));
  if not TServicoPaymentHub.HubPronto(Ctx.Parametros) then
    raise EErroApi.Create(422, TServicoPaymentHub.MensagemHubDesligado);
  Valor := ArredondaValor(LerNum(B, 'valor'));
  if Valor <= 0 then
    raise EErroApi.Create(422, 'Informe o valor do pagamento.');
  Carteira := LerStr(B, 'nomeCarteira');
  if Carteira = '' then
  begin
    Q := P.Conexoes.NovaQueryWinThor;
    try
      Q.SQL.Text := 'SELECT NOMECARTEIRADIGITAL FROM PCCOB WHERE CODCOB = :C';
      Q.ParamByName('C').AsString := ConfigApi.CodCobDaForma('pix');
      Q.Open;
      Carteira := Trim(Q.Fields[0].AsString);
    finally
      Q.Free;
    end;
  end;
  Hub := TServicoPaymentHub.Create;
  try
    Ret := Hub.CriarPagamento(Ctx.Parametros, Valor, Carteira, P.Caixa.CodFilial, P.Caixa.NumCx);
  finally
    Hub.Free;
  end;
  if not Ret.Sucesso then
    raise EErroApi.Create(422, 'erro ao gerar qrcode: ' + Ret.Mensagem);
  { O Hub não avisa sozinho: a API passa a consultar e empurra o resultado no WebSocket do POS. }
  AcompanharPagamentoHub(P.Caixa, Ret.ProcessorTransactionId, Carteira);
  O := TJSONObject.Create;
  O.AddPair('valor', Num(Valor));
  O.AddPair('transacao', Ret.ProcessorTransactionId);
  O.AddPair('transactionId', Ret.TransactionId);
  O.AddPair('qrcodePngBase64', Ret.QrCodePngBase64);
  O.AddPair('nomeCarteira', Carteira);
  Result := O;
end;

function AcaoStatusPix(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
var
  Ctx: TContextoPDV;
  Hub: TServicoPaymentHub;
  St: TResultadoPagHub;
  O: TJSONObject;
  Txt: string;
begin
  P.GarantirOracle;
  P.PrepararParametro(nil);
  Ctx := Contexto(P, 0);
  Hub := TServicoPaymentHub.Create;
  try
    St := Hub.ConsultarStatus(Ctx.Parametros, P.Caixa.CodFilial, P.Caixa.NumCx, R.Params['id']);
  finally
    Hub.Free;
  end;
  case St.Status of
    sphAprovado: Txt := 'aprovado';
    sphPendente: Txt := 'aguardando';
    sphCancelado: Txt := 'cancelado';
    { Consulta HTTP/JSON falhou: o POS continua esperando, não cancela o pagamento. }
    sphErro: Txt := 'aguardando';
  else
    Txt := 'desconhecido';
  end;
  O := TJSONObject.Create;
  O.AddPair('status', Txt);
  O.AddPair('mensagem', St.Mensagem);
  O.AddPair('nsu', St.Nsu);
  O.AddPair('processador', St.Processador);
  O.AddPair('transacao', R.Params['id']);
  Result := O;
end;

{ ---------- venda assistida (só WinThor) ---------- }

function ContextoVA(P: TPassagem; ACodFunc: Integer): TContextoPDV;
begin
  P.GarantirOracle;
  P.PrepararParametro(nil);
  Result := Contexto(P, ACodFunc);
end;

function AcaoPedidosVA(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
var
  Serv: TServicoVendaAssistida;
  F: TFiltroPedidosVA;
  Lista: TPedidosVAResumo;
  Ped: TPedidoVAResumo;
  A: TJSONArray;
  O: TJSONObject;
  Ctx: TContextoPDV;
begin
  Ctx := ContextoVA(P, StrToIntDef(R.Query['codfunc'], 0));
  F := Default(TFiltroPedidosVA);
  F.NumPed := StrToInt64Def(R.Query['numped'], 0);
  F.CodCli := StrToInt64Def(R.Query['codcli'], 0);
  F.DataIni := Date - ConfigPDV.DiasPedidosVA;
  F.DataFim := Date;
  Serv := TServicoVendaAssistida.Create(P.Conexoes);
  try
    Lista := Serv.ListarPendentes(Ctx, F);
  finally
    Serv.Free;
  end;
  A := TJSONArray.Create;
  for Ped in Lista do
  begin
    O := TJSONObject.Create;
    O.AddPair('numped', Num(Ped.NumPed));
    O.AddPair('data', DateToISO8601(Ped.Data, False));
    O.AddPair('codcli', Num(Ped.CodCli));
    O.AddPair('cliente', Ped.Cliente);
    O.AddPair('vendedor', Ped.Vendedor);
    O.AddPair('valor', Num(Ped.VlAtend));
    O.AddPair('codcob', Ped.CodCob);
    O.AddPair('cobranca', Ped.Cobranca);
    O.AddPair('plano', Ped.PlPag);
    A.AddElement(O);
  end;
  Result := A;
end;

function AcaoItensVA(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
var
  Repo: TRepoPedidoVA;
  NumPed: Int64;
  It: TItemPedidoVA;
  Pr: TPrestPedidoVA;
  O, X: TJSONObject;
  A: TJSONArray;
begin
  ContextoVA(P, 0);
  NumPed := StrToInt64Def(R.Params['numped'], 0);
  O := TJSONObject.Create;
  Repo := TRepoPedidoVA.Create(P.Conexoes);
  try
    A := TJSONArray.Create;
    O.AddPair('numped', Num(NumPed));
    O.AddPair('itens', A);
    for It in Repo.ItensPedido(NumPed) do
    begin
      X := TJSONObject.Create;
      X.AddPair('codprod', Num(It.CodProd));
      X.AddPair('descricao', It.Descricao);
      X.AddPair('qtde', Num(It.Qt));
      X.AddPair('preco', Num(It.PVenda));
      X.AddPair('tipoEntrega', It.TipoEntrega);
      A.AddElement(X);
    end;
    A := TJSONArray.Create;
    O.AddPair('formaPagamento', A);
    for Pr in Repo.FormaPagtoPedido(NumPed) do
    begin
      X := TJSONObject.Create;
      X.AddPair('cobranca', Pr.Cobranca);
      X.AddPair('parcelas', Num(Pr.QtParcelas));
      X.AddPair('valor', Num(Pr.Valor));
      A.AddElement(X);
    end;
    O.AddPair('temRetiradaImediata', TJSONBool.Create(Repo.TemItemRI(NumPed)));
    O.AddPair('temLote', TJSONBool.Create(Repo.TemProdutoComLote(NumPed)));
  except
    O.Free;
    Repo.Free;
    raise;
  end;
  Repo.Free;
  Result := O;
end;

{ F - Finalizar a venda assistida (P_FATURA_AUTOSERVICO_VA), como TFrmVendaAssistida.Finalizar. }
function AcaoFaturarVA(P: TPassagem; B: TJSONObject; R: THorseRequest): TJSONValue;
var
  Ctx: TContextoPDV;
  Serv: TServicoVendaAssistida;
  RepoPed: TRepoPedidoVA;
  RepoOp: TRepoOperador;
  F: TFiltroPedidosVA;
  Lista: TPedidosVAResumo;
  Dados: TDadosFaturamentoVA;
  Fat: TResultadoFaturamentoVA;
  NumPed: Int64;
  O: TJSONObject;
begin
  Ctx := ContextoVA(P, LerInt(B, 'codFunc'));
  if Ctx.Operador.CodFunc <= 0 then
    raise EErroApi.Create(422, 'Informe o operador (codFunc) que está faturando.');
  NumPed := StrToInt64Def(R.Params['numped'], 0);
  { Requisitos do "iniciar a venda" do 2030. A conferência de RI (V) e a escolha de lote (T) ainda não
    têm tela no POS: esses pedidos continuam no caixa Windows. }
  RepoPed := TRepoPedidoVA.Create(P.Conexoes);
  try
    if RepoPed.TemItemRI(NumPed) and Ctx.Parametros.ValidarRI then
      raise EErroApi.Create(409, 'Pedido com retirada imediata a conferir. Finalize no caixa Windows por enquanto.');
    if RepoPed.TemProdutoComLote(NumPed) and (Length(RepoPed.ProdutosSemLote(NumPed)) > 0) then
      raise EErroApi.Create(409, 'Pedido com produto sem lote informado. Finalize no caixa Windows por enquanto.');
  finally
    RepoPed.Free;
  end;
  Serv := TServicoVendaAssistida.Create(P.Conexoes);
  try
    F := Default(TFiltroPedidosVA);
    F.NumPed := NumPed;
    Lista := Serv.ListarPendentes(Ctx, F);
    if Length(Lista) = 0 then
      raise EErroApi.Create(404, Format('Pedido %d não está pendente para o caixa.', [NumPed]));
    if Trim(Lista[0].CodCob) = '' then
      raise EErroApi.Create(422, 'O pedido não tem cobrança informada.');
    Dados := Default(TDadosFaturamentoVA);
    Dados.NumPed := NumPed;
    Dados.CodFuncOperador := Ctx.Operador.CodFunc;
    Dados.NumCheckout := P.Caixa.NumCx;
    Dados.NumCaixaFiscal := P.Caixa.NumCxFiscal;
    Dados.CodCob := Trim(Lista[0].CodCob);
    Dados.NumCupom := 0;
    RepoOp := TRepoOperador.Create(P.Conexoes);
    try
      Dados.NomeGuerraOperador := RepoOp.NomeGuerraWinThor(Ctx.Operador.CodFunc);
    finally
      RepoOp.Free;
    end;
    Fat := Serv.Faturar(Ctx, Dados);
  finally
    Serv.Free;
  end;
  O := TJSONObject.Create;
  O.AddPair('numPedTV8', Num(Fat.NumPedTV8));
  O.AddPair('numTransVenda', Num(Fat.NumTransVendaTV8));
  O.AddPair('numCar', Num(Fat.NumCar));
  O.AddPair('mensagem', Fat.Mensagem);
  O.AddPair('impressao', TDanfeBuilder.Comprovante(Ctx, 'VENDA ASSISTIDA',
    [Format('Pedido %d', [NumPed]), Lista[0].Cliente,
     Format('TV8 %d', [Fat.NumPedTV8]), Format('Transação %d', [Fat.NumTransVendaTV8]),
     Format('Valor R$ %s', [FormatFloat('#,##0.00', Lista[0].VlAtend)]), Lista[0].Cobranca,
     'A NF-e é emitida pela rotina 1452 do WinThor.']));
  Result := O;
end;

{ ---------- registro das rotas ---------- }

procedure Rota(const AMetodo, ACaminho: string; AAcao: TAcaoCaixa);
var
  Cb: THorseCallback;
begin
  Cb :=
    procedure(Req: THorseRequest; Res: THorseResponse; Next: TProc)
    begin
      Executar(Req, Res, AAcao);
    end;
  if AMetodo = 'GET' then
    THorse.Get(ACaminho, Cb)
  else
    THorse.Post(ACaminho, Cb);
end;

procedure RegistrarRotas;
begin
  RegistrarWebSocket;
  IniciarCanalHub;
  THorse.Get('/status', RotaStatus);
  THorse.Get('/setup', RotaSetupHtml);
  THorse.Get('/setup/jota.png', RotaSetupJota);
  THorse.Get('/setup/logo.png', RotaSetupLogo);
  THorse.Get('/setup/bootstrap.min.css', RotaSetupBootstrap);
  THorse.Get('/setup/tema.css', RotaSetupTema);
  THorse.Get('/setup/lucide.min.js', RotaSetupLucide);
  THorse.Get('/setup/assets/:arquivo', RotaSetupAsset);
  THorse.Get('/setup/favicon.svg', RotaSetupFavicon);
  THorse.Post('/setup/login', RotaSetupLogin);
  THorse.Get('/setup/filiais', RotaSetupFiliais);
  THorse.Get('/setup/filiais/:codigo/535', RotaSetupFilial535);
  THorse.Get('/setup/caixas', RotaSetupListar);
  THorse.Post('/setup/caixas', RotaSetupCriar);
  THorse.Get('/setup/caixa/:numcx', RotaSetupCaixaJson);
  THorse.Put('/setup/caixas/:numcx', RotaSetupAlterar);
  THorse.Post('/setup/caixas/:numcx/liberar', RotaSetupLiberar);
  THorse.Post('/setup/caixas/:numcx/bloquear', RotaSetupBloquear);
  THorse.Post('/setup/caixas/:numcx/desvincular', RotaSetupDesvincular);
  THorse.Delete('/setup/caixas/:numcx', RotaSetupExcluir);
  THorse.Post('/dispositivo/registro', RotaRegistro);

  Rota('GET', '/contexto', AcaoContexto);

  Rota('POST', '/carga/plano', AcaoCargaPlano);
  Rota('POST', '/carga/pagina', AcaoCargaPagina);
  Rota('POST', '/carga/confirmar', AcaoCargaConfirmar);

  Rota('POST', '/nfce/autorizar', AcaoAutorizar);
  Rota('POST', '/nfce/consultar', AcaoConsultar);
  Rota('POST', '/nfce/cancelar', AcaoCancelar);

  THorse.Post('/sync/eventos', RotaEventos);

  Rota('POST', '/pix/cobrancas', AcaoCriarPix);
  Rota('GET', '/pix/cobrancas/:id', AcaoStatusPix);

  Rota('GET', '/va/pedidos', AcaoPedidosVA);
  Rota('GET', '/va/pedidos/:numped', AcaoItensVA);
  Rota('POST', '/va/pedidos/:numped/faturar', AcaoFaturarVA);
end;

function PortaServidor: Integer;
begin
  Result := ConfigApi.Porta;
end;

end.
