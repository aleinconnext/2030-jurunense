unit uApi.Passagem;

(* Banco de passagem: um SQLite em memória que só existe durante uma requisição.

   O servidor não guarda banco. Mas o código do PDV (src/) que grava a venda e a manda ao WinThor
   (TRepoVendaLocal.Gravar, TRepoVendaWinThor.Enviar, TRepoExportacao, TRepoParametros) lê e grava as
   tabelas do caixa (PARAMETRO, NFSAID, SAIDAI, NFBASE, CRECEBER, PCMEIOSPAGTO, PCDETALHECUPOM...). Para
   usar esse código sem mudar nada, cada requisição recebe um TConexoes com o "banco local" trocado por
   um SQLite em memória, com essas tabelas vazias. O que o POS manda entra ali, o código do PDV roda
   como no caixa Windows, e tudo some no fim da requisição.

   As conexões ficam num pool (ConexoesOracle do .ini): cada vaga tem a sua conexão Oracle aberta e o
   seu SQLite, que é recriado a cada uso. Assim vários POS são atendidos em paralelo, cada um na sua
   vaga, e quem serializa os números do WinThor é o próprio Oracle (SELECT ... FOR UPDATE).

   O PARAMETRO do caixa vem do WinThor (PCFILIAL/PARAMFILIAL e a rotina 535, pelos mesmos métodos do
   F5) mais o [ParametroCaixa] do .ini, e fica 10 minutos em memória por caixa. *)

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.SyncObjs, System.DateUtils,
  System.Generics.Collections, System.StrUtils, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.Stan.Param,
  FireDAC.Stan.ExprFuncs, FireDAC.DApt, FireDAC.Phys, FireDAC.Phys.SQLite, FireDAC.Phys.SQLiteDef,
  FireDAC.Comp.Client,
  uPDV.Tipos, uPDV.Config, uPDV.Conexoes, uApi.Config;

type
  TTabelaPassagem = record
    Nome: string;
    Colunas: string;
  end;

  TPassagem = class
  private
    FConexoes: TConexoes;
    FCaixa: TCaixaPOS;
    procedure Reiniciar;
  public
    { Conecta o Oracle da vaga (ou reconecta). 503 se o WinThor estiver fora. }
    procedure GarantirOracle;
    constructor Create(AConfig: TPDVConfig);
    destructor Destroy; override;
    { Monta a linha do PARAMETRO do caixa. AValoresPOS: colunas que são do POS (PROXNUMAUX,
      PROXNUMCOO, ULTIMAATU*, DATAHORAULTIMACARGA, CODFUNC), por cima do que veio do WinThor. }
    procedure PrepararParametro(AValoresPOS: TJSONObject = nil);
    function Contexto(const AOperador: TOperador): TContextoPDV;
    { Grava as colunas conhecidas da tabela; as demais chaves do JSON são ignoradas. }
    procedure InserirLinha(const ATabela: string; ALinha: TJSONObject);
    procedure InserirLinhas(const ATabela: string; ALinhas: TJSONArray);
    function Linhas(const ASql: string; AParams: TProc<TFDQuery> = nil): TJSONArray;
    procedure Executar(const ASql: string; AParams: TProc<TFDQuery> = nil);
    function LinhaParametro: TJSONObject;
    property Conexoes: TConexoes read FConexoes;
    property Caixa: TCaixaPOS read FCaixa;
  end;

{ Cria o pool. Chamar uma vez, ao iniciar o servidor. }
procedure IniciarPassagem(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig);
procedure EncerrarPassagem;
{ Pega uma vaga do pool, prepara o banco de passagem para o caixa e roda AProc. }
procedure UsarPassagem(const ACaixa: TCaixaPOS; const AProc: TProc<TPassagem>);
{ Esquece o PARAMETRO guardado de um caixa (próxima requisição relê o WinThor). }
procedure EsquecerParametro(ANumCx: Integer);
(* Estrutura das tabelas de movimento, para o POS criar as mesmas no SQLite dele
   (JSON: tabela + lista de colunas nome/tipo). *)
function EstruturaPassagem: TJSONArray;
function TipoColuna(const ATabela, AColuna: string): string;
{ .ini do PDV (Oracle, NFC-e, VersaoRotina) e da API, carregados uma vez no início. }
function ConfigPDV: TPDVConfig;
function ConfigApi: TApiConfig;

implementation

uses
  uPDV.Repo.Parametros, uApi.Json;

