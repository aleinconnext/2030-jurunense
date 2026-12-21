unit uApi.Config;

{ Configuração do servidor da API.

  O PDV2030.ini da pasta do executável guarda o que a API precisa: Oracle, NFC-e, porta, segredo,
  cobranças e carga. O PDV2030Api.ini fica só com o [ParametroCaixa] do caixa.
  Instalação antiga que ainda tenha [Servidor] no PDV2030Api.ini continua sendo lida.

  [Servidor]  no PDV2030.ini
  Porta=9000
  Segredo=...

  [ParametroCaixa]  no PDV2030Api.ini
  TIPOIMP=E
  CODBANCO=800

  Os caixas e o vínculo serial → caixa ficam em .caixas.json e .vinculos.json. }

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, System.Generics.Collections, System.SyncObjs,
  System.JSON, System.StrUtils, Winapi.Windows, Winapi.Winsock2, Winapi.IpTypes, Winapi.IpHlpApi;

type
  TCaixaPOS = record
    Serial: string;
    NumCx: Integer;
    NumCxFiscal: Integer;
    CodFilial: string;
    Nome: string;
    Liberado: Boolean; { True = QR pode ativar o POS neste caixa. }
  end;

  TApiConfig = class
  private
    FArquivo: string;
    FArquivoVinculos: string;
    FArquivoCaixas: string;
    FPorta: Integer;
    FConfigPDV: string;
    FSegredo: string;
    FChaveRegistro: string;
    FConexoesOracle: Integer;
    FLimiteRegistrosCarga: Integer;
    FTerminais: TDictionary<string, TCaixaPOS>;
    FCaixas: TDictionary<Integer, TCaixaPOS>;
    FCobrancas: TDictionary<string, string>;
    FParametroCaixa: TStringList;
    FLock: TCriticalSection;
    procedure CarregarCaixasIni(Ini: TMemIniFile);
    procedure CarregarCaixasJson;
    procedure CarregarTerminaisIni(Ini: TMemIniFile);
    procedure CarregarVinculos;
    procedure SalvarVinculos;
    procedure SalvarCaixas;
    procedure ValidarUnicidade;
    function ParseCaixa(const AChave, AValor: string; out ACx: TCaixaPOS): Boolean;
    procedure GarantirSerieLivre(ANumCx, ANumCxFiscal: Integer; const ACodFilial: string);
    function GetUrlPublica: string;
  public
    constructor Create(const AArquivo: string);
    destructor Destroy; override;
    class function CarregarPadrao: TApiConfig;
    procedure Carregar;
    function CaixaDoTerminal(const ASerial: string; out ACaixa: TCaixaPOS): Boolean;
    function CaixaPorNum(ANumCx: Integer; out ACaixa: TCaixaPOS): Boolean;
    function SerialDoCaixa(ANumCx: Integer): string;
    function ListarCaixas: TArray<TCaixaPOS>;
    procedure IncluirCaixa(const ACaixa: TCaixaPOS);
    { Garante o caixa no overlay do POS (liberado/bloqueado). Identidade vem do PCCAIXA. }
    procedure GarantirCaixa(const ACaixa: TCaixaPOS);
    procedure AlterarCaixa(ANumCx: Integer; const ANome, ACodFilial: string; ANumCxFiscal: Integer);
    procedure DefinirLiberado(ANumCx: Integer; ALiberado: Boolean);
    procedure RemoverCaixa(ANumCx: Integer);
    procedure DesvincularCaixa(ANumCx: Integer);
    { Associa o serial ao caixa (QR assinado). Libera e substitui vínculo antigo. }
    procedure VincularTerminal(const ASerial: string; const ACaixa: TCaixaPOS);
    function CodCobDaForma(const AForma: string): string;
    property Porta: Integer read FPorta;
    { URL do QR: sempre o IPv4 atual da máquina, na porta do servidor. }
    property UrlPublica: string read GetUrlPublica;
    property ConfigPDV: string read FConfigPDV;
    property Segredo: string read FSegredo;
    property ChaveRegistro: string read FChaveRegistro;
    property ConexoesOracle: Integer read FConexoesOracle;
    { 0 = carga normal. >0 = no máximo N linhas por tabela no totem e no POS. Lido do PDV2030.ini. }
    property LimiteRegistrosCarga: Integer read FLimiteRegistrosCarga;
    property Arquivo: string read FArquivo;
    property ParametroCaixa: TStringList read FParametroCaixa;
  end;

