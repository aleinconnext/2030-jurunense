unit uApi.Config;

{ Configuração do servidor da API (PDV2030Api.ini, na pasta do executável).

  O servidor não tem banco próprio: cada smart POS é um caixa com o próprio SQLite. Aqui só fica quem é
  cada aparelho (número de série → caixa do WinThor) e o .ini do PDV com o Oracle e a NFC-e da loja.

  [Servidor]
  Porta=9000
  UrlPublica=http://10.1.119.21:9000
  ConfigPDV=...\PDV2030.ini
  Segredo=...
  ChaveRegistro=
  ConexoesOracle=10

  [Caixas]
  ; Caixas que podem ser provisionados pelo QR em /setup (NUMCAIXA;NUMCXFISCAL;CODFILIAL)
  801=801;801;8

  [Terminais]
  ; Opcional: vínculo fixo serial → caixa (além dos criados ao ler o QR, em .vinculos.json)
  SIMULADOR-01=801;801;8 }

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, System.Generics.Collections, System.SyncObjs,
  System.JSON, System.StrUtils;

type
  TCaixaPOS = record
    Serial: string;
    NumCx: Integer;
    NumCxFiscal: Integer;
    CodFilial: string;
  end;

  TApiConfig = class
  private
    FArquivo: string;
    FArquivoVinculos: string;
    FPorta: Integer;
    FUrlPublica: string;
    FConfigPDV: string;
    FSegredo: string;
    FChaveRegistro: string;
    FConexoesOracle: Integer;
    FTerminais: TDictionary<string, TCaixaPOS>;
    FCaixas: TDictionary<Integer, TCaixaPOS>;
    FCobrancas: TDictionary<string, string>;
    FParametroCaixa: TStringList;
    FLock: TCriticalSection;
    procedure CarregarCaixas(Ini: TMemIniFile);
    procedure CarregarTerminaisIni(Ini: TMemIniFile);
    procedure CarregarVinculos;
    procedure SalvarVinculos;
    procedure ValidarUnicidade;
    function ParseCaixa(const AChave, AValor: string; out ACx: TCaixaPOS): Boolean;
  public
    constructor Create(const AArquivo: string);
    destructor Destroy; override;
    class function CarregarPadrao: TApiConfig;
    procedure Carregar;
    function CaixaDoTerminal(const ASerial: string; out ACaixa: TCaixaPOS): Boolean;
    function CaixaPorNum(ANumCx: Integer; out ACaixa: TCaixaPOS): Boolean;
    function SerialDoCaixa(ANumCx: Integer): string;
    function ListarCaixas: TArray<TCaixaPOS>;
    { Associa o serial do aparelho ao caixa (QR). Persiste em .vinculos.json. }
    procedure VincularTerminal(const ASerial: string; const ACaixa: TCaixaPOS);
    function CodCobDaForma(const AForma: string): string;
    property Porta: Integer read FPorta;
    property UrlPublica: string read FUrlPublica;
    property ConfigPDV: string read FConfigPDV;
    property Segredo: string read FSegredo;
    property ChaveRegistro: string read FChaveRegistro;
    property ConexoesOracle: Integer read FConexoesOracle;
    property Arquivo: string read FArquivo;
    property ParametroCaixa: TStringList read FParametroCaixa;
  end;

implementation

constructor TApiConfig.Create(const AArquivo: string);
begin
  inherited Create;
  FArquivo := AArquivo;
  FArquivoVinculos := ChangeFileExt(AArquivo, '.vinculos.json');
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
  Result := (ACx.NumCx > 0) and (ACx.NumCxFiscal > 0) and (ACx.CodFilial <> '');
end;

procedure TApiConfig.CarregarCaixas(Ini: TMemIniFile);
var
  Chaves: TStringList;
  Chave, Valor: string;
  Cx: TCaixaPOS;
begin
  FCaixas.Clear;
  Chaves := TStringList.Create;
  try
    Ini.ReadSection('Caixas', Chaves);
    for Chave in Chaves do
    begin
      Valor := Trim(Ini.ReadString('Caixas', Chave, ''));
      if not ParseCaixa(Chave, Valor, Cx) then
        raise Exception.CreateFmt('[Caixas] %s=%s: use NUMCAIXA;NUMCXFISCAL;CODFILIAL.', [Chave, Valor]);
      Cx.Serial := '';
      if FCaixas.ContainsKey(Cx.NumCx) then
        raise Exception.CreateFmt('[Caixas] caixa %d repetido.', [Cx.NumCx]);
      FCaixas.Add(Cx.NumCx, Cx);
    end;
  finally
    Chaves.Free;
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

