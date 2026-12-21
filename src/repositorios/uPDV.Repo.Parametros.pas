unit uPDV.Repo.Parametros;

{ Lê PARAMETRO (Firebird local, 1 linha) para TParametrosPDV.
  Campos do Payment Hub (rotina 535) vêm do espelho local; com WinThor on-line,
  AtualizarHubDoWinThor faz SELECT em PCFILIAL/PARAMFILIAL e UPDATE no Firebird.
  AtualizarFilialDoWinThor faz o mesmo com os demais parâmetros da filial (emitente da NFC-e e
  parâmetros de venda), sem tocar em senhas/certificados.
  AtualizarCertificadoDoWinThor espelha o A1 (BLOB) + CSC da rotina 535 (PCFILIAL), como no BIN 39. }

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
    procedure DefTexto(Q: TFDQuery; const ANome, AValor: string; ATamanho: Integer);
    procedure DefInteiro(Q: TFDQuery; const ANome: string; AValor: Integer);
  public
    constructor Create(AConexoes: TConexoes);
    function Carregar: TParametrosPDV;
    { SELECT Oracle → UPDATE PARAMETRO local (Hub). Sem efeito se WinThor off-line. }
    function AtualizarHubDoWinThor(const ACodFilial: string): Boolean;
    { SELECT Oracle → UPDATE PARAMETRO local (emitente + parâmetros de venda da filial).
      Não mexe no estado do caixa (CODFUNC, POSICAO, numeração, NUMCX...) nem em senhas.
      Sem efeito se WinThor off-line. }
    function AtualizarFilialDoWinThor(const ACodFilial: string): Boolean;
    { SELECT Oracle → UPDATE PARAMETRO: CERTIFICADOA1, SENHACERTIFICADO, Id/Token CSC (rotina 535).
      Sem efeito se WinThor off-line ou BLOB vazio. }
    function AtualizarCertificadoDoWinThor(const ACodFilial: string): Boolean;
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
    '       HUBCLIENTSECRET, HUBTOKEN, HUBAPI, VINCULAPAGTONFE, ' +
    '       CERTIFICADOA1, SENHACERTIFICADO, IDTOKENCERTIFICADOA1, TOKENCERTIFICADOA1, ' +
    '       VERSAOLAYOUTNFCE, VERSAOQRCODE ' +
    '  FROM PARAMETRO';

  { Certificado A1 + CSC da rotina 535 (BIN 39: DECRYPT + BLOB CERTIFICADOA1). }
  SQL_ORA_CERT =
    'SELECT DECRYPT(NVL(F.SENHACERTIFICADO, ''123''), F.CODIGO) SENHACERTIFICADO, ' +
    '       F.IDTOKENCERTIFICADOA1 IDTOKENCERTIFICADOA1, ' +
    '       F.TOKENCERTIFICADOA1 TOKENCERTIFICADOA1, ' +
    '       F.CERTIFICADOA1 CERTIFICADOA1, ' +
    '       DECODE(NVL(F.VERSAOLAYOUTNFCE, ''4.00''), ''3.10'', ''4.00'', ' +
    '              NVL(F.VERSAOLAYOUTNFCE, ''4.00'')) VERSAOLAYOUTNFCE, ' +
    '       DECODE(NVL(F.VERSAOQRCODE, ''2.0''), ''1.0'', ''2.0'', ' +
    '              NVL(F.VERSAOQRCODE, ''2.0'')) VERSAOQRCODE ' +
    '  FROM PCFILIAL F ' +
    ' WHERE F.CODIGO = :CODFILIAL';

  SQL_ORA_CERT_SIMPLES =
    'SELECT F.SENHACERTIFICADO SENHACERTIFICADO, ' +
    '       F.IDTOKENCERTIFICADOA1 IDTOKENCERTIFICADOA1, ' +
    '       F.TOKENCERTIFICADOA1 TOKENCERTIFICADOA1, ' +
    '       F.CERTIFICADOA1 CERTIFICADOA1, ' +
    '       NVL(F.VERSAOLAYOUTNFCE, ''4.00'') VERSAOLAYOUTNFCE, ' +
    '       NVL(F.VERSAOQRCODE, ''2.0'') VERSAOQRCODE ' +
    '  FROM PCFILIAL F ' +
    ' WHERE F.CODIGO = :CODFILIAL';

  SQL_UPD_CERT =
    'UPDATE PARAMETRO SET ' +
    '  SENHACERTIFICADO = :SENHACERTIFICADO, ' +
    '  IDTOKENCERTIFICADOA1 = :IDTOKENCERTIFICADOA1, ' +
    '  TOKENCERTIFICADOA1 = :TOKENCERTIFICADOA1, ' +
    '  CERTIFICADOA1 = :CERTIFICADOA1, ' +
    '  VERSAOLAYOUTNFCE = :VERSAOLAYOUTNFCE, ' +
    '  VERSAOQRCODE = :VERSAOQRCODE';

  { Espelha o SELECT do BIN 39 (PCFILIAL + PARAMFILIAL.OBTERCOMOVARCHAR2). }
  SQL_ORA_HUB =
    'SELECT NVL(F.UTILIZAPAYMENTHUB, ''N'') UTILIZAPAYMENTHUB, ' +
    '       F.HUBUSERNAME HUBUSERNAME, ' +
    '       CASE NVL(F.HUBPASSWORD, ''"'') WHEN ''"'' THEN NULL ' +
    '            ELSE DECRYPT(F.HUBPASSWORD, F.CODIGO) END HUBPASSWORD, ' +
    '       F.HUBTOKEN HUBTOKEN, ' +
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''HUBCLIENTID''), '''') HUBCLIENTID, ' +
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''HUBCLIENTSECRET''), '''') HUBCLIENTSECRET, ' +
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''HUBBASEURL''), '''') HUBBASEURL, ' +
    '       NVL(F.HUBAPI, '''') HUBAPI, ' +
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''VINCULAPAGTONFE''), ''N'') VINCULAPAGTONFE ' +
    '  FROM PCFILIAL F ' +
    ' WHERE F.CODIGO = :CODFILIAL';

  { Fallback se PARAMFILIAL/DECRYPT falhar: colunas de PCFILIAL. HUBBASEURL fica na PARAMFILIAL. }
  SQL_ORA_HUB_SIMPLES =
    'SELECT NVL(UTILIZAPAYMENTHUB, ''N'') UTILIZAPAYMENTHUB, ' +
    '       HUBUSERNAME, HUBPASSWORD, HUBTOKEN, ' +
    '       CAST(NULL AS VARCHAR2(500)) HUBBASEURL, ' +
    '       CAST(NULL AS VARCHAR2(200)) HUBCLIENTID, ' +
    '       CAST(NULL AS VARCHAR2(200)) HUBCLIENTSECRET, ' +
    '       HUBAPI, ' +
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

  { Espelho da filial: emitente da NFC-e + parâmetros de venda. O que não existe em PCFILIAL vem de
    PARAMFILIAL.OBTERCOMOVARCHAR2 (mesmo padrão do Hub). Tudo sai como texto: converter com
    TO_NUMBER aqui quebraria a carga inteira se o parâmetro estiver com lixo. }
  SQL_ORA_FILIAL =
    'SELECT NVL(F.FANTASIA, F.RAZAOSOCIAL) EMPRESA, ' +
    '       F.CGC CPFCNPJ, F.IE IE, F.ENDERECO ENDERECO, F.BAIRRO BAIRRO, F.CIDADE CIDADE, ' +
    '       F.UF ESTADO, F.CEP CEP, F.TELEFONE TELEFONE, TO_CHAR(F.CODMUN) CODIBGECIDADE, ' +
    { REGIME do emitente (CRT): sem parâmetro na 535, deduz do optante do Simples Nacional. }
    '       NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''REGIME''), ' +
    '           DECODE(NVL(F.OPTANTESIMPLESNAC, ''N''), ''S'', ''1'', ''3'')) REGIME, ' +
    '       NVL(F.UTILIZAVENDAASSISTIDA, ' +
    '           PARAMFILIAL.OBTERCOMOVARCHAR2(''UTILIZAVENDAASSISTIDA'')) USAVENDAASSISTIDA, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''VALIDARRI'') VALIDARRI, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''PAINELTOUCH'') PAINELTOUCH, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''CODCONTCLI'') CODCONTCLI, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''CANCELARITEM'') CANCELARITEM, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''CANCELARVENDA'') CANCELARVENDA, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''ULTIMOCUPOMTV8'') ULTIMOCUPOMTV8, ' +
    '       TO_CHAR(NVL(F.NUMREGIAO, F.NUMREGIAOPADRAO)) NUMREGIAOTRIBUTACAO, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''USATRIBUTACAOPORUF'') USATRIBUTACAOPORUF, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''USAPLANOFILIAL'') USAPLANOFILIAL, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''PRECOREGIAOMULTIPLASEMBALAGENS'') ' +
    '           PRECOREGIAOMULTIPLASEMBALAGENS, ' +
    '       NVL(F.UTILIZAVENDAPOREMBALAGEM, ' +
    '           PARAMFILIAL.OBTERCOMOVARCHAR2(''UTILIZAVENDAPOREMBALAGEM'')) UTILIZAVENDAPOREMBALAGEM, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''QUALPRECO'') QUALPRECO, ' +
    '       NVL(F.PRECOPOREMBALAGEM, ' +
    '           PARAMFILIAL.OBTERCOMOVARCHAR2(''FIL_PRECOPOREMBALAGEM'')) PRECOPOREMBALAGEM, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''CONCILIARAUTOMATICO'') CONCILIARAUTOMATICO, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''CONTROLARABERTURACX'') CONTROLARABERTURACX, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''CONSUMIDORFINAL'') CONSUMIDORFINAL, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''CODVENDEDOR'') CODVENDEDOR, ' +
    '       NVL(F.AMBIENTE, PARAMFILIAL.OBTERCOMOVARCHAR2(''AMBIENTE'')) AMBIENTE, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''TIPOIMPNFCE'') TIPOIMPNFCE, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''PESQUISAPRODUTO'') PESQUISAPRODUTO, ' +
    '       PARAMFILIAL.OBTERCOMOVARCHAR2(''PERMITIPESQUISAPRECO'') PERMITIPESQUISAPRECO ' +
    '  FROM PCFILIAL F ' +
    ' WHERE F.CODIGO = :CODFILIAL';

  { Fallback se PARAMFILIAL não existir/falhar: só as colunas de PCFILIAL (o resto fica como está
    no Firebird, porque o UPDATE usa COALESCE). }
  SQL_ORA_FILIAL_SIMPLES =
    'SELECT NVL(F.FANTASIA, F.RAZAOSOCIAL) EMPRESA, ' +
    '       F.CGC CPFCNPJ, F.IE IE, F.ENDERECO ENDERECO, F.BAIRRO BAIRRO, F.CIDADE CIDADE, ' +
    '       F.UF ESTADO, F.CEP CEP, F.TELEFONE TELEFONE, TO_CHAR(F.CODMUN) CODIBGECIDADE, ' +
    '       DECODE(NVL(F.OPTANTESIMPLESNAC, ''N''), ''S'', ''1'', ''3'') REGIME, ' +
    '       F.UTILIZAVENDAASSISTIDA USAVENDAASSISTIDA, ' +
    '       TO_CHAR(NVL(F.NUMREGIAO, F.NUMREGIAOPADRAO)) NUMREGIAOTRIBUTACAO, ' +
    '       F.UTILIZAVENDAPOREMBALAGEM UTILIZAVENDAPOREMBALAGEM, ' +
    '       F.PRECOPOREMBALAGEM PRECOPOREMBALAGEM, ' +
    '       F.AMBIENTE AMBIENTE ' +
    '  FROM PCFILIAL F ' +
    ' WHERE F.CODIGO = :CODFILIAL';

  { COALESCE: parâmetro nulo (coluna ausente no Oracle) mantém o valor que já está no Firebird.
    O CAST é obrigatório — o Firebird não infere o tipo de um parâmetro dentro de COALESCE. }
  SQL_UPD_FILIAL =
    'UPDATE PARAMETRO SET ' +
    '  EMPRESA = COALESCE(CAST(:EMPRESA AS VARCHAR(40)), EMPRESA), ' +
    '  CPFCNPJ = COALESCE(CAST(:CPFCNPJ AS VARCHAR(18)), CPFCNPJ), ' +
    '  IE = COALESCE(CAST(:IE AS VARCHAR(15)), IE), ' +
    '  ENDERECO = COALESCE(CAST(:ENDERECO AS VARCHAR(40)), ENDERECO), ' +
    '  BAIRRO = COALESCE(CAST(:BAIRRO AS VARCHAR(30)), BAIRRO), ' +
    '  CIDADE = COALESCE(CAST(:CIDADE AS VARCHAR(30)), CIDADE), ' +
    '  ESTADO = COALESCE(CAST(:ESTADO AS VARCHAR(2)), ESTADO), ' +
    '  CEP = COALESCE(CAST(:CEP AS VARCHAR(10)), CEP), ' +
    '  TELEFONE = COALESCE(CAST(:TELEFONE AS VARCHAR(15)), TELEFONE), ' +
    '  CODIBGECIDADE = COALESCE(CAST(:CODIBGECIDADE AS INTEGER), CODIBGECIDADE), ' +
    '  REGIME = COALESCE(CAST(:REGIME AS VARCHAR(1)), REGIME), ' +
    '  USAVENDAASSISTIDA = COALESCE(CAST(:USAVENDAASSISTIDA AS VARCHAR(1)), USAVENDAASSISTIDA), ' +
    '  VALIDARRI = COALESCE(CAST(:VALIDARRI AS VARCHAR(1)), VALIDARRI), ' +
    '  PAINELTOUCH = COALESCE(CAST(:PAINELTOUCH AS VARCHAR(1)), PAINELTOUCH), ' +
    '  CODCONTCLI = COALESCE(CAST(:CODCONTCLI AS INTEGER), CODCONTCLI), ' +
    '  CANCELARITEM = COALESCE(CAST(:CANCELARITEM AS VARCHAR(1)), CANCELARITEM), ' +
    '  CANCELARVENDA = COALESCE(CAST(:CANCELARVENDA AS VARCHAR(1)), CANCELARVENDA), ' +
    '  ULTIMOCUPOMTV8 = COALESCE(CAST(:ULTIMOCUPOMTV8 AS VARCHAR(2)), ULTIMOCUPOMTV8), ' +
    '  NUMREGIAOTRIBUTACAO = COALESCE(CAST(:NUMREGIAOTRIBUTACAO AS INTEGER), NUMREGIAOTRIBUTACAO), ' +
    '  USATRIBUTACAOPORUF = COALESCE(CAST(:USATRIBUTACAOPORUF AS VARCHAR(1)), USATRIBUTACAOPORUF), ' +
    '  USAPLANOFILIAL = COALESCE(CAST(:USAPLANOFILIAL AS VARCHAR(1)), USAPLANOFILIAL), ' +
    '  PRECOREGIAOMULTIPLASEMBALAGENS = COALESCE(CAST(:PRECOREGIAOMULTIPLASEMBALAGENS AS VARCHAR(1)), ' +
    '      PRECOREGIAOMULTIPLASEMBALAGENS), ' +
    '  UTILIZAVENDAPOREMBALAGEM = COALESCE(CAST(:UTILIZAVENDAPOREMBALAGEM AS VARCHAR(1)), ' +
    '      UTILIZAVENDAPOREMBALAGEM), ' +
    '  QUALPRECO = COALESCE(CAST(:QUALPRECO AS VARCHAR(1)), QUALPRECO), ' +
    '  PRECOPOREMBALAGEM = COALESCE(CAST(:PRECOPOREMBALAGEM AS VARCHAR(1)), PRECOPOREMBALAGEM), ' +
    '  CONCILIARAUTOMATICO = COALESCE(CAST(:CONCILIARAUTOMATICO AS VARCHAR(1)), CONCILIARAUTOMATICO), ' +
    '  CONTROLARABERTURACX = COALESCE(CAST(:CONTROLARABERTURACX AS VARCHAR(1)), CONTROLARABERTURACX), ' +
    '  CONSUMIDORFINAL = COALESCE(CAST(:CONSUMIDORFINAL AS INTEGER), CONSUMIDORFINAL), ' +
    '  CODVENDEDOR = COALESCE(CAST(:CODVENDEDOR AS INTEGER), CODVENDEDOR), ' +
    '  AMBIENTE = COALESCE(CAST(:AMBIENTE AS VARCHAR(1)), AMBIENTE), ' +
    '  TIPOIMPNFCE = COALESCE(CAST(:TIPOIMPNFCE AS VARCHAR(1)), TIPOIMPNFCE), ' +
    '  PESQUISAPRODUTO = COALESCE(CAST(:PESQUISAPRODUTO AS VARCHAR(1)), PESQUISAPRODUTO), ' +
    '  PERMITIPESQUISAPRECO = COALESCE(CAST(:PERMITIPESQUISAPRECO AS VARCHAR(1)), PERMITIPESQUISAPRECO)';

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

