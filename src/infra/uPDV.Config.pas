unit uPDV.Config;

{ Configuração do PDV lida de PDV2030.ini (mesma pasta do executável).
  Modelo: config/PDV2030.ini.example. O .ini real não é versionado. }

interface

uses
  System.SysUtils, System.IniFiles, uPDV.Infra.VendorLib;

const
  { PCNFSAID.VERSAOROTINA no Oracle tem 20 chars — não ultrapassar. }
  VERSAO_ROTINA_PADRAO = 'PDV2030-JURUNENSE0.3';

type
  TModoSenha = (msTextoPlano, msSemValidacao);

  { Seção [NFCe] do .ini. Certificado/CSC nunca vão para o git — só no PDV2030.ini local. }
  TConfigNFCe = record
    Habilitado: Boolean;
    Ambiente: string;          // 'H' ou 'P'; vazio = usa PARAMETRO.AMBIENTE
    Certificado: string;       // caminho .pfx
    SenhaCertificado: string;
    IdCSC: string;
    CSC: string;
    Serie: Integer;            // 0 = usar NUMCXFISCAL
    PathSchemas: string;
    PathXML: string;
    PathPDF: string;
    SSLLib: Integer;
    Timeout: Integer;
    ImprimirDANFE: Boolean;
    function ProntoParaEmitir: Boolean;
    function ResumoStatus: string;
  end;

  TPDVConfig = class
  private
    FArquivo: string;
  public
    FbServidor: string;
    FbPorta: Integer;
    FbBanco: string;
    FbUsuario: string;
    FbSenha: string;
    FbVendorLib: string;

    OraBanco: string;
    OraUsuario: string;
    OraSenha: string;
    OraVendorLib: string;
    { Aviso da resolução automática do oci.dll (vazio se o .ini já estava ok). }
    OraVendorLibAviso: string;
    FbVendorLibAviso: string;

    ModoSenha: TModoSenha;
    DiasPedidosVA: Integer;
    { Senha ADM do login F2 (BuscaSenhaADM do 2030; padrão PCINF1979). }
    SenhaADM: string;
    { Diretório de atualização da rotina (campo da tela Conf.Senha). }
    DirAtualizacao: string;
    { Gravado em NFSAID/PCNFSAID/PCPEDC.VERSAOROTINA. O 2030 grava 'PCINF2030MG.BIN <versão>'. }
    VersaoRotina: string;
    NFCe: TConfigNFCe;

    constructor Create(const AArquivo: string);
    class function CarregarPadrao: TPDVConfig;
    procedure Carregar;
    { Localiza oci.dll/fbclient.dll 32-bit se o caminho do .ini não servir neste PC. }
    procedure ResolverVendorLibs;
    { Persiste [Oracle] + SenhaADM/DirAtualizacao no .ini (F2 Conf.Senha). }
    procedure SalvarOracleESenhaADM;
    { Grava VendorLib resolvido (Oracle/Firebird) no .ini. }
    procedure SalvarVendorLibs;
    property Arquivo: string read FArquivo;
  end;

implementation

function TConfigNFCe.ProntoParaEmitir: Boolean;
begin
  Result := Habilitado and
    (Trim(Certificado) <> '') and FileExists(Certificado) and
    (Trim(SenhaCertificado) <> '') and
    (Trim(IdCSC) <> '') and (Trim(CSC) <> '') and
    (Trim(PathSchemas) <> '') and DirectoryExists(PathSchemas);
end;

function TConfigNFCe.ResumoStatus: string;
begin
  if not Habilitado then
    Exit('NFC-e desabilitada no .ini (Habilitado=N).');
  if Trim(Certificado) = '' then
    Exit('Informe o caminho do certificado A1 (.pfx) em [NFCe] Certificado.');
  if not FileExists(Certificado) then
    Exit('Certificado A1 não encontrado: ' + Certificado);
  if Trim(SenhaCertificado) = '' then
    Exit('Informe SenhaCertificado no .ini.');
  if (Trim(IdCSC) = '') or (Trim(CSC) = '') then
    Exit('Informe IdCSC e CSC (token SEFAZ-PA) no .ini.');
  if (Trim(PathSchemas) = '') or (not DirectoryExists(PathSchemas)) then
    Exit('PathSchemas inválido (pasta dos XSD da NFe do ACBr).');
  Result := 'Pronto para emitir NFC-e (homologação/produção conforme Ambiente).';
end;

constructor TPDVConfig.Create(const AArquivo: string);
begin
  inherited Create;
  FArquivo := AArquivo;
end;

class function TPDVConfig.CarregarPadrao: TPDVConfig;
begin
  Result := TPDVConfig.Create(ChangeFileExt(ParamStr(0), '.ini'));
  try
    Result.Carregar;
  except
    Result.Free;
    raise;
  end;
end;

procedure TPDVConfig.Carregar;
var
  Ini: TMemIniFile;
  S: string;