implementation

const
  GAA_FLAG_INCLUDE_GATEWAYS = $0080;
  IF_TYPE_SOFTWARE_LOOPBACK = 24;
  IF_TYPE_TUNNEL = 131;

function NomeVirtual(const ANome: string): Boolean;
var
  N: string;
begin
  N := LowerCase(ANome);
  Result := N.Contains('vpn') or N.Contains('virtual') or N.Contains('bluetooth') or
    N.Contains('vmware') or N.Contains('hyper-v') or N.Contains('loopback') or
    N.Contains('vethernet') or N.Contains('docker');
end;

function Ipv4Util(const AIp: string): Boolean;
begin
  Result := (AIp <> '') and not AIp.StartsWith('127.') and not AIp.StartsWith('169.254.');
end;

function TextoIpv4(ASock: PSockAddrIn): string;
begin
  Result := Format('%d.%d.%d.%d', [
    ASock.sin_addr.S_un_b.s_b1, ASock.sin_addr.S_un_b.s_b2,
    ASock.sin_addr.S_un_b.s_b3, ASock.sin_addr.S_un_b.s_b4]);
end;

{ IPv4 da placa com rota padrão. Ignora loopback, APIPA, VPN e adaptador virtual. }
function IpLanAtual: string;
var
  Tam, Ret: ULONG;
  Buf: TBytes;
  Adaptador: PIP_ADAPTER_ADDRESSES;
  Uni: PIP_ADAPTER_UNICAST_ADDRESS;
  Ip, Reserva: string;
  TemGateway: Boolean;
begin
  Result := '';
  Reserva := '';
  Tam := 16 * 1024;
  SetLength(Buf, Tam);
  Ret := GetAdaptersAddresses(AF_INET, GAA_FLAG_INCLUDE_GATEWAYS, nil,
    PIP_ADAPTER_ADDRESSES(@Buf[0]), @Tam);
  if Ret = ERROR_BUFFER_OVERFLOW then
  begin
    SetLength(Buf, Tam);
    Ret := GetAdaptersAddresses(AF_INET, GAA_FLAG_INCLUDE_GATEWAYS, nil,
      PIP_ADAPTER_ADDRESSES(@Buf[0]), @Tam);
  end;
  if Ret <> NO_ERROR then
    Exit;

  Adaptador := PIP_ADAPTER_ADDRESSES(@Buf[0]);
  while Adaptador <> nil do
  begin
    if (Adaptador.OperStatus = IfOperStatusUp) and
       (Adaptador.IfType <> IF_TYPE_SOFTWARE_LOOPBACK) and
       (Adaptador.IfType <> IF_TYPE_TUNNEL) and
       not NomeVirtual(string(Adaptador.FriendlyName)) then
    begin
      TemGateway := Adaptador.FirstGatewayAddress <> nil;
      Uni := Adaptador.FirstUnicastAddress;
      while Uni <> nil do
      begin
        if (Uni.Address.lpSockaddr <> nil) and
           (Uni.Address.lpSockaddr.sa_family = AF_INET) then
        begin
          Ip := TextoIpv4(PSockAddrIn(Uni.Address.lpSockaddr));
          if Ipv4Util(Ip) then
          begin
            if TemGateway then
              Exit(Ip);
            if Reserva = '' then
              Reserva := Ip;
          end;
        end;
        Uni := Uni.Next;
      end;
    end;
    Adaptador := Adaptador.Next;
  end;
  Result := Reserva;
end;

function TApiConfig.GetUrlPublica: string;
var
  Ip: string;
begin
  Ip := IpLanAtual;
  if Ip = '' then
    Ip := '127.0.0.1';
  Result := Format('http://%s:%d', [Ip, FPorta]);
end;

constructor TApiConfig.Create(const AArquivo: string);
begin
  inherited Create;
  FArquivo := AArquivo;
  FArquivoVinculos := ChangeFileExt(AArquivo, '.vinculos.json');
  FArquivoCaixas := ChangeFileExt(AArquivo, '.caixas.json');
  FTerminais := TDictionary<string, TCaixaPOS>.Create;
  FCaixas := TDictionary<Integer, TCaixaPOS>.Create;
  FCobrancas := TDictionary<string, string>.Create;
  FParametroCaixa := TStringList.Create;
  FLock := TCriticalSection.Create;