const
  TABELAS_PASSAGEM: array[0..16] of TTabelaPassagem = (
    (Nome: 'PARAMETRO'; Colunas:
      'AMBIENTE VARCHAR(200), BAIRRO VARCHAR(500), CANCELARITEM VARCHAR(500), ' +
      'CANCELARVENDA VARCHAR(500), CEP VARCHAR(500), CERTIFICADOA1 BLOB, CIDADE VARCHAR(500), ' +
      'CODBANCO INTEGER, CODCONTCLI INTEGER, CODFILIAL VARCHAR(200), CODFUNC INTEGER, ' +
      'CODIBGECIDADE INTEGER, CODVENDEDOR INTEGER, CONCILIARAUTOMATICO VARCHAR(500), ' +
      'CONSUMIDORFINAL INTEGER, CONTROLARABERTURACX VARCHAR(500), CPFCNPJ VARCHAR(200), ' +
      'DATAHORAULTIMACARGA TIMESTAMP, DATAHORA_PRIMEIRODOCUMENTO_ECF TIMESTAMP, DTFIM TIMESTAMP, ' +
      'DTINICIO TIMESTAMP, EMITIR2VIASSANGRIA VARCHAR(500), EMPRESA VARCHAR(500), ' +
      'ENDERECO VARCHAR(500), ESTADO VARCHAR(500), HUBAPI VARCHAR(500), HUBBASEURL VARCHAR(500), ' +
      'HUBCLIENTID VARCHAR(500), HUBCLIENTSECRET VARCHAR(500), HUBPASSWORD VARCHAR(500), ' +
      'HUBTOKEN VARCHAR(500), HUBUSERNAME VARCHAR(500), IDTOKENCERTIFICADOA1 VARCHAR(500), ' +
      'IE VARCHAR(500), INCLUIRVALORSUPRPARASANG VARCHAR(500), NUMCX INTEGER, NUMCXFISCAL INTEGER, ' +
      'NUMERO VARCHAR(500), NUMNOTAULT INTEGER, NUMREGIAO INTEGER, NUMREGIAOTRIBUTACAO INTEGER, ' +
      'NUMSERIE VARCHAR(200), PAINELTOUCH VARCHAR(500), PERMITIPESQUISAPRECO VARCHAR(500), ' +
      'PESQUISAPRODUTO VARCHAR(500), POSICAO VARCHAR(200), PRECOPOREMBALAGEM VARCHAR(500), ' +
      'PRECOREGIAOMULTIPLASEMBALAGENS VARCHAR(500), PROXNUMAUX INTEGER, PROXNUMCOO INTEGER, ' +
      'QUALPRECO VARCHAR(500), REGIME VARCHAR(500), SENHACERTIFICADO VARCHAR(500), ' +
      'SENHASANGSUPR VARCHAR(500), SERIE VARCHAR(200), SOLICITACPFCNPJECF VARCHAR(500), ' +
      'TELEFONE VARCHAR(500), TIPODETEF VARCHAR(500), TIPOIMP VARCHAR(200), ' +
      'TIPOIMPNFCE VARCHAR(500), TOKENCERTIFICADOA1 VARCHAR(500), ULTIMAATUCLI DATE, ' +
      'ULTIMAATUPRECO DATE, ULTIMAATUPROD DATE, ULTIMOCUPOMTV8 VARCHAR(500), ' +
      'USAPLANOFILIAL VARCHAR(500), USATRIBUTACAOPORUF VARCHAR(500), ' +
      'USAVENDAASSISTIDA VARCHAR(500), UTILIZAPAYMENTHUB VARCHAR(500), ' +
      'UTILIZAVENDAPOREMBALAGEM VARCHAR(500), VALIDAR131 VARCHAR(500), VALIDARRI VARCHAR(500), ' +
      'VALORMAIORSANGRIA DOUBLE, VALOROBRIGDIGCPFCNPJ DOUBLE, VENDAASSISTIDATV1 VARCHAR(500), ' +
      'VERSAOLAYOUTNFCE VARCHAR(500), VERSAOQRCODE VARCHAR(500), VINCULAPAGTONFE VARCHAR(500)'),
    (Nome: 'NFSAID'; Colunas:
      'AMBIENTE VARCHAR(200), CHAVENFCE VARCHAR(200), CODCLI INTEGER, CODCOB VARCHAR(200), ' +
      'CODCONT INTEGER, CODFILIAL VARCHAR(200), CODFISCAL INTEGER, CODFUNC INTEGER, ' +
      'CODFUNCCANCEL INTEGER, CODPLPAG INTEGER, CODPROFISSIONAL INTEGER, CODSUP INTEGER, ' +
      'CODUSUR2 INTEGER, CODUSUR3 INTEGER, CODUSUR4 INTEGER, CODVEND INTEGER, COMISSAO2 DOUBLE, ' +
      'COMISSAO3 DOUBLE, COMISSAO4 DOUBLE, CONDVENDA INTEGER, CONTADORCUPOMFISCAL INTEGER, ' +
      'DOCEMISSAO VARCHAR(200), DTCANCEL TIMESTAMP, DTENTREGA TIMESTAMP, ' +
      'DTHORAAUTORIZACAOSEFAZ TIMESTAMP, DTSAIDA DATE, ESPECIE VARCHAR(200), ' +
      'GERARDADOSNFPAULISTA VARCHAR(200), HORAEMISSAO VARCHAR(200), HORAFIM VARCHAR(200), ' +
      'HORAINICIO VARCHAR(200), IDENTIFICARCLIENTENFCE VARCHAR(200), JAVALIDOU VARCHAR(200), ' +
      'NUMCUPOM INTEGER, NUMCX INTEGER, NUMECF INTEGER, NUMITENS INTEGER, NUMNOTA INTEGER, ' +
      'NUMREGIAO INTEGER, NUMSERIEEQUIP VARCHAR(200), NUMTRANSVENDA BIGINT, OBS VARCHAR(200), ' +
      'POSICAO VARCHAR(200), PRAZOMEDIO DOUBLE, PROTOCOLONFCE VARCHAR(200), ' +
      'QRCODENFCE VARCHAR(2000), SERIE VARCHAR(200), SERIEECF VARCHAR(200), ' +
      'SITUACAONFCE VARCHAR(200), STRIBUT VARCHAR(200), TIPOEMISSAO VARCHAR(200), TOTPESO DOUBLE, ' +
      'TOTVOLUME DOUBLE, VERSAOROTINA VARCHAR(200), VLBASEST DOUBLE, VLCARTAO DOUBLE, ' +
      'VLCOMISSAO DOUBLE, VLCUSTOCONT DOUBLE, VLCUSTOFIN DOUBLE, VLCUSTOREAL DOUBLE, ' +
      'VLCUSTOREP DOUBLE, VLDESCONTO DOUBLE, VLDESCONTOBRINDE DOUBLE, VLDINHEIRO DOUBLE, ' +
      'VLFRETE DOUBLE, VLOUTRAS DOUBLE, VLST DOUBLE, VLTABELA DOUBLE, VLTABELAORCA DOUBLE, ' +
      'VLTOTAL DOUBLE, VLTRIBUTOS DOUBLE, VLTRIBUTOSEST DOUBLE, VLTRIBUTOSMUNIC DOUBLE'),
    (Nome: 'SAIDAI'; Colunas:
      'ACRESCIMO DOUBLE, BASEICMS DOUBLE, CODBARRA DOUBLE, CODCEST VARCHAR(200), CODCLI INTEGER, ' +
      'CODECF VARCHAR(200), CODFISCALITEM INTEGER, CODFUNCLIB INTEGER, CODICMTAB DOUBLE, ' +
      'CODPROD INTEGER, CODSITTRIBPISCOFINS INTEGER, CODST INTEGER, CUSTOCONT DOUBLE, ' +
      'CUSTOCONTESTOQUE DOUBLE, CUSTOFIN DOUBLE, CUSTOFINESTOQUE DOUBLE, CUSTOREAL DOUBLE, ' +
      'CUSTOREALESTOQUE DOUBLE, CUSTOREP DOUBLE, CUSTOULTENT DOUBLE, ESPECIE VARCHAR(200), ' +
      'ITEMDECESTA VARCHAR(200), NCM VARCHAR(200), NUMLISTA INTEGER, NUMNOTA INTEGER, ' +
      'PERCBASERED DOUBLE, PERCOFINS DOUBLE, PERCOM DOUBLE, PERDESCORCA DOUBLE, PERICM DOUBLE, ' +
      'PERPIS DOUBLE, PRODUTOCOMPRECOFIXO VARCHAR(200), PTABELA DOUBLE, PTABELAORCA DOUBLE, ' +
      'PTABELAORCAEPTABELA DOUBLE, PVENDA DOUBLE, PVENDAORIGEM DOUBLE, QT DOUBLE, QTCANCEL DOUBLE, ' +
      'QTUNIT DOUBLE, QTUNITEMB DOUBLE, SEQ INTEGER, SITTRIBUT VARCHAR(200), ' +
      'VLBASEPISCOFINS DOUBLE, VLCOFINS DOUBLE, VLDESCONTO DOUBLE, VLDESCRODAPE DOUBLE, ' +
      'VLFRETE DOUBLE, VLITEMTRIBUTOS DOUBLE, VLITEMTRIBUTOSEST DOUBLE, ' +
      'VLITEMTRIBUTOSMUNIC DOUBLE, VLOUTRAS DOUBLE, VLPIS DOUBLE, VLST DOUBLE, VLSUBTOT DOUBLE'),
    (Nome: 'NFBASE'; Colunas:
      'CODCONT INTEGER, NUMNOTA INTEGER, PERICM DOUBLE, VLBASE DOUBLE, VLICM DOUBLE'),
    (Nome: 'CRECEBER'; Colunas:
      'CODCLI INTEGER, CODCLICC INTEGER, CODCOB VARCHAR(200), CODCOBSEFAZ VARCHAR(200), ' +
      'CODFILIAL VARCHAR(200), CODFUNC INTEGER, CODSUP INTEGER, CODUSUR2 INTEGER, ' +
      'CODUSUR3 INTEGER, CODUSUR4 INTEGER, CODVEND INTEGER, DTEMISSAO DATE, DTVENC DATE, ' +
      'FORMAPGTONOECF VARCHAR(200), ISENTOTXBOLETO VARCHAR(200), NSUPAGDIGITAL VARCHAR(200), ' +
      'NUMCX INTEGER, NUMNOTA INTEGER, NUMTRANSPAGDIGITAL VARCHAR(200), ' +
      'PARCELAMENTOTEF VARCHAR(200), PERCOM DOUBLE, PERCOM2 DOUBLE, PERCOM3 DOUBLE, ' +
      'PERCOM4 DOUBLE, POS VARCHAR(200), PREST INTEGER, PRESTTEF INTEGER, ' +
      'PROCESSADORTRANSPAGDIGITAL VARCHAR(200), QTPARCELAS DOUBLE, TEF VARCHAR(200), ' +
      'NSUTEF VARCHAR(200), CODAUTORIZACAOTEF VARCHAR(200), TIPOOPERACAOTEF VARCHAR(200), ' +
      'CODBANDEIRATEF VARCHAR(200), NSUHOST VARCHAR(200), SERIALPOS VARCHAR(200), ' +
      'TXPERM DOUBLE, VALOR DOUBLE, VALORCREDITO DOUBLE, VALORPAGORI DOUBLE, VLAUX DOUBLE, ' +
      'VLLIQCOM DOUBLE, VLRTOTDESPESASEJUROS DOUBLE, VLTROCO DOUBLE, VLTXBOLETO DOUBLE'),
    (Nome: 'CRECEBERAUX'; Colunas:
      'NUMNOTA INTEGER, VALOR DOUBLE'),
    (Nome: 'PCMEIOSPAGTO'; Colunas:
      'CODCOB VARCHAR(200), CODFILIAL VARCHAR(200), DATA DATE, NUMCAIXA INTEGER, ' +
      'NUMCAIXAFISCAL INTEGER, TIPODOC VARCHAR(200), VALOR DOUBLE'),
    (Nome: 'PCDETALHECUPOM'; Colunas:
      'CCF INTEGER, CODBANCO INTEGER, CODCOB VARCHAR(200), CODFILIAL VARCHAR(200), ' +
      'CODFUNC INTEGER, COO INTEGER, DATA DATE, EXPORTOU VARCHAR(200), GNF INTEGER, ' +
      'IMPORTADO VARCHAR(200), INDICADORESTORNO VARCHAR(200), NUMCAIXA INTEGER, ' +
      'NUMCAIXAFISCAL INTEGER, TIPO VARCHAR(200), VALORESTORNO DOUBLE, VALORPAGO DOUBLE'),
    (Nome: 'PCVENDACONSUM'; Colunas:
      'BAIRROENT VARCHAR(200), CEPENT VARCHAR(200), CGCENT VARCHAR(200), CLIENTE VARCHAR(200), ' +
      'ENDERENT VARCHAR(200), ESTENT VARCHAR(200), EXPORTADO VARCHAR(200), ' +
      'IDENTIFICACAO_ESTRANGEIRO VARCHAR(200), IEENT VARCHAR(200), MUNICENT VARCHAR(200), ' +
      'NUMNOTA INTEGER, NUMPED BIGINT, NUMPEDECF VARCHAR(200)'),
    (Nome: 'CLIENTE'; Colunas:
      'CLIENTE VARCHAR(200), CODCLI INTEGER, CODPRACA INTEGER, CPFCNPJ VARCHAR(200)'),
    (Nome: 'PLANOPAGTO'; Colunas:
      'CODPLPAG INTEGER, DESCRICAO VARCHAR(200), TIPOVENDA VARCHAR(200)'),
    (Nome: 'TRIBUTACAO'; Colunas:
      'ALIQICMS DOUBLE, ALIQICMS1 DOUBLE, ALIQICMS2 DOUBLE, CODECFREDUZIDO VARCHAR(200), ' +
      'CODFISCALEST INTEGER, CODICMTAB DOUBLE, CODTRIBUT INTEGER, IVA DOUBLE, ' +
      'OBSTRIBUT VARCHAR(200), PAUTA DOUBLE, PERBASERED DOUBLE, PERCBASEREDST DOUBLE, ' +
      'PERCTRIBUTOS DOUBLE, PERDESCCUSTO DOUBLE, SITTRIBUT VARCHAR(200)'),
    { Cadastros dos itens vendidos: o POS manda as linhas do SQLite dele (as mesmas da carga) para o
      TRepoCadastros.BuscarProduto montar o TProdutoVenda completo (custos, tributação) como no caixa. }
    (Nome: 'PRODUTO'; Colunas:
      'ACEITAVENDAFRACAO VARCHAR(200), CODCEST VARCHAR(200), CODPROD INTEGER, ' +
      'CODSITTRIBPISCOFINS INTEGER, DESCRICAO VARCHAR(500), DTEXCLUSAO DATE, NBM VARCHAR(200), ' +
      'PCOMREP1 DOUBLE, PERCOFINS DOUBLE, PERPIS DOUBLE, PESO DOUBLE, PROIBIDAVENDA VARCHAR(200), ' +
      'VOLUME DOUBLE'),
    (Nome: 'EMBALAGEM'; Colunas:
      'CODBARRA DOUBLE, CODPROD INTEGER, DTOFERTAFIM DATE, DTOFERTAINI DATE, EMBALAGEM VARCHAR(200), ' +
      'EXCLUIDO VARCHAR(200), POFERTA DOUBLE, PVENDA DOUBLE, QTUNIT DOUBLE, UNIDADE VARCHAR(200)'),
    (Nome: 'ESTOQUE'; Colunas:
      'CODFILIAL VARCHAR(200), CODPROD INTEGER, CUSTOCONT DOUBLE, CUSTOFIN DOUBLE, CUSTOREAL DOUBLE, ' +
      'CUSTOREP DOUBLE, CUSTOULTENT DOUBLE'),
    (Nome: 'TABPR'; Colunas:
      'CODPROD INTEGER, CODST INTEGER, NUMREGIAO INTEGER'),
    (Nome: 'COBRANCA'; Colunas:
      'CARTAO VARCHAR(200), CARTEIRADIGITAL VARCHAR(200), CODCOB VARCHAR(200), ' +
      'CODCOBSEFAZ VARCHAR(200), DESCRICAO VARCHAR(500), NOMECARTEIRADIGITAL VARCHAR(200)'));

  { Tabelas de movimento: o POS cria estas no SQLite dele (EstruturaPassagem). As demais da passagem
    são cadastros, que o POS já tem pela carga, com todas as colunas. }
  TABELAS_MOVIMENTO: array[0..8] of string = ('NFSAID', 'SAIDAI', 'NFBASE', 'CRECEBER', 'CRECEBERAUX',
    'PCMEIOSPAGTO', 'PCDETALHECUPOM', 'PCVENDACONSUM', 'PARAMETRO');

  { Colunas do PARAMETRO que pertencem ao POS: o servidor nunca as manda de volta por cima das dele. }
  COLUNAS_DO_POS: array[0..8] of string = ('PROXNUMAUX', 'PROXNUMCOO', 'ULTIMAATUCLI', 'ULTIMAATUPROD',
    'ULTIMAATUPRECO', 'DATAHORAULTIMACARGA', 'CODFUNC', 'DTINICIO', 'DTFIM');

  MINUTOS_CACHE_PARAMETRO = 10;