begin
  if not FileExists(FArquivo) then
    raise Exception.CreateFmt('Arquivo de configuração não encontrado: %s'#13#10 +
      'Copie config\PDV2030.ini.example para esse caminho e ajuste.', [FArquivo]);

  Ini := TMemIniFile.Create(FArquivo);
  try
    FbServidor  := Ini.ReadString('Firebird', 'Servidor', 'localhost');
    FbPorta     := Ini.ReadInteger('Firebird', 'Porta', 3050);
    FbBanco     := Ini.ReadString('Firebird', 'Banco', '');
    FbUsuario   := Ini.ReadString('Firebird', 'Usuario', 'SYSDBA');
    FbSenha     := Ini.ReadString('Firebird', 'Senha', '');
    FbVendorLib := Ini.ReadString('Firebird', 'VendorLib', '');

    OraBanco     := Ini.ReadString('Oracle', 'Banco', '');
    OraUsuario   := Ini.ReadString('Oracle', 'Usuario', '');
    OraSenha     := Ini.ReadString('Oracle', 'Senha', '');
    OraVendorLib := Ini.ReadString('Oracle', 'VendorLib', '');

    S := UpperCase(Ini.ReadString('PDV', 'ModoSenha', 'TextoPlano'));
    if S = 'SEMVALIDACAO' then
      ModoSenha := msSemValidacao
    else
      ModoSenha := msTextoPlano;
    DiasPedidosVA := Ini.ReadInteger('PDV', 'DiasPedidosVA', 30);
    { Mesmo padrão do BuscaSenhaADM do 2030 (PCINF1979). }
    SenhaADM := UpperCase(Trim(Ini.ReadString('PDV', 'SenhaADM', 'PCINF1979')));
    if SenhaADM = '' then
      SenhaADM := 'PCINF1979';
    DirAtualizacao := Trim(Ini.ReadString('PDV', 'DirAtualizacao', ''));
    { PCPEDC aceita 40; PCNFSAID só 20 — o gravaonline corta em 20 no INSERT da nota. }
    VersaoRotina := Copy(Ini.ReadString('WinThor', 'VersaoRotina', VERSAO_ROTINA_PADRAO), 1, 40);

    NFCe.Habilitado := SameText(Ini.ReadString('NFCe', 'Habilitado', 'N'), 'S');
    NFCe.Ambiente := UpperCase(Trim(Ini.ReadString('NFCe', 'Ambiente', 'H')));
    NFCe.Certificado := Trim(Ini.ReadString('NFCe', 'Certificado', ''));
    NFCe.SenhaCertificado := Ini.ReadString('NFCe', 'SenhaCertificado', '');
    NFCe.IdCSC := Trim(Ini.ReadString('NFCe', 'IdCSC', ''));
    NFCe.CSC := Trim(Ini.ReadString('NFCe', 'CSC', ''));
    NFCe.Serie := Ini.ReadInteger('NFCe', 'Serie', 0);
    NFCe.PathSchemas := Trim(Ini.ReadString('NFCe', 'PathSchemas',
      'D:\Delphi\componentes\ACBrLib\Exemplos\ACBrDFe\Schemas\NFe'));
    NFCe.PathXML := Trim(Ini.ReadString('NFCe', 'PathXML', ''));
    NFCe.PathPDF := Trim(Ini.ReadString('NFCe', 'PathPDF', ''));
    NFCe.SSLLib := Ini.ReadInteger('NFCe', 'SSLLib', 4);
    NFCe.Timeout := Ini.ReadInteger('NFCe', 'Timeout', 30000);
    NFCe.ImprimirDANFE := SameText(Ini.ReadString('NFCe', 'ImprimirDANFE', 'N'), 'S');
    if NFCe.PathXML = '' then
      NFCe.PathXML := IncludeTrailingPathDelimiter(ExtractFilePath(FArquivo)) + 'nfce\xml';
    if NFCe.PathPDF = '' then
      NFCe.PathPDF := IncludeTrailingPathDelimiter(ExtractFilePath(FArquivo)) + 'nfce\pdf';

    ResolverVendorLibs;
  finally
    Ini.Free;
  end;
end;

procedure TPDVConfig.ResolverVendorLibs;
var
  Resolvido: string;
  Mudou: Boolean;
begin
  Mudou := False;

  Resolvido := ResolverOracleVendorLib(OraVendorLib, OraVendorLibAviso);
  if Trim(Resolvido) <> '' then
  begin
    if not SameText(Resolvido, OraVendorLib) then
      Mudou := True;
    OraVendorLib := Resolvido;
    GarantirPastaNoPath(ExtractFilePath(OraVendorLib));
  end;

  Resolvido := ResolverFirebirdVendorLib(FbVendorLib, FbVendorLibAviso);
  if Trim(Resolvido) <> '' then
  begin
    if not SameText(Resolvido, FbVendorLib) then
      Mudou := True;
    FbVendorLib := Resolvido;
    GarantirPastaNoPath(ExtractFilePath(FbVendorLib));
  end;

  { Atualiza o .ini neste PC para a próxima abertura não depender do caminho antigo. }
  if Mudou then
  try
    SalvarVendorLibs;
  except
    { Sem permissão de escrita na pasta do .exe: segue com o caminho em memória. }
  end;
end;

procedure TPDVConfig.SalvarVendorLibs;
var
  Ini: TMemIniFile;
begin
  Ini := TMemIniFile.Create(FArquivo);
  try
    { Nomes relativos: as DLLs ficam sempre na pasta do .exe. }
    if Trim(OraVendorLib) <> '' then
      Ini.WriteString('Oracle', 'VendorLib', ExtractFileName(OraVendorLib));
    if Trim(FbVendorLib) <> '' then
      Ini.WriteString('Firebird', 'VendorLib', ExtractFileName(FbVendorLib));
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

procedure TPDVConfig.SalvarOracleESenhaADM;
var
  Ini: TMemIniFile;
begin
  Ini := TMemIniFile.Create(FArquivo);
  try
    Ini.WriteString('Oracle', 'Banco', OraBanco);
    Ini.WriteString('Oracle', 'Usuario', OraUsuario);
    Ini.WriteString('Oracle', 'Senha', OraSenha);
    if Trim(OraVendorLib) <> '' then
      Ini.WriteString('Oracle', 'VendorLib', ExtractFileName(OraVendorLib));
    Ini.WriteString('PDV', 'SenhaADM', SenhaADM);
    Ini.WriteString('PDV', 'DirAtualizacao', DirAtualizacao);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

end.