end;

destructor TApiConfig.Destroy;
begin
  FLock.Free;
  FTerminais.Free;
  FCaixas.Free;
  FCobrancas.Free;
  FParametroCaixa.Free;
  inherited;
end;

class function TApiConfig.CarregarPadrao: TApiConfig;
begin
  Result := TApiConfig.Create(ChangeFileExt(ParamStr(0), '.ini'));
  try
    Result.Carregar;
  except
    Result.Free;
    raise;
  end;
end;

function TApiConfig.ParseCaixa(const AChave, AValor: string; out ACx: TCaixaPOS): Boolean;
var
  Partes: TArray<string>;
begin
  Result := False;
  ACx := Default(TCaixaPOS);
  Partes := Trim(AValor).Split([';']);
  if Length(Partes) < 3 then
    Exit;
  ACx.Serial := UpperCase(Trim(AChave));
  ACx.NumCx := StrToIntDef(Trim(Partes[0]), 0);
  ACx.NumCxFiscal := StrToIntDef(Trim(Partes[1]), 0);
  ACx.CodFilial := Trim(Partes[2]);
  ACx.Nome := '';
  ACx.Liberado := True;
  Result := (ACx.NumCx > 0) and (ACx.NumCxFiscal > 0) and (ACx.CodFilial <> '');
end;

procedure TApiConfig.CarregarCaixasIni(Ini: TMemIniFile);
var
  Chaves: TStringList;
  Chave, Valor: string;
  Cx: TCaixaPOS;
begin
  Chaves := TStringList.Create;
  try
    Ini.ReadSection('Caixas', Chaves);
    for Chave in Chaves do
    begin
      Valor := Trim(Ini.ReadString('Caixas', Chave, ''));
      if not ParseCaixa(Chave, Valor, Cx) then
        raise Exception.CreateFmt('[Caixas] %s=%s: use NUMCAIXA;NUMCXFISCAL;CODFILIAL.', [Chave, Valor]);
      Cx.Serial := '';
      Cx.Nome := Format('Caixa %d', [Cx.NumCx]);
      Cx.Liberado := True;
      if FCaixas.ContainsKey(Cx.NumCx) then
        raise Exception.CreateFmt('[Caixas] caixa %d repetido.', [Cx.NumCx]);
      FCaixas.Add(Cx.NumCx, Cx);
    end;
  finally
    Chaves.Free;
  end;
end;

procedure TApiConfig.CarregarCaixasJson;
var
  SL: TStringList;
  Arr: TJSONArray;
  O: TJSONObject;
  I: Integer;
  Cx: TCaixaPOS;
  V: TJSONValue;
begin
  if not FileExists(FArquivoCaixas) then
    Exit;
  SL := TStringList.Create;
  try
    SL.LoadFromFile(FArquivoCaixas, TEncoding.UTF8);
    if Trim(SL.Text) = '' then
      Exit;
    Arr := TJSONObject.ParseJSONValue(Trim(SL.Text)) as TJSONArray;
  finally
    SL.Free;
  end;
  if Arr = nil then
    Exit;
  try
    FCaixas.Clear;
    for I := 0 to Arr.Count - 1 do
    begin
      if not (Arr.Items[I] is TJSONObject) then
        Continue;
      O := TJSONObject(Arr.Items[I]);
      Cx := Default(TCaixaPOS);
      Cx.NumCx := StrToIntDef(O.GetValue('numcx').Value, 0);
      if O.GetValue('numcxfiscal') <> nil then
        Cx.NumCxFiscal := StrToIntDef(O.GetValue('numcxfiscal').Value, 0);
      if O.GetValue('codfilial') <> nil then
        Cx.CodFilial := Trim(O.GetValue('codfilial').Value);
      V := O.GetValue('nome');
      if V <> nil then
        Cx.Nome := Trim(V.Value);
      if Cx.Nome = '' then
        Cx.Nome := Format('Caixa %d', [Cx.NumCx]);
      V := O.GetValue('liberado');
      Cx.Liberado := (V = nil) or (V is TJSONTrue) or SameText(V.Value, 'true') or (V.Value = '1');
      if (Cx.NumCx <= 0) or (Cx.NumCxFiscal <= 0) or (Cx.CodFilial = '') then
        Continue;
      FCaixas.AddOrSetValue(Cx.NumCx, Cx);
    end;
  finally
    Arr.Free;
  end;
