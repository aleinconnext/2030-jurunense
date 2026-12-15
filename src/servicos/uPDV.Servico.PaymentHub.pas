unit uPDV.Servico.PaymentHub;

{ Cliente HTTP do Payment Hub TOTVS (BIN 39 / rotina 535).
  Token OAuth, listagem de carteiras, criação de link/QR, consulta de status e estorno.
  Credenciais vêm de TParametrosPDV (PARAMETRO / PCFILIAL) — nunca do .ini versionado. }

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  System.NetEncoding, System.Net.HttpClient, System.Net.URLClient, System.NetConsts,
  uPDV.Tipos;

type
  TStatusPagHub = (sphDesconhecido, sphPendente, sphAprovado, sphCancelado, sphErro);

  TCarteiraHub = record
    Codigo: string;
    Nome: string;
  end;
  TCarteirasHub = TArray<TCarteiraHub>;

  TResultadoPagHub = record
    Sucesso: Boolean;
    Status: TStatusPagHub;
    Mensagem: string;
    ProcessorTransactionId: string;
    TransactionId: string;
    Nsu: string;
    Processador: string;
    QrCodePngBase64: string;
    NomeCarteira: string;
  end;

  TServicoPaymentHub = class
  private
    FHttp: THTTPClient;
    FAccessToken: string;
    FTokenExpira: TDateTime;
    function BaseUrl(const AParametros: TParametrosPDV): string;
    function TokenUrl(const AParametros: TParametrosPDV): string;
    function Url(const AParametros: TParametrosPDV; const APath: string): string;
    function GarantirToken(const AParametros: TParametrosPDV): string;
    function Enviar(const AParametros: TParametrosPDV; const AMethod, APath, ABody: string;
      out AStatusCode: Integer; out AResponse: string): Boolean;
    function ExtrairJsonStr(AObj: TJSONObject; const ANomes: array of string): string;
    function ParseStatus(const ATexto: string): TStatusPagHub;
    function DecodificarQr(const AValor: string): string;
  public
    constructor Create;
    destructor Destroy; override;
    class function HubPronto(const AParametros: TParametrosPDV): Boolean;
    class function MensagemHubDesligado: string;
    function ObterCarteiras(const AParametros: TParametrosPDV): TCarteirasHub;
    function CriarPagamento(const AParametros: TParametrosPDV; AValor: Currency;
      const ANomeCarteira, ACodFilial: string; ANumCx: Integer): TResultadoPagHub;
    function ConsultarStatus(const AParametros: TParametrosPDV; const ACodFilial: string;
      ANumCx: Integer; const AProcessorTransactionId: string): TResultadoPagHub;
    function Estornar(const AParametros: TParametrosPDV;
      const AProcessorTransactionId, ATransactionId, AProcessador: string): TResultadoPagHub;
  end;

implementation

uses
  System.DateUtils;

constructor TServicoPaymentHub.Create;
begin
  inherited Create;
  FHttp := THTTPClient.Create;
  FHttp.ConnectionTimeout := 15000;
  FHttp.ResponseTimeout := 30000;
  FHttp.ContentType := 'application/json;charset=UTF-8';
end;

destructor TServicoPaymentHub.Destroy;
begin
  FHttp.Free;
  inherited;
end;

class function TServicoPaymentHub.MensagemHubDesligado: string;
begin
  Result := 'Filial não parametrizada para utilizar Hub de pagamentos. Configure na rotina 535.';
end;

class function TServicoPaymentHub.HubPronto(const AParametros: TParametrosPDV): Boolean;
begin
  Result := AParametros.UtilizaPaymentHub and
    (Trim(AParametros.HubBaseUrl) <> '') and
    (Trim(AParametros.HubUserName) <> '') and
    (Trim(AParametros.HubClientId) <> '');
end;

function TServicoPaymentHub.BaseUrl(const AParametros: TParametrosPDV): string;
begin
  Result := Trim(AParametros.HubBaseUrl);
  while (Result <> '') and (Result[Length(Result)] = '/') do
    Delete(Result, Length(Result), 1);
end;

function TServicoPaymentHub.TokenUrl(const AParametros: TParametrosPDV): string;
var
  T: string;