type
  TParametroGuardado = record
    Linha: string;     // JSON
    Lido: TDateTime;
  end;

var
  GConfigPDV: TPDVConfig;
  GConfigApi: TApiConfig;
  GLinkSQLite: TFDPhysSQLiteDriverLink;
  GVagas: TObjectList<TPassagem>;
  GLivres: TStack<TPassagem>;
  GLockVagas: TCriticalSection;
  GTemVaga: TSemaphore;
  GColunas: TDictionary<string, TDictionary<string, string>>;
  GLockParametro: TCriticalSection;
  GParametros: TDictionary<Integer, TParametroGuardado>;

function ColunasDe(const ATabela: string): TDictionary<string, string>;
begin
  if not GColunas.TryGetValue(UpperCase(ATabela), Result) then
    Result := nil;
end;

function TipoColuna(const ATabela, AColuna: string): string;
var
  C: TDictionary<string, string>;
begin
  C := ColunasDe(ATabela);
  if (C = nil) or not C.TryGetValue(UpperCase(AColuna), Result) then
    Result := '';
end;

procedure MontarColunas;
var
  T: TTabelaPassagem;
  Def, Nome, Tipo: string;
  C: TDictionary<string, string>;
  P: Integer;
begin
  GColunas := TObjectDictionary<string, TDictionary<string, string>>.Create([doOwnsValues]);
  for T in TABELAS_PASSAGEM do
  begin
    C := TDictionary<string, string>.Create;
    for Def in T.Colunas.Split([',']) do
    begin
      P := Pos(' ', Trim(Def));
      Nome := UpperCase(Copy(Trim(Def), 1, P - 1));
      Tipo := UpperCase(Trim(Copy(Trim(Def), P + 1, MaxInt)));
      if Nome <> '' then
        C.AddOrSetValue(Nome, Tipo);
    end;
    GColunas.Add(T.Nome, C);
  end;
