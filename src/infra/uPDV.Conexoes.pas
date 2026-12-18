unit uPDV.Conexoes;

{ Conexões FireDAC do PDV:
  - Local:   Firebird 2.5 (TSD_DADOS.GDB), onde o caixa vende inclusive offline.
  - WinThor: Oracle, usado pela venda assistida e pela sincronização.
  O FireDAC Oracle vem na edição Architect/Enterprise do Delphi 11. }

interface

uses
  System.SysUtils, System.Classes, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.Stan.Def,
  FireDAC.Stan.Pool, FireDAC.Stan.Async, FireDAC.Stan.Param,
  FireDAC.UI.Intf, FireDAC.VCLUI.Wait, FireDAC.Comp.UI,
  FireDAC.Phys.Intf, FireDAC.Phys, FireDAC.Phys.FB, FireDAC.Phys.FBDef,
  FireDAC.Phys.Oracle, FireDAC.Phys.OracleDef,
  FireDAC.DApt, FireDAC.Comp.Client, FireDAC.Comp.DataSet,
  uPDV.Config;

type
  TConexoes = class
  private
    FConfig: TPDVConfig;
    FLinkFB: TFDPhysFBDriverLink;
    FLinkOra: TFDPhysOracleDriverLink;
    FWait: TFDGUIxWaitCursor;
    FLocal: TFDConnection;
    FWinThor: TFDConnection;
    FUltimoErroWinThor: string;
    procedure ConfigurarLocal(AConn: TFDConnection);
    procedure ConfigurarWinThor(AConn: TFDConnection);
  public
    constructor Create(AConfig: TPDVConfig);
    destructor Destroy; override;

    procedure ConectarLocal;
    procedure ConectarWinThor;
    function WinThorDisponivel: Boolean;
    { Mensagem da última falha de WinThorDisponivel (diagnóstico OFF-LINE). }
    function UltimoErroWinThor: string;
    function DiagnosticoOracle: string;

    { Conexão Oracle separada, para operações que precisam de transação própria
      (ex.: reservar número em PCCONSUM sem prender o lock na transação da venda). }
    function NovaConexaoWinThor: TFDConnection;

    function NovaQueryLocal: TFDQuery;
    function NovaQueryWinThor: TFDQuery;

    property Local: TFDConnection read FLocal;
    property WinThor: TFDConnection read FWinThor;
  end;

implementation

constructor TConexoes.Create(AConfig: TPDVConfig);
begin
  inherited Create;
  FConfig := AConfig;

  FWait := TFDGUIxWaitCursor.Create(nil);

  FLinkFB := TFDPhysFBDriverLink.Create(nil);
  if FConfig.FbVendorLib <> '' then
    FLinkFB.VendorLib := FConfig.FbVendorLib;

  FLinkOra := TFDPhysOracleDriverLink.Create(nil);
  if FConfig.OraVendorLib <> '' then
    FLinkOra.VendorLib := FConfig.OraVendorLib;

  FLocal := TFDConnection.Create(nil);
  ConfigurarLocal(FLocal);

  FWinThor := TFDConnection.Create(nil);
  ConfigurarWinThor(FWinThor);
end;

destructor TConexoes.Destroy;
begin
  FWinThor.Free;
  FLocal.Free;
  FLinkOra.Free;
  FLinkFB.Free;
  FWait.Free;
  inherited;
end;

procedure TConexoes.ConfigurarLocal(AConn: TFDConnection);
begin
  AConn.LoginPrompt := False;
  AConn.Params.Clear;
  AConn.Params.DriverID := 'FB';
  AConn.Params.Database := FConfig.FbBanco;
  AConn.Params.UserName := FConfig.FbUsuario;
  AConn.Params.Password := FConfig.FbSenha;
  AConn.Params.Add('Server=' + FConfig.FbServidor);
  AConn.Params.Add('Port=' + IntToStr(FConfig.FbPorta));
  AConn.Params.Add('Protocol=TCPIP');
  AConn.Params.Add('CharacterSet=WIN1252');
  AConn.TxOptions.Isolation := xiReadCommitted;
end;

procedure TConexoes.ConfigurarWinThor(AConn: TFDConnection);
begin
  AConn.LoginPrompt := False;
  AConn.Params.Clear;
  AConn.Params.DriverID := 'Ora';
  AConn.Params.Database := FConfig.OraBanco; // EZConnect host:porta/servico
  AConn.Params.UserName := FConfig.OraUsuario;
  AConn.Params.Password := FConfig.OraSenha;
  AConn.Params.Add('CharacterSet=UTF8');
  AConn.TxOptions.Isolation := xiReadCommitted;
  AConn.TxOptions.AutoCommit := False;
end;

procedure TConexoes.ConectarLocal;
begin
  if not FLocal.Connected then
    FLocal.Connected := True;
end;

procedure TConexoes.ConectarWinThor;
begin
  if not FWinThor.Connected then
    FWinThor.Connected := True;
end;

function TConexoes.WinThorDisponivel: Boolean;
begin
  try
    ConectarWinThor;
    FWinThor.Ping;
    FUltimoErroWinThor := '';
    Result := True;
  except
    on E: Exception do
    begin
      FUltimoErroWinThor := E.Message;
      Result := False;
    end;
  end;
end;

function TConexoes.UltimoErroWinThor: string;
begin
  Result := FUltimoErroWinThor;
end;

function TConexoes.DiagnosticoOracle: string;
  procedure Acrescentar(const ALinha: string);
  begin
    if Trim(ALinha) = '' then
      Exit;
    if Result <> '' then
      Result := Result + #13#10;
    Result := Result + ALinha;
  end;
begin
  Result := '';
  Acrescentar(FConfig.OraVendorLibAviso);
  if Trim(FConfig.OraVendorLib) <> '' then
    Acrescentar('VendorLib em uso: ' + FConfig.OraVendorLib)
  else
    Acrescentar('VendorLib Oracle não configurada.');
  if Trim(FConfig.OraBanco) <> '' then
    Acrescentar('Banco: ' + FConfig.OraBanco);
  if Trim(FUltimoErroWinThor) <> '' then
    Acrescentar('Erro FireDAC: ' + FUltimoErroWinThor);
end;

function TConexoes.NovaConexaoWinThor: TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  try
    ConfigurarWinThor(Result);
    Result.Connected := True;
  except
    Result.Free;
    raise;
  end;
end;

function TConexoes.NovaQueryLocal: TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FLocal;
end;

function TConexoes.NovaQueryWinThor: TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FWinThor;
end;

end.