begin
  { Na 535, "Acess Token URL" costuma ir em HUBTOKEN (URL RAC) ou HUBAPI. }
  if Trim(AParametros.HubApi) <> '' then
  begin
    Result := Trim(AParametros.HubApi);
    Exit;
  end;
  T := Trim(AParametros.HubToken);
  if (T <> '') and
     ((Pos('http://', LowerCase(T)) = 1) or (Pos('https://', LowerCase(T)) = 1)) then
  begin
    Result := T;
    Exit;
  end;
  Result := BaseUrl(AParametros) + '/oauth/token';
end;

function TServicoPaymentHub.Url(const AParametros: TParametrosPDV; const APath: string): string;
var
  P: string;
begin
  P := APath;
  if (P <> '') and (P[1] <> '/') then
    P := '/' + P;
  Result := BaseUrl(AParametros) + P;
end;

function TServicoPaymentHub.ExtrairJsonStr(AObj: TJSONObject; const ANomes: array of string): string;
var
  N: string;
  V: TJSONValue;
begin
  Result := '';
  if AObj = nil then
    Exit;
  for N in ANomes do
  begin
    V := AObj.Values[N];
    if (V = nil) or (V is TJSONNull) then
      Continue;
    if V is TJSONString then
      Result := Trim(TJSONString(V).Value)
    else
      Result := Trim(V.Value);
    if (Result = '') or SameText(Result, 'null') then
    begin
      Result := '';
      Continue;
    end;
    Exit;
  end;
end;

function TServicoPaymentHub.ParseStatus(const ATexto: string): TStatusPagHub;
var
  S: string;
begin
  S := UpperCase(Trim(ATexto));
  if (S = 'APPROVED') or (S = 'PAID') or (S = 'CONFIRMED') or (S = 'SUCCEEDED') then
    Result := sphAprovado
  else if (S = 'PENDING') or (S = 'WAITING') or (S = 'CREATED') or (S = 'CREATED') then
    Result := sphPendente
  else if (S = 'CANCELLED') or (S = 'CANCELED') or (S = 'REFUSED') or (S = 'FAILED') then
    Result := sphCancelado
  else if S = '' then
    Result := sphDesconhecido
  else
    Result := sphDesconhecido;
end;

function TServicoPaymentHub.DecodificarQr(const AValor: string): string;
var
  S: string;
  P: Integer;
begin
  S := Trim(AValor);
  if S = '' then
    Exit('');
  P := Pos('base64,', LowerCase(S));
  if P > 0 then
    S := Copy(S, P + Length('base64,'), MaxInt);
  Result := S;
end;

function TServicoPaymentHub.GarantirToken(const AParametros: TParametrosPDV): string;
var
  Body, Resp: string;
  Status: Integer;
  Json: TJSONValue;
  Obj: TJSONObject;
  Exp: Integer;
  Headers: TNetHeaders;
  TokenStream: TStringStream;
  HttpResp: IHTTPResponse;
begin
  if (FAccessToken <> '') and (Now < FTokenExpira) then
    Exit(FAccessToken);

  { Se HUBTOKEN parece um JWT/Bearer (e nao e URL RAC), usa ate falhar. }
  if (Trim(AParametros.HubToken) <> '') and
     (Pos('http://', LowerCase(AParametros.HubToken)) <> 1) and
     (Pos('https://', LowerCase(AParametros.HubToken)) <> 1) and
     (Length(AParametros.HubToken) > 20) then
  begin
    FAccessToken := Trim(AParametros.HubToken);
    FTokenExpira := IncHour(Now, 1);
    Exit(FAccessToken);
  end;

  Body := Format(
    'grant_type=password&username=%s&password=%s&client_id=%s&client_secret=%s',
    [TNetEncoding.URL.Encode(AParametros.HubUserName),
     TNetEncoding.URL.Encode(AParametros.HubPassword),
     TNetEncoding.URL.Encode(AParametros.HubClientId),
     TNetEncoding.URL.Encode(AParametros.HubClientSecret)]);

  SetLength(Headers, 1);
  Headers[0] := TNameValuePair.Create('Content-Type', 'application/x-www-form-urlencoded');

  try
    TokenStream := TStringStream.Create(Body, TEncoding.UTF8);
    try
      HttpResp := FHttp.Post(TokenUrl(AParametros), TokenStream, nil, Headers);
      Status := HttpResp.StatusCode;
      Resp := HttpResp.ContentAsString(TEncoding.UTF8);
    finally
      TokenStream.Free;
    end;
  except
    on E: Exception do
      raise EPDVErro.Create('Erro ao obter token payment hub: ' + E.Message);
  end;

  if (Status < 200) or (Status >= 300) then
    raise EPDVErro.CreateFmt(
      'Erro na requisicao para obter o token(TPaymentHUB.ObterToken)! Status Code: %d', [Status]);

  Json := TJSONObject.ParseJSONValue(Resp);
  try
    if not (Json is TJSONObject) then
      raise EPDVErro.Create('Erro ao obter token payment hub');
    Obj := TJSONObject(Json);
    FAccessToken := ExtrairJsonStr(Obj, ['access_token', 'accessToken', 'token']);
    if FAccessToken = '' then
      raise EPDVErro.Create('Erro ao obter token payment hub');
    Exp := StrToIntDef(ExtrairJsonStr(Obj, ['expires_in', 'expiresIn']), 3600);
    if Exp < 60 then
      Exp := 3600;
    FTokenExpira := IncSecond(Now, Exp - 30);
  finally
    Json.Free;
  end;
  Result := FAccessToken;