end;

procedure TApiConfig.SalvarCaixas;
var
  Arr: TJSONArray;
  O: TJSONObject;
  Par: TPair<Integer, TCaixaPOS>;
  SL: TStringList;
begin
  Arr := TJSONArray.Create;
  try
    for Par in FCaixas do
    begin
      O := TJSONObject.Create;
      O.AddPair('numcx', TJSONNumber.Create(Par.Value.NumCx));
      O.AddPair('numcxfiscal', TJSONNumber.Create(Par.Value.NumCxFiscal));
      O.AddPair('codfilial', Par.Value.CodFilial);
      O.AddPair('nome', Par.Value.Nome);
      O.AddPair('liberado', TJSONBool.Create(Par.Value.Liberado));
      Arr.AddElement(O);
    end;
    SL := TStringList.Create;
    try
      SL.Text := Arr.ToJSON;
      SL.SaveToFile(FArquivoCaixas, TEncoding.UTF8);
    finally
      SL.Free;
    end;
  finally
    Arr.Free;
  end;
end;

procedure TApiConfig.CarregarTerminaisIni(Ini: TMemIniFile);
var
  Chaves: TStringList;
  Chave, Valor: string;
  Cx: TCaixaPOS;
begin
  Chaves := TStringList.Create;
  try
    Ini.ReadSection('Terminais', Chaves);
    for Chave in Chaves do
    begin
      Valor := Trim(Ini.ReadString('Terminais', Chave, ''));
      if not ParseCaixa(Chave, Valor, Cx) then
        raise Exception.CreateFmt('[Terminais] %s=%s: use NUMCAIXA;NUMCXFISCAL;CODFILIAL.', [Chave, Valor]);
      FTerminais.AddOrSetValue(Cx.Serial, Cx);
      { Se [Caixas] estiver vazio, os terminais fixos também entram na lista do /setup. }
      if not FCaixas.ContainsKey(Cx.NumCx) then
      begin
        Cx.Serial := '';
        FCaixas.Add(Cx.NumCx, Cx);
      end;
    end;
  finally
    Chaves.Free;
  end;
end;

procedure TApiConfig.CarregarVinculos;
var
  S: string;
  Arr: TJSONArray;
  I: Integer;
  O: TJSONObject;
  Cx: TCaixaPOS;
  SL: TStringList;
begin
  if not FileExists(FArquivoVinculos) then
    Exit;
  SL := TStringList.Create;
  try
    SL.LoadFromFile(FArquivoVinculos, TEncoding.UTF8);
    S := Trim(SL.Text);
  finally
    SL.Free;
  end;
  if S = '' then
    Exit;
  Arr := TJSONObject.ParseJSONValue(S) as TJSONArray;
  if Arr = nil then
    Exit;
  try
    for I := 0 to Arr.Count - 1 do
    begin
      if not (Arr.Items[I] is TJSONObject) then
        Continue;
      O := TJSONObject(Arr.Items[I]);
      if (O.GetValue('serial') = nil) or (O.GetValue('numcx') = nil) then
        Continue;
      Cx := Default(TCaixaPOS);
      Cx.Serial := UpperCase(Trim(O.GetValue('serial').Value));
      Cx.NumCx := StrToIntDef(O.GetValue('numcx').Value, 0);
      if O.GetValue('numcxfiscal') <> nil then
        Cx.NumCxFiscal := StrToIntDef(O.GetValue('numcxfiscal').Value, 0);
      if O.GetValue('codfilial') <> nil then
        Cx.CodFilial := Trim(O.GetValue('codfilial').Value);
      if (Cx.Serial = '') or (Cx.NumCx <= 0) then
        Continue;
      FTerminais.AddOrSetValue(Cx.Serial, Cx);
      if not FCaixas.ContainsKey(Cx.NumCx) then
      begin
        Cx.Serial := '';
        FCaixas.Add(Cx.NumCx, Cx);
      end;
    end;
  finally
    Arr.Free;
  end;