{ Texto vazio vira NULL: o COALESCE do UPDATE mantém o valor atual do Firebird. }
procedure TRepoParametros.DefTexto(Q: TFDQuery; const ANome, AValor: string; ATamanho: Integer);
var
  P: TFDParam;
begin
  P := Q.ParamByName(ANome);
  P.DataType := ftString;
  P.Size := ATamanho;
  if Trim(AValor) = '' then
    P.Clear
  else
    P.AsString := Copy(Trim(AValor), 1, ATamanho);
end;

{ Zero/negativo vira NULL (mesma ideia do DefTexto). }
procedure TRepoParametros.DefInteiro(Q: TFDQuery; const ANome: string; AValor: Integer);
var
  P: TFDParam;
begin
  P := Q.ParamByName(ANome);
  P.DataType := ftInteger;
  if AValor <= 0 then
    P.Clear
  else
    P.AsInteger := AValor;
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

    { Certificado A1 / CSC da rotina 535 (já espelhado no Firebird). }
    if Q.FindField('CERTIFICADOA1') <> nil then
      Result.CertificadoA1 := Q.FieldByName('CERTIFICADOA1').AsBytes;
    Result.SenhaCertificado := CampoStr(Q, 'SENHACERTIFICADO');
    Result.IdTokenCertificadoA1 := CampoStr(Q, 'IDTOKENCERTIFICADOA1');
    Result.TokenCertificadoA1 := CampoStr(Q, 'TOKENCERTIFICADOA1');
    Result.VersaoLayoutNFCe := CampoStr(Q, 'VERSAOLAYOUTNFCE');
    if Result.VersaoLayoutNFCe = '' then
      Result.VersaoLayoutNFCe := '4.00';
    Result.VersaoQRCode := CampoStr(Q, 'VERSAOQRCODE');
    if Result.VersaoQRCode = '' then
      Result.VersaoQRCode := '2.0';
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