end;

function TServicoPaymentHub.Enviar(const AParametros: TParametrosPDV; const AMethod, APath,
  ABody: string; out AStatusCode: Integer; out AResponse: string): Boolean;
var
  Token: string;
  Headers: TNetHeaders;
  Stream: TStringStream;
  Resp: IHTTPResponse;
begin
  AStatusCode := 0;
  AResponse := '';
  Token := GarantirToken(AParametros);
  SetLength(Headers, 2);
  Headers[0] := TNameValuePair.Create('Authorization', 'Bearer ' + Token);
  Headers[1] := TNameValuePair.Create('Content-Type', 'application/json;charset=UTF-8');

  Stream := nil;
  try
    if SameText(AMethod, 'GET') then
      Resp := FHttp.Get(Url(AParametros, APath), nil, Headers)
    else if SameText(AMethod, 'POST') then
    begin
      Stream := TStringStream.Create(ABody, TEncoding.UTF8);
      Resp := FHttp.Post(Url(AParametros, APath), Stream, nil, Headers);
    end
    else
      raise EPDVErro.Create('Método HTTP não suportado no Payment Hub: ' + AMethod);

    AStatusCode := Resp.StatusCode;
    AResponse := Resp.ContentAsString(TEncoding.UTF8);

    { Token inválido → limpa cache e tenta uma vez. }
    if (AStatusCode = 401) and (FAccessToken <> '') then
    begin
      FAccessToken := '';
      FTokenExpira := 0;
      Token := GarantirToken(AParametros);
      Headers[0] := TNameValuePair.Create('Authorization', 'Bearer ' + Token);
      if SameText(AMethod, 'GET') then
        Resp := FHttp.Get(Url(AParametros, APath), nil, Headers)
      else
      begin
        FreeAndNil(Stream);
        Stream := TStringStream.Create(ABody, TEncoding.UTF8);
        Resp := FHttp.Post(Url(AParametros, APath), Stream, nil, Headers);
      end;
      AStatusCode := Resp.StatusCode;
      AResponse := Resp.ContentAsString(TEncoding.UTF8);
    end;

    Result := (AStatusCode >= 200) and (AStatusCode < 300);
  finally
    Stream.Free;
  end;
end;

function TServicoPaymentHub.ObterCarteiras(const AParametros: TParametrosPDV): TCarteirasHub;
var
  Code: Integer;
  Resp: string;
  Json, Item: TJSONValue;
  Arr: TJSONArray;
  Obj: TJSONObject;
  I: Integer;
  C: TCarteiraHub;
begin
  SetLength(Result, 0);
  if not Enviar(AParametros, 'GET', 'api/v2/payment/link/methods/availables', '', Code, Resp) then
    raise EPDVErro.CreateFmt(
      'Erro na requisicao para Obter as Carteiras Digitais! Status Code: %d', [Code]);

  Json := TJSONObject.ParseJSONValue(Resp);
  try
    Arr := nil;
    if Json is TJSONArray then
      Arr := TJSONArray(Json)
    else if Json is TJSONObject then
    begin
      Item := TJSONObject(Json).Values['methods'];
      if Item = nil then
        Item := TJSONObject(Json).Values['data'];
      if Item = nil then
        Item := TJSONObject(Json).Values['items'];
      if Item is TJSONArray then
        Arr := TJSONArray(Item);
    end;
    if Arr = nil then
      Exit;
    for I := 0 to Arr.Count - 1 do
    begin
      if not (Arr.Items[I] is TJSONObject) then
        Continue;
      Obj := TJSONObject(Arr.Items[I]);
      C.Codigo := ExtrairJsonStr(Obj, ['id', 'code', 'paymentMethod', 'method']);
      C.Nome := ExtrairJsonStr(Obj, ['name', 'nome', 'description', 'wallet']);
      if C.Nome = '' then
        C.Nome := C.Codigo;
      Result := Result + [C];
    end;
  finally
    Json.Free;
  end;