end;

function EstruturaPassagem: TJSONArray;
var
  T: TTabelaPassagem;
  O, X: TJSONObject;
  A: TJSONArray;
  Par: TPair<string, string>;
begin
  Result := TJSONArray.Create;
  for T in TABELAS_PASSAGEM do
  begin
    if IndexText(T.Nome, TABELAS_MOVIMENTO) < 0 then
      Continue;
    O := TJSONObject.Create;
    O.AddPair('tabela', T.Nome);
    A := TJSONArray.Create;
    for Par in ColunasDe(T.Nome) do
    begin
      X := TJSONObject.Create;
      X.AddPair('nome', Par.Key);
      X.AddPair('tipo', Par.Value);
      A.AddElement(X);
    end;
    O.AddPair('colunas', A);
    Result.AddElement(O);
  end;
end;

function ConfigPDV: TPDVConfig;
begin
  Result := GConfigPDV;
end;

function ConfigApi: TApiConfig;
begin
  Result := GConfigApi;
end;

{ TPassagem }

constructor TPassagem.Create(AConfig: TPDVConfig);
begin
  inherited Create;
  FConexoes := TConexoes.Create(AConfig);
  { O "banco local" do PDV vira um SQLite em memória. }
  FConexoes.Local.Params.Clear;
  FConexoes.Local.Params.DriverID := 'SQLite';
  FConexoes.Local.Params.Database := ':memory:';
  FConexoes.Local.Params.Add('StringFormat=Unicode');
  { DateTime: o SQLite grava CURRENT_DATE como serial (ex.: 46376). Com String o FireDAC
    tentava ler esse número como texto de data e estourava EConvertError na confirmação da carga. }
  FConexoes.Local.Params.Add('DateTimeFormat=DateTime');
  FConexoes.Local.Params.Add('LockingMode=Normal');
  FConexoes.Local.TxOptions.Isolation := xiSerializible;
