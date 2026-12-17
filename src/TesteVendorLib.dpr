program TesteVendorLib;

{ Confere se oci.dll/fbclient.dll na pasta do .exe conectam Firebird e Oracle. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.FB,
  FireDAC.Phys.Oracle,
  FireDAC.Comp.Client,
  uPDV.Config in 'infra\uPDV.Config.pas',
  uPDV.Infra.VendorLib in 'infra\uPDV.Infra.VendorLib.pas';

var
  Config: TPDVConfig;
  LinkFB: TFDPhysFBDriverLink;
  LinkOra: TFDPhysOracleDriverLink;
  Conn: TFDConnection;
  CodSaida: Integer;

  procedure Falha(const AMsg: string);
  begin
    Writeln('FALHA: ', AMsg);
    CodSaida := 1;
  end;

begin
  CodSaida := 0;
  try
    Writeln('Pasta do exe: ', PastaDoExecutavel);
    PrepararPastaDllsDoExe;

    Config := TPDVConfig.Create(PastaDoExecutavel + 'PDV2030.ini');
    try
      Config.Carregar;
      Writeln('OraVendorLib resolvido: ', Config.OraVendorLib);
      if Config.OraVendorLibAviso <> '' then
        Writeln('Aviso Oracle: ', Config.OraVendorLibAviso);
      Writeln('FbVendorLib resolvido: ', Config.FbVendorLib);
      if Config.FbVendorLibAviso <> '' then
        Writeln('Aviso Firebird: ', Config.FbVendorLibAviso);

      if not FileExists(Config.FbVendorLib) then
        Falha('fbclient.dll ausente na pasta do exe')
      else if not EhDllWin32(Config.FbVendorLib) then
        Falha('fbclient.dll não é Win32')
      else
      begin
        LinkFB := TFDPhysFBDriverLink.Create(nil);
        Conn := TFDConnection.Create(nil);
        try
          LinkFB.VendorLib := Config.FbVendorLib;
          Conn.LoginPrompt := False;
          Conn.Params.DriverID := 'FB';
          Conn.Params.Database := Config.FbBanco;
          Conn.Params.UserName := Config.FbUsuario;
          Conn.Params.Password := Config.FbSenha;
          Conn.Params.Add('Server=' + Config.FbServidor);
          Conn.Params.Add('Port=' + IntToStr(Config.FbPorta));
          Conn.Params.Add('Protocol=TCPIP');
          Conn.Params.Add('CharacterSet=WIN1252');
          Conn.Connected := True;
          Writeln('OK Firebird: conectado com ', Config.FbVendorLib);
          Conn.Connected := False;
        finally
          Conn.Free;
          LinkFB.Free;
        end;
      end;

      if not FileExists(Config.OraVendorLib) then
        Falha('oci.dll ausente na pasta do exe')
      else if not EhDllWin32(Config.OraVendorLib) then
        Falha('oci.dll não é Win32')
      else
      begin
        LinkOra := TFDPhysOracleDriverLink.Create(nil);
        Conn := TFDConnection.Create(nil);
        try
          LinkOra.VendorLib := Config.OraVendorLib;
          Conn.LoginPrompt := False;
          Conn.Params.DriverID := 'Ora';
          Conn.Params.Database := Config.OraBanco;
          Conn.Params.UserName := Config.OraUsuario;
          Conn.Params.Password := Config.OraSenha;
          Conn.Params.Add('CharacterSet=UTF8');
          Conn.Connected := True;
          Conn.Ping;
          Writeln('OK Oracle: conectado com ', Config.OraVendorLib, ' -> ', Config.OraBanco);
          Conn.Connected := False;
        finally
          Conn.Free;
          LinkOra.Free;
        end;
      end;
    finally
      Config.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('FALHA: ', E.ClassName, ': ', E.Message);
      CodSaida := 1;
    end;
  end;
  Halt(CodSaida);
end.