function TRepoParametros.AtualizarFilialDoWinThor(const ACodFilial: string): Boolean;
var
  QOra, QLoc: TFDQuery;

  { Flag 'S'/'N' do WinThor: só o primeiro caractere, em maiúsculas. }
  function Flag(const ANome: string): string;
  begin
    Result := Copy(UpperCase(CampoStr(QOra, ANome)), 1, 1);
  end;

  function Numero(const ANome: string): Integer;
  begin
    Result := StrToIntDef(CampoStr(QOra, ANome), 0);
  end;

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
    QOra.SQL.Text := SQL_ORA_FILIAL;
    QOra.ParamByName('CODFILIAL').AsString := ACodFilial;
    try
      QOra.Open;
    except
      try
        QOra.Close;
        QOra.SQL.Text := SQL_ORA_FILIAL_SIMPLES;
        QOra.ParamByName('CODFILIAL').AsString := ACodFilial;
        QOra.Open;
      except
        Exit;
      end;
    end;
    if QOra.IsEmpty then
      Exit;

    QLoc.SQL.Text := SQL_UPD_FILIAL;
    { Emitente da NFC-e. }
    DefTexto(QLoc, 'EMPRESA', CampoStr(QOra, 'EMPRESA'), 40);
    DefTexto(QLoc, 'CPFCNPJ', CampoStr(QOra, 'CPFCNPJ'), 18);
    DefTexto(QLoc, 'IE', CampoStr(QOra, 'IE'), 15);
    DefTexto(QLoc, 'ENDERECO', CampoStr(QOra, 'ENDERECO'), 40);
    DefTexto(QLoc, 'BAIRRO', CampoStr(QOra, 'BAIRRO'), 30);
    DefTexto(QLoc, 'CIDADE', CampoStr(QOra, 'CIDADE'), 30);
    DefTexto(QLoc, 'ESTADO', UpperCase(CampoStr(QOra, 'ESTADO')), 2);
    DefTexto(QLoc, 'CEP', CampoStr(QOra, 'CEP'), 10);
    DefTexto(QLoc, 'TELEFONE', CampoStr(QOra, 'TELEFONE'), 15);
    DefInteiro(QLoc, 'CODIBGECIDADE', Numero('CODIBGECIDADE'));
    DefTexto(QLoc, 'REGIME', Flag('REGIME'), 1);
    { Parâmetros de venda. }
    DefTexto(QLoc, 'USAVENDAASSISTIDA', Flag('USAVENDAASSISTIDA'), 1);
    DefTexto(QLoc, 'VALIDARRI', Flag('VALIDARRI'), 1);
    DefTexto(QLoc, 'PAINELTOUCH', Flag('PAINELTOUCH'), 1);
    DefInteiro(QLoc, 'CODCONTCLI', Numero('CODCONTCLI'));
    DefTexto(QLoc, 'CANCELARITEM', Flag('CANCELARITEM'), 1);
    DefTexto(QLoc, 'CANCELARVENDA', Flag('CANCELARVENDA'), 1);
    DefTexto(QLoc, 'ULTIMOCUPOMTV8', UpperCase(CampoStr(QOra, 'ULTIMOCUPOMTV8')), 2);
    DefInteiro(QLoc, 'NUMREGIAOTRIBUTACAO', Numero('NUMREGIAOTRIBUTACAO'));
    DefTexto(QLoc, 'USATRIBUTACAOPORUF', Flag('USATRIBUTACAOPORUF'), 1);
    DefTexto(QLoc, 'USAPLANOFILIAL', Flag('USAPLANOFILIAL'), 1);
    DefTexto(QLoc, 'PRECOREGIAOMULTIPLASEMBALAGENS', Flag('PRECOREGIAOMULTIPLASEMBALAGENS'), 1);
    DefTexto(QLoc, 'UTILIZAVENDAPOREMBALAGEM', Flag('UTILIZAVENDAPOREMBALAGEM'), 1);
    DefTexto(QLoc, 'QUALPRECO', Flag('QUALPRECO'), 1);
    DefTexto(QLoc, 'PRECOPOREMBALAGEM', Flag('PRECOPOREMBALAGEM'), 1);
    DefTexto(QLoc, 'CONCILIARAUTOMATICO', Flag('CONCILIARAUTOMATICO'), 1);
    DefTexto(QLoc, 'CONTROLARABERTURACX', Flag('CONTROLARABERTURACX'), 1);
    DefInteiro(QLoc, 'CONSUMIDORFINAL', Numero('CONSUMIDORFINAL'));
    DefInteiro(QLoc, 'CODVENDEDOR', Numero('CODVENDEDOR'));
    DefTexto(QLoc, 'AMBIENTE', Flag('AMBIENTE'), 1);
    DefTexto(QLoc, 'TIPOIMPNFCE', Flag('TIPOIMPNFCE'), 1);
    DefTexto(QLoc, 'PESQUISAPRODUTO', Flag('PESQUISAPRODUTO'), 1);
    DefTexto(QLoc, 'PERMITIPESQUISAPRECO', Flag('PERMITIPESQUISAPRECO'), 1);
    QLoc.ExecSQL;
    Result := True;
  finally
    QLoc.Free;
    QOra.Free;
  end;