end;

function TServicoPaymentHub.CriarPagamento(const AParametros: TParametrosPDV; AValor: Currency;
  const ANomeCarteira, ACodFilial: string; ANumCx: Integer): TResultadoPagHub;
var
  Body: string;
  Code: Integer;
  Resp: string;
  Json: TJSONValue;
  Obj, Nested: TJSONObject;
  Metodo: string;
begin
  Result := Default(TResultadoPagHub);
  Result.Status := sphPendente;
  Metodo := Trim(ANomeCarteira);
  if Metodo = '' then
    Metodo := 'pix';
  { BIN/RAC: currency + externalTransactionId (sem pontos). }
  Body := Format(
    '{"amount":%s,"currency":"BRL","paymentMethod":"%s",' +
    '"externalBusinessUnitId":"%s","externalPosId":"%s",' +
    '"externalTransactionId":"PDV%s%s"}',
    [StringReplace(FormatFloat('0.00', AValor), ',', '.', []),
     StringReplace(Metodo, '"', '', [rfReplaceAll]),
     StringReplace(ACodFilial, '"', '', [rfReplaceAll]),
     IntToStr(ANumCx),
     FormatDateTime('yyyymmddhhnnss', Now),
     IntToStr(Random(9000) + 1000)]);

  try
    if not Enviar(AParametros, 'POST', 'api/v2/payment/link', Body, Code, Resp) then
    begin
      Result.Mensagem := Format('erro ao gerar qrcode (HTTP %d)', [Code]);
      if Trim(Resp) <> '' then
        Result.Mensagem := Result.Mensagem + ': ' + Copy(Resp, 1, 200);
      Exit;
    end;
  except
    on E: Exception do
    begin
      Result.Mensagem := 'erro ao gerar qrcode: ' + E.Message;
      Exit;
    end;
  end;

  Json := TJSONObject.ParseJSONValue(Resp);
  try
    if not (Json is TJSONObject) then
    begin
      Result.Mensagem := 'erro ao gerar qrcode';
      Exit;
    end;
    Obj := TJSONObject(Json);
    Nested := nil;
    if Obj.Values['data'] is TJSONObject then
      Nested := TJSONObject(Obj.Values['data'])
    else if Obj.Values['payment'] is TJSONObject then
      Nested := TJSONObject(Obj.Values['payment']);
    if Nested = nil then
      Nested := Obj;

    Result.ProcessorTransactionId := ExtrairJsonStr(Nested,
      ['processorTransactionId', 'processorTransactionID', 'id']);
    Result.TransactionId := ExtrairJsonStr(Nested, ['transactionId', 'transactionID', 'txid']);
    Result.Nsu := ExtrairJsonStr(Nested, ['NSU', 'nsu', 'authorizationCode', 'cAut']);
    if Result.Nsu = '' then
      Result.Nsu := Result.TransactionId;
    if Result.Nsu = '' then
      Result.Nsu := Result.ProcessorTransactionId;
    Result.Processador := ExtrairJsonStr(Nested, ['processorName', 'processor', 'acquirer']);
    Result.NomeCarteira := ExtrairJsonStr(Nested, ['wallet', 'Carteira', 'paymentMethod']);
    if Result.NomeCarteira = '' then
      Result.NomeCarteira := Metodo;
    Result.QrCodePngBase64 := DecodificarQr(ExtrairJsonStr(Nested,
      ['qrCode', 'qrcode', 'qrCodeBase64', 'image', 'qrCodeImage']));
    Result.Status := ParseStatus(ExtrairJsonStr(Nested, ['status', 'paymentStatus', 'state']));
    if Result.Status = sphDesconhecido then
      Result.Status := sphPendente;
    Result.Sucesso := Result.ProcessorTransactionId <> '';
    if not Result.Sucesso then
      Result.Mensagem := 'erro ao gerar qrcode'
    else if Result.QrCodePngBase64 = '' then
      Result.Mensagem := 'Obtendo Qrcode pagamento carteira : (sem imagem; aguardando status)';
  finally
    Json.Free;
  end;
