unit uPDV.Config;

{ Configuração do PDV lida de PDV2030.ini (mesma pasta do executável).
  Modelo: config/PDV2030.ini.example. O .ini real não é versionado. }

interface

uses
  System.SysUtils, System.IniFiles;

const
  { PCNFSAID.VERSAOROTINA no Oracle tem 20 chars — não ultrapassar. }
  VERSAO_ROTINA_PADRAO = 'PDV2030-JURUNENSE0.3';

type
  TModoSenha = (msTextoPlano, msSemValidacao);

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

    ModoSenha: TModoSenha;
    DiasPedidosVA: Integer;
    { Gravado em NFSAID/PCNFSAID/PCPEDC.VERSAOROTINA. O 2030 grava 'PCINF2030MG.BIN <versão>'. }
    VersaoRotina: string;

    constructor Create(const AArquivo: string);
    class function CarregarPadrao: TPDVConfig;
    procedure Carregar;
    property Arquivo: string read FArquivo;
  end;

implementation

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
    { PCPEDC aceita 40; PCNFSAID só 20 — o gravaonline corta em 20 no INSERT da nota. }
    VersaoRotina := Copy(Ini.ReadString('WinThor', 'VersaoRotina', VERSAO_ROTINA_PADRAO), 1, 40);
  finally
    Ini.Free;
  end;
end;

end.