end;

destructor TPassagem.Destroy;
begin
  FConexoes.Free;
  inherited;
end;

procedure TPassagem.Reiniciar;
var
  T: TTabelaPassagem;
begin
  { Fechar e abrir um SQLite :memory: começa um banco novo, vazio. }
  FConexoes.Local.Connected := False;
  FConexoes.Local.Connected := True;
  for T in TABELAS_PASSAGEM do
    FConexoes.Local.ExecSQL(Format('CREATE TABLE %s (%s)', [T.Nome, T.Colunas]));
end;

procedure TPassagem.GarantirOracle;
begin
  { WinThorDisponivel conecta e faz um ping; se a conexão do pool caiu, tenta abrir de novo. }
  if not FConexoes.WinThorDisponivel then
  begin
    try
      FConexoes.WinThor.Connected := False;
    except
    end;
    if not FConexoes.WinThorDisponivel then
      raise EErroApi.Create(503, 'WinThor (Oracle) fora do ar: ' + FConexoes.UltimoErroWinThor);
  end;
end;

procedure TPassagem.Executar(const ASql: string; AParams: TProc<TFDQuery>);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := ASql;
    if Assigned(AParams) then
      AParams(Q);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TPassagem.InserirLinha(const ATabela: string; ALinha: TJSONObject);
