unit uPDV.Repo.Parametros;

{ Lê PARAMETRO (Firebird local, 1 linha) para TParametrosPDV.
  Campos do Payment Hub (rotina 535) vêm do espelho local; com WinThor on-line,
  AtualizarHubDoWinThor faz SELECT em PCFILIAL/PARAMFILIAL e UPDATE no Firebird. }

interface

uses
  System.SysUtils, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Param,
  uPDV.Tipos, uPDV.Conexoes;

type
  TRepoParametros = class
  private
    FConexoes: TConexoes;
    function CampoStr(Q: TFDQuery; const ANome: string): string;
    function CampoSim(Q: TFDQuery; const ANome: string): Boolean;
  public
    constructor Create(AConexoes: TConexoes);
    function Carregar: TParametrosPDV;
    { SELECT Oracle → UPDATE PARAMETRO local (Hub). Sem efeito se WinThor off-line. }
    function AtualizarHubDoWinThor(const ACodFilial: string): Boolean;
  end;

implementation

const
  SQL_PARAMETRO =
    'SELECT CODFILIAL, NUMCX, NUMCXFISCAL, SERIE, ESTADO, EMPRESA, CPFCNPJ, IE, ' +
    '       CONTROLARABERTURACX, CONSUMIDORFINAL, CODVENDEDOR, TIPODETEF, ' +
    '       AMBIENTE, TIPOIMPNFCE, USAVENDAASSISTIDA, VALIDARRI, PAINELTOUCH, CODCONTCLI, ' +
    '       CANCELARITEM, CANCELARVENDA, ULTIMOCUPOMTV8, ' +
    '       CODIBGECIDADE, ENDERECO, NUMERO, BAIRRO, CIDADE, CEP, TELEFONE, REGIME, ' +
    '       UTILIZAPAYMENTHUB, HUBBASEURL, HUBUSERNAME, HUBPASSWORD, HUBCLIENTID, ' +
    '       HUBCLIENTSECRET, HUBTOKEN, HUBAPI, VINCULAPAGTONFE ' +
    '  FROM PARAMETRO';

  { Espelha o SELECT do BIN 39 (PCFILIAL + PARAMFILIAL.OBTERCOMOVARCHAR2). }
  SQL_ORA_HUB =
    'SELECT NVL(F.UTILIZAPAYMENTHUB, ''N'') UTILIZAPAYMENTHUB, ' +
    '       F.HUBUSERNAME HUBUSERNAME, ' +
    '       CASE NVL(F.HUBPASSWORD, ''"'') WHEN ''"'' THEN NULL ' +
    '            ELSE DECRYPT(F.HUBPASSWORD, F.CODIGO) END HUBPASSWORD, ' +
    '       F.HUBTOKEN HUBTOKEN, ' +
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''HUBCLIENTID''), '''') HUBCLIENTID, ' +
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''HUBCLIENTSECRET''), '''') HUBCLIENTSECRET, ' +
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''HUBBASEURL''), F.HUBBASEURL) HUBBASEURL, ' +
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''HUBAPI''), '''') HUBAPI, ' +
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''VINCULAPAGTONFE''), ''N'') VINCULAPAGTONFE ' +
    '  FROM PCFILIAL F ' +
    ' WHERE F.CODIGO = :CODFILIAL';

  { Fallback se PARAMFILIAL/DECRYPT falhar: só colunas de PCFILIAL. }
  SQL_ORA_HUB_SIMPLES =
    'SELECT NVL(UTILIZAPAYMENTHUB, ''N'') UTILIZAPAYMENTHUB, ' +
    '       HUBUSERNAME, HUBPASSWORD, HUBTOKEN, HUBBASEURL, ' +
    '       CAST(NULL AS VARCHAR2(200)) HUBCLIENTID, ' +
    '       CAST(NULL AS VARCHAR2(200)) HUBCLIENTSECRET, ' +
    '       CAST(NULL AS VARCHAR2(200)) HUBAPI, ' +
    '       ''N'' VINCULAPAGTONFE ' +
    '  FROM PCFILIAL WHERE CODIGO = :CODFILIAL';

  SQL_UPD_HUB =
    'UPDATE PARAMETRO SET ' +
    '  UTILIZAPAYMENTHUB = :UTILIZAPAYMENTHUB, ' +
    '  HUBBASEURL = :HUBBASEURL, ' +
    '  HUBUSERNAME = :HUBUSERNAME, ' +
    '  HUBPASSWORD = :HUBPASSWORD, ' +
    '  HUBCLIENTID = :HUBCLIENTID, ' +
    '  HUBCLIENTSECRET = :HUBCLIENTSECRET, ' +
    '  HUBTOKEN = :HUBTOKEN, ' +
    '  HUBAPI = :HUBAPI, ' +
    '  VINCULAPAGTONFE = :VINCULAPAGTONFE';

function Sim(F: TField): Boolean;
begin
  Result := (F <> nil) and (not F.IsNull) and (UpperCase(Trim(F.AsString)) = 'S');
end;

constructor TRepoParametros.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

function TRepoParametros.CampoStr(Q: TFDQuery; const ANome: string): string;
var
  F: TField;
begin
  F := Q.FindField(ANome);
  if F = nil then
    Result := ''
  else
    Result := Trim(F.AsString);
end;

function TRepoParametros.CampoSim(Q: TFDQuery; const ANome: string): Boolean;
var
  F: TField;
begin
  F := Q.FindField(ANome);
  Result := Sim(F);
end;

function TRepoParametros.Carregar: TParametrosPDV;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_PARAMETRO;
    Q.Open;
    if Q.IsEmpty then
      raise EPDVErro.Create('A tabela PARAMETRO do banco local está vazia.');

    Result.CodFilial           := Trim(Q.FieldByName('CODFILIAL').AsString);
    Result.NumCx               := Q.FieldByName('NUMCX').AsInteger;
    Result.NumCxFiscal         := Q.FieldByName('NUMCXFISCAL').AsInteger;
    Result.Serie               := Trim(Q.FieldByName('SERIE').AsString);
    Result.Estado              := Trim(Q.FieldByName('ESTADO').AsString);
    Result.Empresa             := Trim(Q.FieldByName('EMPRESA').AsString);
    Result.CpfCnpj             := Trim(Q.FieldByName('CPFCNPJ').AsString);
    Result.IE                  := Trim(Q.FieldByName('IE').AsString);
    Result.ControlarAberturaCx := Sim(Q.FieldByName('CONTROLARABERTURACX'));
    Result.ConsumidorFinal     := Q.FieldByName('CONSUMIDORFINAL').AsInteger;
    Result.CodVendedor         := Q.FieldByName('CODVENDEDOR').AsInteger;
    Result.TipoDeTef           := Trim(Q.FieldByName('TIPODETEF').AsString);
    Result.AmbienteNFCe        := Trim(Q.FieldByName('AMBIENTE').AsString);
    Result.TipoImpNFCe         := Trim(Q.FieldByName('TIPOIMPNFCE').AsString);
    Result.UsaVendaAssistida   := Sim(Q.FieldByName('USAVENDAASSISTIDA'));
    Result.ValidarRI           := Sim(Q.FieldByName('VALIDARRI'));
    Result.PainelTouch         := Sim(Q.FieldByName('PAINELTOUCH'));
    Result.CodContCli          := Q.FieldByName('CODCONTCLI').AsInteger;
    if Result.CodContCli <= 0 then
      Result.CodContCli := 101;
    Result.CancelarItem        := UpperCase(Trim(Q.FieldByName('CANCELARITEM').AsString));
    if Result.CancelarItem = '' then
      Result.CancelarItem := 'S';
    Result.CancelarVenda       := UpperCase(Trim(Q.FieldByName('CANCELARVENDA').AsString));
    if Result.CancelarVenda = '' then
      Result.CancelarVenda := 'S';
    Result.UltimoCupomTV8      := UpperCase(Trim(Q.FieldByName('ULTIMOCUPOMTV8').AsString));
    if Result.UltimoCupomTV8 = '' then
      Result.UltimoCupomTV8 := 'N';
    Result.CodIbgeCidade       := Q.FieldByName('CODIBGECIDADE').AsInteger;
    Result.Endereco            := Trim(Q.FieldByName('ENDERECO').AsString);
    Result.Numero              := Trim(Q.FieldByName('NUMERO').AsString);
    Result.Bairro              := Trim(Q.FieldByName('BAIRRO').AsString);
    Result.Cidade              := Trim(Q.FieldByName('CIDADE').AsString);
    Result.Cep                 := Trim(Q.FieldByName('CEP').AsString);
    Result.Telefone            := Trim(Q.FieldByName('TELEFONE').AsString);
    Result.Regime              := UpperCase(Trim(Q.FieldByName('REGIME').AsString));

    Result.UtilizaPaymentHub   := CampoSim(Q, 'UTILIZAPAYMENTHUB');
    Result.HubBaseUrl          := CampoStr(Q, 'HUBBASEURL');
    Result.HubUserName         := CampoStr(Q, 'HUBUSERNAME');
    Result.HubPassword         := CampoStr(Q, 'HUBPASSWORD');
    Result.HubClientId         := CampoStr(Q, 'HUBCLIENTID');
    Result.HubClientSecret     := CampoStr(Q, 'HUBCLIENTSECRET');
    Result.HubToken            := CampoStr(Q, 'HUBTOKEN');
    Result.HubApi              := CampoStr(Q, 'HUBAPI');
    Result.VinculaPagtoNFe     := CampoSim(Q, 'VINCULAPAGTONFE');
  finally
    Q.Free;
  end;
end;

function TRepoParametros.AtualizarHubDoWinThor(const ACodFilial: string): Boolean;
var
  QOra, QLoc: TFDQuery;
  Utiliza, Vincula, BaseUrl, UserName, Password, ClientId, ClientSecret, Token, Api: string;
begin
  Result := False;
  if (Trim(ACodFilial) = '') or (not FConexoes.WinThorDisponivel) then
    Exit;
  try
    FConexoes.ConectarWinThor;
  except
    Exit;
  end;

  QOra := FConexoes.NovaQueryWinThor;
  QLoc := FConexoes.NovaQueryLocal;
  try
    QOra.SQL.Text := SQL_ORA_HUB;
    QOra.ParamByName('CODFILIAL').AsString := ACodFilial;
    try
      QOra.Open;
    except
      try
        QOra.Close;
        QOra.SQL.Text := SQL_ORA_HUB_SIMPLES;
        QOra.ParamByName('CODFILIAL').AsString := ACodFilial;
        QOra.Open;
      except
        Exit;
      end;
    end;
    if QOra.IsEmpty then
      Exit;

    Utiliza := UpperCase(CampoStr(QOra, 'UTILIZAPAYMENTHUB'));
    if Utiliza = '' then
      Utiliza := 'N';
    Vincula := UpperCase(CampoStr(QOra, 'VINCULAPAGTONFE'));
    if Vincula = '' then
      Vincula := 'N';
    BaseUrl := CampoStr(QOra, 'HUBBASEURL');
    UserName := CampoStr(QOra, 'HUBUSERNAME');
    Password := CampoStr(QOra, 'HUBPASSWORD');
    ClientId := CampoStr(QOra, 'HUBCLIENTID');
    ClientSecret := CampoStr(QOra, 'HUBCLIENTSECRET');
    Token := CampoStr(QOra, 'HUBTOKEN');
    Api := CampoStr(QOra, 'HUBAPI');

    QLoc.SQL.Text := SQL_UPD_HUB;
    QLoc.ParamByName('UTILIZAPAYMENTHUB').AsString := Copy(Utiliza, 1, 1);
    QLoc.ParamByName('HUBBASEURL').AsString := Copy(BaseUrl, 1, 1000);
    QLoc.ParamByName('HUBUSERNAME').AsString := Copy(UserName, 1, 100);
    QLoc.ParamByName('HUBPASSWORD').AsString := Copy(Password, 1, 100);
    QLoc.ParamByName('HUBCLIENTID').AsString := Copy(ClientId, 1, 200);
    QLoc.ParamByName('HUBCLIENTSECRET').AsString := Copy(ClientSecret, 1, 200);
    QLoc.ParamByName('HUBTOKEN').AsString := Copy(Token, 1, 1000);
    QLoc.ParamByName('HUBAPI').AsString := Copy(Api, 1, 200);
    QLoc.ParamByName('VINCULAPAGTONFE').AsString := Copy(Vincula, 1, 1);
    QLoc.ExecSQL;
    Result := True;
  finally
    QLoc.Free;
    QOra.Free;
  end;
end;

end.