end;

procedure TApiConfig.SalvarVinculos;
var
  Arr: TJSONArray;
  O: TJSONObject;
  Par: TPair<string, TCaixaPOS>;
  SL: TStringList;
begin
  Arr := TJSONArray.Create;
  try
    for Par in FTerminais do
    begin
      O := TJSONObject.Create;
      O.AddPair('serial', Par.Value.Serial);
      O.AddPair('numcx', TJSONNumber.Create(Par.Value.NumCx));
      O.AddPair('numcxfiscal', TJSONNumber.Create(Par.Value.NumCxFiscal));
      O.AddPair('codfilial', Par.Value.CodFilial);
      Arr.AddElement(O);
    end;
    SL := TStringList.Create;
    try
      SL.Text := Arr.ToJSON;
      SL.SaveToFile(FArquivoVinculos, TEncoding.UTF8);
    finally
      SL.Free;
    end;
  finally
    Arr.Free;
  end;
end;

procedure TApiConfig.ValidarUnicidade;
var
  PorCaixa, PorSerie: TDictionary<string, string>;
  Par: TPair<string, TCaixaPOS>;
  Outro, ChaveSerie: string;
begin
  PorCaixa := TDictionary<string, string>.Create;
  PorSerie := TDictionary<string, string>.Create;
  try
    for Par in FTerminais do
    begin
      if PorCaixa.TryGetValue(IntToStr(Par.Value.NumCx), Outro) and not SameText(Outro, Par.Key) then
        raise Exception.CreateFmt('Caixa %d usado por %s e %s.', [Par.Value.NumCx, Outro, Par.Key]);
      PorCaixa.AddOrSetValue(IntToStr(Par.Value.NumCx), Par.Key);
      ChaveSerie := Par.Value.CodFilial + '/' + IntToStr(Par.Value.NumCxFiscal);
      if PorSerie.TryGetValue(ChaveSerie, Outro) and not SameText(Outro, Par.Key) then
        raise Exception.CreateFmt('Série %d filial %s usada por %s e %s.',
          [Par.Value.NumCxFiscal, Par.Value.CodFilial, Outro, Par.Key]);
      PorSerie.AddOrSetValue(ChaveSerie, Par.Key);
    end;
  finally
    PorSerie.Free;
    PorCaixa.Free;
  end;
end;

function TextoIni(IniPref, IniAlt: TMemIniFile; const ASecao, AChave, APadrao: string): string;
begin
  if (IniPref <> nil) and IniPref.ValueExists(ASecao, AChave) then
    Result := IniPref.ReadString(ASecao, AChave, APadrao)
  else if (IniAlt <> nil) and IniAlt.ValueExists(ASecao, AChave) then
    Result := IniAlt.ReadString(ASecao, AChave, APadrao)
  else
    Result := APadrao;
end;

function InteiroIni(IniPref, IniAlt: TMemIniFile; const ASecao, AChave: string; APadrao: Integer): Integer;
begin
  Result := StrToIntDef(Trim(TextoIni(IniPref, IniAlt, ASecao, AChave, IntToStr(APadrao))), APadrao);
end;

procedure GarantirParametro(ALista: TStringList; const ANome, AValor: string);
begin
  if ALista.IndexOfName(ANome) < 0 then
    ALista.Add(ANome + '=' + AValor);
end;

procedure TApiConfig.Carregar;
var
  IniPDV, IniApi: TMemIniFile;
