unit uApi.Config;

{ Configuração do servidor da API (PDV2030Api.ini, na pasta do executável).

  O servidor não tem banco próprio: cada smart POS é um caixa com o próprio SQLite. Aqui só fica quem é
  cada aparelho (número de série → caixa do WinThor) e o .ini do PDV com o Oracle e a NFC-e da loja.

  [Servidor]
  Porta=9000
  ConfigPDV=C:\PDV2030Api\PDV2030.ini
  ; Segredo para assinar o token dos aparelhos. Troque por um texto longo e aleatório.
  Segredo=troque-este-texto
  ; Conexões Oracle no pool (cada requisição usa uma e devolve).
  ConexoesOracle=10
  ; Chave que o técnico digita uma vez no POS para registrar o aparelho (vazio = não pede).
  ChaveRegistro=

  [Cobrancas]
  Dinheiro=D
  Credito=CAR
  Debito=CAR
  Voucher=TK
  Pix=PIX

  [ParametroCaixa]
  ; Colunas do PARAMETRO que no caixa Windows vêm do GDB instalado e não do WinThor (valem para todos os
  ; POS). O resto do PARAMETRO sai do PCFILIAL/PARAMFILIAL, como no F5.
  CODBANCO=800
  SENHASANGSUPR=S

  [Terminais]
  ; número de série do POS = NUMCAIXA;NUMCXFISCAL;CODFILIAL
  ; NUMCAIXA é a linha do PCCAIXA do WinThor (um caixa por POS) e NUMCXFISCAL a série da NFC-e.
  6C123456=801;801;1 }

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, System.Generics.Collections;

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
    FPorta: Integer;
    FConfigPDV: string;
    FSegredo: string;
    FChaveRegistro: string;
    FConexoesOracle: Integer;
    FTerminais: TDictionary<string, TCaixaPOS>;
    FCobrancas: TDictionary<string, string>;
    FParametroCaixa: TStringList;
  public
    constructor Create(const AArquivo: string);
    destructor Destroy; override;
    class function CarregarPadrao: TApiConfig;
    procedure Carregar;
    function CaixaDoTerminal(const ASerial: string; out ACaixa: TCaixaPOS): Boolean;
    { CODCOB da forma de pagamento do POS (dinheiro, credito, debito, voucher, pix). '' = não configurada. }
    function CodCobDaForma(const AForma: string): string;
    property Porta: Integer read FPorta;
    property ConfigPDV: string read FConfigPDV;
    property Segredo: string read FSegredo;
    property ChaveRegistro: string read FChaveRegistro;
    property ConexoesOracle: Integer read FConexoesOracle;
    property Arquivo: string read FArquivo;
    { Nome=Valor do [ParametroCaixa]. }
    property ParametroCaixa: TStringList read FParametroCaixa;
  end;

implementation

constructor TApiConfig.Create(const AArquivo: string);
begin
  inherited Create;
  FArquivo := AArquivo;
  FTerminais := TDictionary<string, TCaixaPOS>.Create;
  FCobrancas := TDictionary<string, string>.Create;
  FParametroCaixa := TStringList.Create;
end;

destructor TApiConfig.Destroy;
begin
  FTerminais.Free;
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

procedure TApiConfig.Carregar;
var
  Ini: TMemIniFile;
  Chaves: TStringList;
  Chave, Valor, Outro: string;
  Partes: TArray<string>;
  Cx: TCaixaPOS;
  PorCaixa, PorSerie: TDictionary<string, string>;
begin
  if not FileExists(FArquivo) then
    raise Exception.CreateFmt('Arquivo de configuração não encontrado: %s', [FArquivo]);
  Ini := TMemIniFile.Create(FArquivo, TEncoding.UTF8);
  Chaves := TStringList.Create;
  PorCaixa := TDictionary<string, string>.Create;
  PorSerie := TDictionary<string, string>.Create;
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

    FTerminais.Clear;
    Ini.ReadSection('Terminais', Chaves);
    for Chave in Chaves do
    begin
      Valor := Trim(Ini.ReadString('Terminais', Chave, ''));
      Partes := Valor.Split([';']);
      if Length(Partes) < 3 then
        raise Exception.CreateFmt('[Terminais] %s=%s: use NUMCAIXA;NUMCXFISCAL;CODFILIAL.', [Chave, Valor]);
      Cx := Default(TCaixaPOS);
      Cx.Serial := UpperCase(Trim(Chave));
      Cx.NumCx := StrToIntDef(Trim(Partes[0]), 0);
      Cx.NumCxFiscal := StrToIntDef(Trim(Partes[1]), 0);
      Cx.CodFilial := Trim(Partes[2]);
      if (Cx.NumCx <= 0) or (Cx.NumCxFiscal <= 0) or (Cx.CodFilial = '') then
        raise Exception.CreateFmt('[Terminais] %s=%s: caixa, série ou filial inválidos.', [Chave, Valor]);
      { Um caixa por POS: dois aparelhos no mesmo NUMCAIXA ou na mesma série numerariam as mesmas notas. }
      if PorCaixa.TryGetValue(IntToStr(Cx.NumCx), Outro) then
        raise Exception.CreateFmt('[Terminais] %s e %s usam o mesmo caixa %d.', [Outro, Chave, Cx.NumCx]);
      if PorSerie.TryGetValue(Cx.CodFilial + '/' + IntToStr(Cx.NumCxFiscal), Outro) then
        raise Exception.CreateFmt('[Terminais] %s e %s usam a mesma série %d na filial %s.',
          [Outro, Chave, Cx.NumCxFiscal, Cx.CodFilial]);
      PorCaixa.Add(IntToStr(Cx.NumCx), Chave);
      PorSerie.Add(Cx.CodFilial + '/' + IntToStr(Cx.NumCxFiscal), Chave);
      FTerminais.AddOrSetValue(Cx.Serial, Cx);
    end;

    FParametroCaixa.Clear;
    Ini.ReadSectionValues('ParametroCaixa', FParametroCaixa);

    FCobrancas.Clear;
    FCobrancas.Add('DINHEIRO', Ini.ReadString('Cobrancas', 'Dinheiro', 'D'));
    FCobrancas.Add('CREDITO', Ini.ReadString('Cobrancas', 'Credito', 'CAR'));
    FCobrancas.Add('DEBITO', Ini.ReadString('Cobrancas', 'Debito', 'CAR'));
    FCobrancas.Add('VOUCHER', Ini.ReadString('Cobrancas', 'Voucher', 'TK'));
    FCobrancas.Add('PIX', Ini.ReadString('Cobrancas', 'Pix', 'PIX'));
  finally
    PorSerie.Free;
    PorCaixa.Free;
    Chaves.Free;
    Ini.Free;
  end;
end;

function TApiConfig.CaixaDoTerminal(const ASerial: string; out ACaixa: TCaixaPOS): Boolean;
begin
  Result := FTerminais.TryGetValue(UpperCase(Trim(ASerial)), ACaixa);
end;

function TApiConfig.CodCobDaForma(const AForma: string): string;
begin
  if not FCobrancas.TryGetValue(UpperCase(Trim(AForma)), Result) then
    Result := '';
end;

end.