var
  C: TDictionary<string, string>;
  Par: TJSONPair;
  Cols, Vals, Nome, Tipo: string;
  Usadas: TList<TJSONPair>;
  Q: TFDQuery;
  I: Integer;
begin
  C := ColunasDe(ATabela);
  if (C = nil) or (ALinha = nil) then
    Exit;
  Usadas := TList<TJSONPair>.Create;
  Q := FConexoes.NovaQueryLocal;
  try
    Cols := '';
    Vals := '';
    for Par in ALinha do
    begin
      Nome := UpperCase(Par.JsonString.Value);
      if not C.ContainsKey(Nome) then
        Continue;
      Usadas.Add(Par);
      if Cols <> '' then
      begin
        Cols := Cols + ', ';
        Vals := Vals + ', ';
      end;
      Cols := Cols + Nome;
      Vals := Vals + ':' + Nome;
    end;
    if Cols = '' then
      Exit;
    Q.SQL.Text := Format('INSERT INTO %s (%s) VALUES (%s)', [UpperCase(ATabela), Cols, Vals]);
    for I := 0 to Usadas.Count - 1 do
    begin
      Nome := UpperCase(Usadas[I].JsonString.Value);
      C.TryGetValue(Nome, Tipo);
      DefinirParametro(Q.ParamByName(Nome), Tipo, Usadas[I].JsonValue);
    end;
    Q.ExecSQL;
  finally
    Q.Free;
    Usadas.Free;
  end;