begin
  IniApi := nil;
  IniPDV := nil;
  if FileExists(FArquivo) then
    IniApi := TMemIniFile.Create(FArquivo, TEncoding.UTF8);
  try
    FConfigPDV := '';
    if IniApi <> nil then
      FConfigPDV := Trim(IniApi.ReadString('Servidor', 'ConfigPDV', ''));
    if FConfigPDV = '' then
      FConfigPDV := ExtractFilePath(FArquivo) + 'PDV2030.ini';
    if not FileExists(FConfigPDV) then
      raise Exception.CreateFmt('Arquivo de configuração não encontrado: %s', [FConfigPDV]);
    IniPDV := TMemIniFile.Create(FConfigPDV, TEncoding.UTF8);

    { Servidor, carga, cobranças, caixas e terminais ficam no PDV2030.ini.
      O PDV2030Api.ini antigo ainda é aceito se a chave não estiver no PDV2030.ini. }
    FPorta := InteiroIni(IniPDV, IniApi, 'Servidor', 'Porta', 9000);
    FSegredo := Trim(TextoIni(IniPDV, IniApi, 'Servidor', 'Segredo', ''));
    if Length(FSegredo) < 16 then
      raise Exception.Create('[Servidor] Segredo do PDV2030.ini precisa ter pelo menos 16 caracteres.');
    FChaveRegistro := Trim(TextoIni(IniPDV, IniApi, 'Servidor', 'ChaveRegistro', ''));
    FConexoesOracle := InteiroIni(IniPDV, IniApi, 'Servidor', 'ConexoesOracle', 10);
    if FConexoesOracle < 2 then
      FConexoesOracle := 2;
    FLimiteRegistrosCarga := InteiroIni(IniPDV, nil, 'Carga', 'LimiteRegistros', 0);
    if FLimiteRegistrosCarga < 0 then
      FLimiteRegistrosCarga := 0;

    FTerminais.Clear;
    FCaixas.Clear;
    if FileExists(FArquivoCaixas) then
      CarregarCaixasJson
    else
    begin
      CarregarCaixasIni(IniPDV);
      if (FCaixas.Count = 0) and (IniApi <> nil) then
        CarregarCaixasIni(IniApi);
      if FCaixas.Count > 0 then
        SalvarCaixas;
    end;
    if IniApi <> nil then
      CarregarTerminaisIni(IniApi);
    CarregarTerminaisIni(IniPDV);
    CarregarVinculos;
    ValidarUnicidade;

    FParametroCaixa.Clear;
    if IniApi <> nil then
      IniApi.ReadSectionValues('ParametroCaixa', FParametroCaixa);
    if FParametroCaixa.Count = 0 then
      IniPDV.ReadSectionValues('ParametroCaixa', FParametroCaixa);
    GarantirParametro(FParametroCaixa, 'TIPOIMP', 'E');
    GarantirParametro(FParametroCaixa, 'CODBANCO', '800');
    GarantirParametro(FParametroCaixa, 'SENHASANGSUPR', 'S');
    GarantirParametro(FParametroCaixa, 'VALORMAIORSANGRIA', '0');

    FCobrancas.Clear;
    FCobrancas.Add('DINHEIRO', TextoIni(IniPDV, IniApi, 'Cobrancas', 'Dinheiro', 'D'));
    FCobrancas.Add('CREDITO', TextoIni(IniPDV, IniApi, 'Cobrancas', 'Credito', 'CAR'));
    FCobrancas.Add('DEBITO', TextoIni(IniPDV, IniApi, 'Cobrancas', 'Debito', 'CAR'));
    FCobrancas.Add('VOUCHER', TextoIni(IniPDV, IniApi, 'Cobrancas', 'Voucher', 'TK'));
    FCobrancas.Add('PIX', TextoIni(IniPDV, IniApi, 'Cobrancas', 'Pix', 'PIX'));
  finally
    IniPDV.Free;
    IniApi.Free;
  end;
end;

function TApiConfig.CaixaDoTerminal(const ASerial: string; out ACaixa: TCaixaPOS): Boolean;
begin
  FLock.Enter;
  try
    Result := FTerminais.TryGetValue(UpperCase(Trim(ASerial)), ACaixa);
  finally
    FLock.Leave;
  end;
end;

function TApiConfig.CaixaPorNum(ANumCx: Integer; out ACaixa: TCaixaPOS): Boolean;
begin
  FLock.Enter;
  try
    Result := FCaixas.TryGetValue(ANumCx, ACaixa);
  finally
    FLock.Leave;
  end;
end;

function TApiConfig.SerialDoCaixa(ANumCx: Integer): string;
var
  Par: TPair<string, TCaixaPOS>;
begin
  Result := '';
  FLock.Enter;
  try
    for Par in FTerminais do
      if Par.Value.NumCx = ANumCx then
        Exit(Par.Key);
  finally
    FLock.Leave;
  end;
end;

function TApiConfig.ListarCaixas: TArray<TCaixaPOS>;
var
  Par: TPair<Integer, TCaixaPOS>;
  L: TList<TCaixaPOS>;
  I, J: Integer;
  Tmp: TCaixaPOS;