end;

function TServicoPaymentHub.ConsultarStatus(const AParametros: TParametrosPDV;
  const ACodFilial: string; ANumCx: Integer;
  const AProcessorTransactionId: string): TResultadoPagHub;
var
  Path: string;
  Code: Integer;
  Resp: string;
  Json: TJSONValue;
  Obj, Nested: TJSONObject;
begin
  Result := Default(TResultadoPagHub);
  Path := Format('api/v2/payment/link/%s/pos/%d/transaction/%s',
    [ACodFilial, ANumCx, AProcessorTransactionId]);
  if not Enviar(AParametros, 'GET', Path, '', Code, Resp) then
  begin
    Result.Status := sphErro;
    Result.Mensagem := Format('Consultar status pagamento payment hub (HTTP %d)', [Code]);
    Exit;
  end;

  Json := TJSONObject.ParseJSONValue(Resp);
  try
    if not (Json is TJSONObject) then
    begin
      Result.Status := sphErro;
      Result.Mensagem := 'Falha ao converter o Json em Objeto(status)';
      Exit;
    end;
    Obj := TJSONObject(Json);
    if Obj.Values['data'] is TJSONObject then
      Nested := TJSONObject(Obj.Values['data'])
    else
      Nested := Obj;
    Result.ProcessorTransactionId := ExtrairJsonStr(Nested,
      ['processorTransactionId', 'processorTransactionID', 'id']);
    if Result.ProcessorTransactionId = '' then
      Result.ProcessorTransactionId := AProcessorTransactionId;
    Result.TransactionId := ExtrairJsonStr(Nested, ['transactionId', 'transactionID']);
    Result.Nsu := ExtrairJsonStr(Nested, ['NSU', 'nsu', 'authorizationCode']);
    if Result.Nsu = '' then
      Result.Nsu := Result.TransactionId;
    Result.Processador := ExtrairJsonStr(Nested, ['processorName', 'processor']);
    Result.Status := ParseStatus(ExtrairJsonStr(Nested, ['status', 'paymentStatus', 'state']));
    Result.Sucesso := Result.Status = sphAprovado;
    Result.Mensagem := Format('Aguardando confirmação pagamento : %s',
      [ExtrairJsonStr(Nested, ['status', 'paymentStatus', 'state'])]);
  finally
    Json.Free;
  end;
end;

function TServicoPaymentHub.Estornar(const AParametros: TParametrosPDV;
  const AProcessorTransactionId, ATransactionId, AProcessador: string): TResultadoPagHub;
var
  Body: string;
  Code: Integer;
  Resp: string;
  Json: TJSONValue;
  Obj: TJSONObject;
begin
  Result := Default(TResultadoPagHub);
  Body := Format(
    '{"processorTransactionId":"%s","transactionId":"%s","processorName":"%s"}',
    [StringReplace(AProcessorTransactionId, '"', '', [rfReplaceAll]),
     StringReplace(ATransactionId, '"', '', [rfReplaceAll]),
     StringReplace(AProcessador, '"', '', [rfReplaceAll])]);

  if not Enviar(AParametros, 'POST', 'api/v2/payment/refund', Body, Code, Resp) then
  begin
    Result.Mensagem := 'Não foi possivel estornar o pagamento com carteira digital';
    Exit;
  end;

  Json := TJSONObject.ParseJSONValue(Resp);
  try
    if Json is TJSONObject then
    begin
      Obj := TJSONObject(Json);
      Result.Status := ParseStatus(ExtrairJsonStr(Obj, ['status', 'paymentStatus']));
      if Result.Status = sphDesconhecido then
        Result.Status := sphCancelado;
      Result.Sucesso := True;
      Result.Mensagem := 'ESTORNADO';
      Result.ProcessorTransactionId := ExtrairJsonStr(Obj, ['processorTransactionId']);
      Result.TransactionId := ExtrairJsonStr(Obj, ['transactionId']);
    end
    else
    begin
      Result.Sucesso := True;
      Result.Status := sphCancelado;
      Result.Mensagem := 'ESTORNADO';
    end;
  finally
    Json.Free;
  end;
end;

end.