end;

procedure TPassagem.InserirLinhas(const ATabela: string; ALinhas: TJSONArray);
var
  V: TJSONValue;
begin
  if ALinhas = nil then
    Exit;
  for V in ALinhas do
    if V is TJSONObject then
      InserirLinha(ATabela, TJSONObject(V));
end;

function TPassagem.Linhas(const ASql: string; AParams: TProc<TFDQuery>): TJSONArray;
var
  Q: TFDQuery;
begin
  Result := TJSONArray.Create;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := ASql;
    if Assigned(AParams) then
      AParams(Q);
    Q.Open;
    while not Q.Eof do
    begin
      Result.AddElement(LinhaJson(Q));
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TPassagem.LinhaParametro: TJSONObject;
var
  A: TJSONArray;
begin
  A := Linhas('SELECT * FROM PARAMETRO');
  try
    if A.Count = 0 then
      Exit(TJSONObject.Create);
    Result := A.Items[0].Clone as TJSONObject;
  finally
    A.Free;
  end;
end;

procedure TPassagem.PrepararParametro(AValoresPOS: TJSONObject);
var
  G: TParametroGuardado;
  Achou: Boolean;
  Base, Linha: TJSONObject;
  Repo: TRepoParametros;
  I: Integer;
  Nome, Tipo: string;
  V: TJSONValue;
