unit uApi.Config;

{ Configuração do servidor da API (PDV2030Api.ini, na pasta do executável).

  [Servidor]
  Porta=9000
  ; .ini do PDV com Oracle, NFC-e, VersaoRotina etc. (mesmo formato do PDV2030.ini do caixa Windows).
  ConfigPDV=C:\PDV2030Api\PDV2030.ini

  [Cobrancas]
  ; CODCOB (tabela COBRANCA) usado para cada forma de pagamento do POS
  Dinheiro=D
  Credito=CAR
  Debito=CAR
  Voucher=TK
  Pix=PIX

  [Terminais]
  ; número de série do smart POS = banco Firebird daquele caixa (um GDB por terminal, mesmo schema do 2030)
  6C123456=C:\PDV2030Api\database\CX803.GDB

  Cada terminal é um caixa (PARAMETRO.NUMCX próprio). O banco do terminal é preparado como o de um caixa
  Windows: cópia do TSD_DADOS.GDB com o PARAMETRO do caixa e a carga F5 em dia. }

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, System.Generics.Collections;

type
  TApiConfig = class
  private
    FArquivo: string;
    FPorta: Integer;
    FConfigPDV: string;
    FTerminais: TDictionary<string, string>;
    FCobrancas: TDictionary<string, string>;
  public
    constructor Create(const AArquivo: string);
    destructor Destroy; override;
    class function CarregarPadrao: TApiConfig;
    procedure Carregar;
    { Banco Firebird do terminal. Falso quando o número de série não está cadastrado. }
    function BancoDoTerminal(const ASerial: string; out ABanco: string): Boolean;
    { CODCOB da forma de pagamento do POS (dinheiro, credito, debito, voucher, pix). '' = não configurada. }
    function CodCobDaForma(const AForma: string): string;
    property Porta: Integer read FPorta;
    property ConfigPDV: string read FConfigPDV;
    property Arquivo: string read FArquivo;
  end;

implementation

constructor TApiConfig.Create(const AArquivo: string);
begin
  inherited Create;
  FArquivo := AArquivo;
  FTerminais := TDictionary<string, string>.Create;
  FCobrancas := TDictionary<string, string>.Create;
end;

destructor TApiConfig.Destroy;
begin
  FTerminais.Free;
  FCobrancas.Free;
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
  Chave, Banco, Outro: string;
  Bancos: TDictionary<string, string>;
begin
  if not FileExists(FArquivo) then
    raise Exception.CreateFmt('Arquivo de configuração não encontrado: %s', [FArquivo]);
  Ini := TMemIniFile.Create(FArquivo, TEncoding.UTF8);
  Chaves := TStringList.Create;
  try
    FPorta := Ini.ReadInteger('Servidor', 'Porta', 9000);
    FConfigPDV := Ini.ReadString('Servidor', 'ConfigPDV', '');
    if FConfigPDV = '' then
      FConfigPDV := ExtractFilePath(FArquivo) + 'PDV2030.ini';
    FTerminais.Clear;
    Ini.ReadSection('Terminais', Chaves);
    Bancos := TDictionary<string, string>.Create;
    try
      for Chave in Chaves do
      begin
        Banco := Trim(Ini.ReadString('Terminais', Chave, ''));
        { Cada POS é um caixa: dois terminais no mesmo GDB disputariam PARAMETRO.PROXNUMAUX e o
          mesmo NUMCX/série. }
        if Bancos.TryGetValue(UpperCase(Banco), Outro) then
          raise Exception.CreateFmt('[Terminais] %s e %s apontam para o mesmo banco %s. Cada POS precisa do seu GDB (um caixa por terminal).',
            [Outro, Chave, Banco]);
        Bancos.Add(UpperCase(Banco), Chave);
        FTerminais.AddOrSetValue(UpperCase(Trim(Chave)), Banco);
      end;
    finally
      Bancos.Free;
    end;
    FCobrancas.Clear;
    FCobrancas.Add('DINHEIRO', Ini.ReadString('Cobrancas', 'Dinheiro', 'D'));
    FCobrancas.Add('CREDITO', Ini.ReadString('Cobrancas', 'Credito', 'CAR'));
    FCobrancas.Add('DEBITO', Ini.ReadString('Cobrancas', 'Debito', 'CAR'));
    FCobrancas.Add('VOUCHER', Ini.ReadString('Cobrancas', 'Voucher', 'TK'));
    FCobrancas.Add('PIX', Ini.ReadString('Cobrancas', 'Pix', 'PIX'));
  finally
    Chaves.Free;
    Ini.Free;
  end;
end;

function TApiConfig.BancoDoTerminal(const ASerial: string; out ABanco: string): Boolean;
begin
  Result := FTerminais.TryGetValue(UpperCase(Trim(ASerial)), ABanco) and (ABanco <> '');
end;

function TApiConfig.CodCobDaForma(const AForma: string): string;
begin
  if not FCobrancas.TryGetValue(UpperCase(Trim(AForma)), Result) then
    Result := '';
end;

end.