begin
  L := TList<TCaixaPOS>.Create;
  try
    FLock.Enter;
    try
      for Par in FCaixas do
        L.Add(Par.Value);
    finally
      FLock.Leave;
    end;
    { Ordena por NUMCAIXA. }
    for I := 0 to L.Count - 2 do
      for J := I + 1 to L.Count - 1 do
        if L[J].NumCx < L[I].NumCx then
        begin
          Tmp := L[I];
          L[I] := L[J];
          L[J] := Tmp;
        end;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

procedure TApiConfig.GarantirSerieLivre(ANumCx, ANumCxFiscal: Integer; const ACodFilial: string);
var
  Par: TPair<Integer, TCaixaPOS>;
  ChaveSerie: string;
begin
  ChaveSerie := ACodFilial + '/' + IntToStr(ANumCxFiscal);
  for Par in FCaixas do
  begin
    if (Par.Key <> ANumCx) and (Par.Value.CodFilial + '/' + IntToStr(Par.Value.NumCxFiscal) = ChaveSerie) then
      raise Exception.CreateFmt('A série %d da filial %s já está no caixa %d.',
        [ANumCxFiscal, ACodFilial, Par.Key]);
  end;
end;

procedure TApiConfig.GarantirCaixa(const ACaixa: TCaixaPOS);
var
  Cx: TCaixaPOS;
begin
  if ACaixa.NumCx <= 0 then
    raise Exception.Create('Caixa inválido.');
  FLock.Enter;
  try
    if FCaixas.TryGetValue(ACaixa.NumCx, Cx) then
    begin
      Cx.NumCxFiscal := ACaixa.NumCxFiscal;
      Cx.CodFilial := ACaixa.CodFilial;
      if Trim(ACaixa.Nome) <> '' then
        Cx.Nome := Trim(ACaixa.Nome);
      FCaixas.AddOrSetValue(Cx.NumCx, Cx);
    end
    else
    begin
      Cx := ACaixa;
      Cx.Serial := '';
      if Trim(Cx.Nome) = '' then
        Cx.Nome := Format('Caixa %d', [Cx.NumCx]);
      Cx.Liberado := True;
      FCaixas.Add(Cx.NumCx, Cx);
    end;
    SalvarCaixas;
  finally
    FLock.Leave;
  end;
end;

procedure TApiConfig.IncluirCaixa(const ACaixa: TCaixaPOS);
var
  Cx: TCaixaPOS;
begin
  Cx := ACaixa;
  Cx.Serial := '';
  if Cx.Nome = '' then
    Cx.Nome := Format('Caixa %d', [Cx.NumCx]);
  if (Cx.NumCx <= 0) or (Cx.NumCxFiscal <= 0) or (Cx.CodFilial = '') then
    raise Exception.Create('Informe NUMCAIXA, série NFC-e e filial.');
  FLock.Enter;
  try
    if FCaixas.ContainsKey(Cx.NumCx) then
      raise Exception.CreateFmt('Caixa %d já cadastrado.', [Cx.NumCx]);
    GarantirSerieLivre(Cx.NumCx, Cx.NumCxFiscal, Cx.CodFilial);
    FCaixas.Add(Cx.NumCx, Cx);
    SalvarCaixas;
  finally
    FLock.Leave;
  end;
end;

procedure TApiConfig.AlterarCaixa(ANumCx: Integer; const ANome, ACodFilial: string; ANumCxFiscal: Integer);
var
  Cx: TCaixaPOS;
begin
  FLock.Enter;
  try
    if not FCaixas.TryGetValue(ANumCx, Cx) then
      raise Exception.CreateFmt('Caixa %d não cadastrado.', [ANumCx]);
    if ANumCxFiscal <= 0 then
      raise Exception.Create('Série NFC-e inválida.');
    if Trim(ACodFilial) = '' then
      raise Exception.Create('Filial em branco.');
    GarantirSerieLivre(ANumCx, ANumCxFiscal, Trim(ACodFilial));
    Cx.NumCxFiscal := ANumCxFiscal;
    Cx.CodFilial := Trim(ACodFilial);
    if Trim(ANome) <> '' then
      Cx.Nome := Trim(ANome);
    FCaixas.AddOrSetValue(ANumCx, Cx);
    SalvarCaixas;
  finally
    FLock.Leave;
  end;