procedure TApiConfig.Carregar;
var
  Ini: TMemIniFile;
begin
  if not FileExists(FArquivo) then
    raise Exception.CreateFmt('Arquivo de configuração não encontrado: %s', [FArquivo]);
  Ini := TMemIniFile.Create(FArquivo, TEncoding.UTF8);
  try
    FPorta := Ini.ReadInteger('Servidor', 'Porta', 9000);
    FConfigPDV := Ini.ReadString('Servidor', 'ConfigPDV', '');
    if FConfigPDV = '' then
      FConfigPDV := ExtractFilePath(FArquivo) + 'PDV2030.ini';
    FSegredo := Trim(Ini.ReadString('Servidor', 'Segredo', ''));
    if Length(FSegredo) < 16 then
      raise Exception.Create('[Servidor] Segredo do PDV2030Api.ini precisa ter pelo menos 16 caracteres.');
    FChaveRegistro := Trim(Ini.ReadString('Servidor', 'ChaveRegistro', ''));
    FConexoesOracle := Ini.ReadInteger('Servidor', 'ConexoesOracle', 10);
    if FConexoesOracle < 2 then
      FConexoesOracle := 2;
    FUrlPublica := Trim(Ini.ReadString('Servidor', 'UrlPublica', ''));
    if FUrlPublica = '' then
      FUrlPublica := Format('http://127.0.0.1:%d', [FPorta]);
    if FUrlPublica.EndsWith('/') then
      FUrlPublica := Copy(FUrlPublica, 1, Length(FUrlPublica) - 1);

    FTerminais.Clear;
    CarregarCaixas(Ini);
    CarregarTerminaisIni(Ini);
    CarregarVinculos;
    ValidarUnicidade;

    FParametroCaixa.Clear;
    Ini.ReadSectionValues('ParametroCaixa', FParametroCaixa);

    FCobrancas.Clear;
    FCobrancas.Add('DINHEIRO', Ini.ReadString('Cobrancas', 'Dinheiro', 'D'));
    FCobrancas.Add('CREDITO', Ini.ReadString('Cobrancas', 'Credito', 'CAR'));
    FCobrancas.Add('DEBITO', Ini.ReadString('Cobrancas', 'Debito', 'CAR'));
    FCobrancas.Add('VOUCHER', Ini.ReadString('Cobrancas', 'Voucher', 'TK'));
    FCobrancas.Add('PIX', Ini.ReadString('Cobrancas', 'Pix', 'PIX'));
  finally
    Ini.Free;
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

procedure TApiConfig.VincularTerminal(const ASerial: string; const ACaixa: TCaixaPOS);
var
  Ser, Outro: string;
  Cx, Existente: TCaixaPOS;
  Par: TPair<string, TCaixaPOS>;
begin
  Ser := UpperCase(Trim(ASerial));
  if Ser = '' then
    raise Exception.Create('Número de série do aparelho em branco.');
  Cx := ACaixa;
  Cx.Serial := Ser;
  FLock.Enter;
  try
    Outro := '';
    for Par in FTerminais do
      if (Par.Value.NumCx = Cx.NumCx) and not SameText(Par.Key, Ser) then
      begin
        Outro := Par.Key;
        Break;
      end;
    if Outro <> '' then
      raise Exception.CreateFmt(
        'O caixa %d já está vinculado ao aparelho %s. Remova o vínculo em %s ou use outro caixa.',
        [Cx.NumCx, Outro, ExtractFileName(FArquivoVinculos)]);
    if FTerminais.TryGetValue(Ser, Existente) and (Existente.NumCx <> Cx.NumCx) then
      raise Exception.CreateFmt(
        'O aparelho %s já está no caixa %d. Apague o vínculo antigo antes de mudar de caixa.',
        [Ser, Existente.NumCx]);
    FTerminais.AddOrSetValue(Ser, Cx);
    if not FCaixas.ContainsKey(Cx.NumCx) then
    begin
      Cx.Serial := '';
      FCaixas.Add(Cx.NumCx, Cx);
    end;
    SalvarVinculos;
  finally
    FLock.Leave;
  end;
end;

function TApiConfig.CodCobDaForma(const AForma: string): string;
begin
  if not FCobrancas.TryGetValue(UpperCase(Trim(AForma)), Result) then
    Result := '';
end;

end.