begin
  GLockParametro.Enter;
  try
    Achou := GParametros.TryGetValue(FCaixa.NumCx, G) and (MinutesBetween(Now, G.Lido) < MINUTOS_CACHE_PARAMETRO);
  finally
    GLockParametro.Leave;
  end;

  if Achou then
  begin
    Linha := TJSONObject.ParseJSONValue(G.Linha) as TJSONObject;
    try
      InserirLinha('PARAMETRO', Linha);
    finally
      Linha.Free;
    end;
  end
  else
  begin
    { Linha base: o caixa do [Terminais] e o [ParametroCaixa] do .ini. }
    Base := TJSONObject.Create;
    try
      for I := 0 to GConfigApi.ParametroCaixa.Count - 1 do
        Base.AddPair(UpperCase(Trim(GConfigApi.ParametroCaixa.Names[I])),
          Trim(GConfigApi.ParametroCaixa.ValueFromIndex[I]));
      Base.AddPair('CODFILIAL', FCaixa.CodFilial);
      Base.AddPair('NUMCX', TJSONNumber.Create(FCaixa.NumCx));
      Base.AddPair('NUMCXFISCAL', TJSONNumber.Create(FCaixa.NumCxFiscal));
      Base.AddPair('SERIE', IntToStr(FCaixa.NumCxFiscal));
      if Base.GetValue('TIPOIMP') = nil then
        Base.AddPair('TIPOIMP', 'E');
      Base.AddPair('PROXNUMAUX', TJSONNumber.Create(1));
      Base.AddPair('PROXNUMCOO', TJSONNumber.Create(1));
      InserirLinha('PARAMETRO', Base);
    finally
      Base.Free;
    end;
    GarantirOracle;
    { Os mesmos espelhos PCFILIAL → PARAMETRO do F5. }
    Repo := TRepoParametros.Create(FConexoes);
    try
      Repo.AtualizarHubDoWinThor(FCaixa.CodFilial);
      Repo.AtualizarFilialDoWinThor(FCaixa.CodFilial);
      Repo.AtualizarCertificadoDoWinThor(FCaixa.CodFilial);
    finally
      Repo.Free;
    end;
    Linha := LinhaParametro;
    try
      G.Linha := Linha.ToJSON;
      G.Lido := Now;
    finally
      Linha.Free;
    end;
    GLockParametro.Enter;
    try
      GParametros.AddOrSetValue(FCaixa.NumCx, G);
    finally
      GLockParametro.Leave;
    end;
  end;

  if AValoresPOS <> nil then
    for Nome in COLUNAS_DO_POS do
    begin
      V := AValoresPOS.GetValue(Nome);
      if V = nil then
        V := AValoresPOS.GetValue(LowerCase(Nome));
      if V = nil then
        Continue;
      Tipo := TipoColuna('PARAMETRO', Nome);
      Executar(Format('UPDATE PARAMETRO SET %s = :V', [Nome]),
        procedure(Q: TFDQuery)
        begin
          DefinirParametro(Q.ParamByName('V'), Tipo, V);
        end);
    end;
end;

function TPassagem.Contexto(const AOperador: TOperador): TContextoPDV;
var
  Repo: TRepoParametros;
begin
  Repo := TRepoParametros.Create(FConexoes);
  try
    Result.Parametros := Repo.Carregar;
  finally
    Repo.Free;
  end;
  Result.Operador := AOperador;
end;

{ pool }

procedure IniciarPassagem(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig);
var
  I: Integer;
  P: TPassagem;
begin
  GConfigPDV := AConfigPDV;
  GConfigApi := AConfigApi;
  GLinkSQLite := TFDPhysSQLiteDriverLink.Create(nil);
  MontarColunas;
  GLockVagas := TCriticalSection.Create;
  GLockParametro := TCriticalSection.Create;
  GParametros := TDictionary<Integer, TParametroGuardado>.Create;
  GVagas := TObjectList<TPassagem>.Create(True);
  GLivres := TStack<TPassagem>.Create;
  for I := 1 to AConfigApi.ConexoesOracle do
  begin
    P := TPassagem.Create(AConfigPDV);
    GVagas.Add(P);
    GLivres.Push(P);
  end;
  GTemVaga := TSemaphore.Create(nil, AConfigApi.ConexoesOracle, AConfigApi.ConexoesOracle, '');
end;

procedure EncerrarPassagem;
begin
  FreeAndNil(GTemVaga);
  FreeAndNil(GLivres);
  FreeAndNil(GVagas);
  FreeAndNil(GParametros);
  FreeAndNil(GLockParametro);
  FreeAndNil(GLockVagas);
  FreeAndNil(GColunas);
  FreeAndNil(GLinkSQLite);
end;

procedure UsarPassagem(const ACaixa: TCaixaPOS; const AProc: TProc<TPassagem>);
var
  P: TPassagem;
begin
  if GTemVaga.WaitFor(60000) <> wrSignaled then
    raise EErroApi.Create(503, 'Servidor ocupado. Tente de novo em instantes.');
  try
    GLockVagas.Enter;
    try
      P := GLivres.Pop;
    finally
      GLockVagas.Leave;
    end;
    try
      P.FCaixa := ACaixa;
      P.Reiniciar;
      AProc(P);
    finally
      try
        if P.FConexoes.WinThor.InTransaction then
          P.FConexoes.WinThor.Rollback;
      except
      end;
      try
        P.FConexoes.Local.Connected := False;
      except
      end;
      GLockVagas.Enter;
      try
        GLivres.Push(P);
      finally
        GLockVagas.Leave;
      end;
    end;
  finally
    GTemVaga.Release;
  end;
end;

procedure EsquecerParametro(ANumCx: Integer);
begin
  GLockParametro.Enter;
  try
    GParametros.Remove(ANumCx);
  finally
    GLockParametro.Leave;
  end;
end;

end.