end;

function TRepoParametros.AtualizarCertificadoDoWinThor(const ACodFilial: string): Boolean;
var
  QOra, QLoc: TFDQuery;
  Bytes: TBytes;
  Senha, IdToken, Token, VersaoLayout, VersaoQR: string;
  FBlob: TField;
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
    QOra.SQL.Text := SQL_ORA_CERT;
    QOra.ParamByName('CODFILIAL').AsString := ACodFilial;
    try
      QOra.Open;
    except
      try
        QOra.Close;
        QOra.SQL.Text := SQL_ORA_CERT_SIMPLES;
        QOra.ParamByName('CODFILIAL').AsString := ACodFilial;
        QOra.Open;
      except
        Exit;
      end;
    end;
    if QOra.IsEmpty then
      Exit;

    FBlob := QOra.FindField('CERTIFICADOA1');
    if (FBlob = nil) or FBlob.IsNull then
      Exit;
    Bytes := FBlob.AsBytes;
    if Length(Bytes) = 0 then
      Exit;

    Senha := CampoStr(QOra, 'SENHACERTIFICADO');
    IdToken := CampoStr(QOra, 'IDTOKENCERTIFICADOA1');
    Token := CampoStr(QOra, 'TOKENCERTIFICADOA1');
    VersaoLayout := CampoStr(QOra, 'VERSAOLAYOUTNFCE');
    if VersaoLayout = '' then
      VersaoLayout := '4.00';
    VersaoQR := CampoStr(QOra, 'VERSAOQRCODE');
    if VersaoQR = '' then
      VersaoQR := '2.0';

    QLoc.SQL.Text := SQL_UPD_CERT;
    DefTexto(QLoc, 'SENHACERTIFICADO', Senha, 50);
    DefTexto(QLoc, 'IDTOKENCERTIFICADOA1', IdToken, 50);
    DefTexto(QLoc, 'TOKENCERTIFICADOA1', Token, 50);
    DefTexto(QLoc, 'VERSAOLAYOUTNFCE', VersaoLayout, 4);
    DefTexto(QLoc, 'VERSAOQRCODE', VersaoQR, 4);
    QLoc.ParamByName('CERTIFICADOA1').DataType := ftBlob;
    QLoc.ParamByName('CERTIFICADOA1').SetBlobRawData(Length(Bytes), @Bytes[0]);
    QLoc.ExecSQL;
    Result := True;
  finally
    QLoc.Free;
    QOra.Free;
  end;
end;

end.