end;

procedure TApiConfig.DefinirLiberado(ANumCx: Integer; ALiberado: Boolean);
var
  Cx: TCaixaPOS;
begin
  FLock.Enter;
  try
    if not FCaixas.TryGetValue(ANumCx, Cx) then
      raise Exception.CreateFmt('Caixa %d não cadastrado.', [ANumCx]);
    Cx.Liberado := ALiberado;
    FCaixas.AddOrSetValue(ANumCx, Cx);
    SalvarCaixas;
  finally
    FLock.Leave;
  end;
end;

procedure TApiConfig.RemoverCaixa(ANumCx: Integer);
var
  Ser: string;
begin
  FLock.Enter;
  try
    if not FCaixas.ContainsKey(ANumCx) then
      raise Exception.CreateFmt('Caixa %d não cadastrado.', [ANumCx]);
    Ser := '';
    { SerialDoCaixa sem lock aninhado: busca direta. }
    for var Par in FTerminais do
      if Par.Value.NumCx = ANumCx then
      begin
        Ser := Par.Key;
        Break;
      end;
    if Ser <> '' then
      raise Exception.CreateFmt(
        'Caixa %d está ativo no aparelho %s. Desvincule antes de excluir.', [ANumCx, Ser]);
    FCaixas.Remove(ANumCx);
    SalvarCaixas;
  finally
    FLock.Leave;
  end;
end;

procedure TApiConfig.DesvincularCaixa(ANumCx: Integer);
var
  Remover: TList<string>;
  Par: TPair<string, TCaixaPOS>;
  S: string;
begin
  Remover := TList<string>.Create;
  FLock.Enter;
  try
    for Par in FTerminais do
      if Par.Value.NumCx = ANumCx then
        Remover.Add(Par.Key);
    if Remover.Count = 0 then
      raise Exception.CreateFmt('Caixa %d não tem aparelho vinculado.', [ANumCx]);
    for S in Remover do
      FTerminais.Remove(S);
    SalvarVinculos;
  finally
    FLock.Leave;
    Remover.Free;
  end;
end;

procedure TApiConfig.VincularTerminal(const ASerial: string; const ACaixa: TCaixaPOS);
{ QR assinado vale como autorização: libera o caixa se estiver bloqueado, remove vínculo
  antigo do mesmo caixa ou do mesmo serial e grava o aparelho novo. Sem isso o POS
  falhava com 409 ao reler o QR (teste / troca de aparelho). }
var
  Ser, Outro: string;
  Cx, Slot: TCaixaPOS;
  Par: TPair<string, TCaixaPOS>;
  Remover: TList<string>;
begin
  Ser := UpperCase(Trim(ASerial));
  if Ser = '' then
    raise Exception.Create('Número de série do aparelho em branco.');
  Cx := ACaixa;
  Cx.Serial := Ser;
  Remover := TList<string>.Create;
  FLock.Enter;
  try
    if not FCaixas.TryGetValue(Cx.NumCx, Slot) then
      raise Exception.CreateFmt('Caixa %d não cadastrado no servidor.', [Cx.NumCx]);
    if not Slot.Liberado then
    begin
      Slot.Liberado := True;
      FCaixas.AddOrSetValue(Slot.NumCx, Slot);
      SalvarCaixas;
    end;
    for Par in FTerminais do
    begin
      if (Par.Value.NumCx = Cx.NumCx) and not SameText(Par.Key, Ser) then
        Remover.Add(Par.Key);
      if SameText(Par.Key, Ser) and (Par.Value.NumCx <> Cx.NumCx) then
        Remover.Add(Par.Key);
    end;
    for Outro in Remover do
      FTerminais.Remove(Outro);
    Cx.Nome := Slot.Nome;
    Cx.Liberado := True;
    FTerminais.AddOrSetValue(Ser, Cx);
    SalvarVinculos;
  finally
    FLock.Leave;
    Remover.Free;
  end;
end;

function TApiConfig.CodCobDaForma(const AForma: string): string;
begin
  if not FCobrancas.TryGetValue(UpperCase(Trim(AForma)), Result) then
    Result := '';
end;

end.
