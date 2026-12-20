unit uPDV.Repo.VendaWinThor;

{ Envia ao WinThor (Oracle) uma venda de balcão já gravada no banco local, como o 2030 faz em
  Tfrm00001.prc_GRAVAONLINE (Unt00001.pas:8808-9291). Uma transação Oracle, na mesma ordem do 2030:

    1. NUMTRANSVENDA  = PCCONSUM.PROXNUMTRANSVENDA   (Tdm00000.ProximoNUMTRANSVENDA)
       NUMPED         = PCUSUARI.PROXNUMPED do RCA   (Tdm00000.ProximoNUMPED)
       (SELECT NVL(campo,1) ... FOR UPDATE + UPDATE campo = NVL(campo,1) + 1)
    2. "Grava Itens":     PCPEDI, PCMOV (CODOPER 'S') e PCMOVCOMPLE por item
    3. "Grava cabeçalho": PCPEDC (POSICAO 'F', ORIGEMPED 'A') e PCNFSAID; custos; PCCLIENT.DTULTCOMP
    4. "Baixa estoque":   PCEST (QTVENDDIA, VLVENDDIA, ... DTULTSAIDA, DTULTFAT)
    5. "Grava contas receber": PCPREST, uma por CRECEBER
    6. "Grava nfbase":    PCNFBASE, uma por alíquota (NFBASE)
    7. Commit. Depois: NFSAID.NUMTRANSVENDA no banco local (e JAVALIDOU = 'S').

  Os dados saem do Firebird (NFSAID/SAIDAI/CRECEBER/NFBASE), como no 2030, e por isso a mesma rotina serve
  para o reenvio do "W - Valida Notas" (ValidaNFnoOracle). Antes de gravar, confere se a nota já existe em
  PCNFSAID (NUMNOTA + CODFILIAL + CAIXA + DTSAIDA, sem DTCANCEL): se existir, só marca a nota local.

  SQLs: literais do binário do 2030 (analise-poc\gravaonline\sql_binario.txt), reduzidos às colunas que a
  venda de balcão com NFC-e preenche (conferido com a venda real NUMTRANSVENDA 28340290 em PCNFSAID,
  PCPEDC, PCPEDI, PCMOV, PCPREST e PCNFBASE). Datas vão como parâmetro de data (o 2030 usava TO_DATE de texto). }

interface

uses
  System.SysUtils, System.DateUtils, System.Math, System.Generics.Collections, Data.DB,
  FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Tipos, uPDV.Venda, uPDV.Conexoes;

type
  TRepoVendaWinThor = class
  private
    FConexoes: TConexoes;
    FVersao: string;
    function Ora: TFDConnection;
    function Proximo(const ATabela, ACampo, AWhere: string): Int64;
    function ProximoNumTransItem: Int64;
    function JaEnviada(AQLocal: TFDQuery; const AContexto: TContextoPDV; out ANumTransVenda, ANumPed: Int64): Boolean;
  public
    constructor Create(AConexoes: TConexoes; const AVersaoRotina: string);
    { Envia a nota. Levanta exceção (com rollback no Oracle) se algo falhar. }
    function Enviar(const AContexto: TContextoPDV; ANumNota: Integer): TEnvioNota;
  end;

implementation

const
  { ---- leitura no banco local (SELECTs do prc_GRAVAONLINE, reduzidos) ---- }
  SQL_FB_NFSAID =
    'SELECT NFSAID.*, CLIENTE.CODPRACA, PLANOPAGTO.TIPOVENDA ' +
    '  FROM NFSAID, CLIENTE, PLANOPAGTO ' +
    ' WHERE NFSAID.CODCLI = CLIENTE.CODCLI ' +
    '   AND NFSAID.CODPLPAG = PLANOPAGTO.CODPLPAG ' +
    '   AND NFSAID.NUMNOTA = :NUMNOTA';

  SQL_FB_SAIDAI =
    'SELECT SAIDAI.*, TRIBUTACAO.IVA, TRIBUTACAO.ALIQICMS1, TRIBUTACAO.ALIQICMS2, TRIBUTACAO.PAUTA, ' +
    '       TRIBUTACAO.PERCBASEREDST, TRIBUTACAO.PERDESCCUSTO ' +
    '  FROM SAIDAI, TRIBUTACAO ' +
    ' WHERE SAIDAI.CODST = TRIBUTACAO.CODTRIBUT ' +
    '   AND SAIDAI.NUMNOTA = :NUMNOTA ' +
    '   AND COALESCE(SAIDAI.QTCANCEL, 0) = 0 ' +
    ' ORDER BY SAIDAI.SEQ';

  SQL_FB_CRECEBER =
    'SELECT * FROM CRECEBER WHERE NUMNOTA = :NUMNOTA AND VALOR > 0 ORDER BY PREST';

  SQL_FB_NFBASE = 'SELECT NUMNOTA, PERICM, CODCONT, VLBASE, VLICM FROM NFBASE WHERE NUMNOTA = :NUMNOTA';

  { ---- WinThor ---- }
  SQL_ORA_EXISTE =
    'SELECT NUMTRANSVENDA, NUMPED FROM PCNFSAID ' +
    ' WHERE NUMNOTA = :NUMNOTA AND CODFILIAL = :CODFILIAL AND CAIXA = :CAIXA ' +
    '   AND DTSAIDA = :DTSAIDA AND DTCANCEL IS NULL';

  { NEXTVAL puro do 2030. Em homologação a sequence às vezes fica atrás do MAX(NUMTRANSITEM)
    (restore/carga) e estoura PCMOV_UK / PCMOVCOMPLE_PK — ProximoNumTransItem corrige sem DDL. }
  SQL_ORA_TRANSITEM = 'SELECT DFSEQ_PCMOVCOMPLE.NEXTVAL FROM DUAL';
  SQL_ORA_MAX_TRANSITEM =
    'SELECT GREATEST(' +
    '  NVL((SELECT MAX(NUMTRANSITEM) FROM PCMOV), 0), ' +
    '  NVL((SELECT MAX(NUMTRANSITEM) FROM PCMOVCOMPLE), 0)) FROM DUAL';

  SQL_ORA_PCPEDI =
    'INSERT INTO PCPEDI (NUMPED, DATA, CODCLI, CODPROD, CODUSUR, QT, PVENDA, PTABELA, NUMCAR, POSICAO, ST, ' +
    '  VLCUSTOFIN, VLCUSTOREAL, PERCOM, PERDESC, QTFALTA, NUMSEQ, CODAUXILIAR, VLCUSTOCONT, ALTERNATIVO, ' +
    '  CODST, NUMLISTA, PRODUZIR_TINTA, CODFILIALRETIRA, PERDESCCUSTO, CODICMTAB, TXVENDA, ' +
    '  IVA, ALIQICMS1, ALIQICMS2, PAUTA, PERCBASEREDST, PERCBASERED, CUSTOFINEST) ' +
    'VALUES (:NUMPED, :DATA, :CODCLI, :CODPROD, :CODUSUR, :QT, :PVENDA, :PTABELA, 0, ''F'', 0, ' +
    '  :VLCUSTOFIN, :VLCUSTOREAL, :PERCOM, 0, 0, :NUMSEQ, :CODAUXILIAR, :VLCUSTOCONT, ''N'', ' +
    '  :CODST, 0, ''N'', :CODFILIALRETIRA, :PERDESCCUSTO, :CODICMTAB, 1, ' +
    '  :IVA, :ALIQICMS1, :ALIQICMS2, :PAUTA, :PERCBASEREDST, :PERCBASERED, :CUSTOFINEST)';

  { "Insert em PCMOV - S" do 2030. }
  SQL_ORA_PCMOV =
    'INSERT INTO PCMOV (PBONIFIC, PERCOM2, PERCOM3, PERCOM4, NUMTRANSVENDA, NUMNOTA, CODFISCAL, CODOPER, ' +
    '  VLACRESCRODAPE, VLDESCRODAPE, STATUS, TIPOITEM, CODFILIAL, CODCLI, CODPLPAG, CODUSUR, DTMOV, ' +
    '  NUMREGIAO, CODST, SITTRIBUT, CODPROD, QT, QTCONT, PTABELA, PUNIT, PUNITCONT, CUSTOCONT, CUSTOULTENT, ' +
    '  CUSTOREAL, CUSTOFIN, PERCICM, PERCDESC, ST, PERCOM, VLFRETE, NUMSEQ, CODAUXILIAR, NUMCAR, NUMPED, ' +
    '  BASEICMS, VLOUTROS, MOVESTOQUEGERENCIAL, MOVESTOQUECONTABIL, CODECF, PERDESCCUSTO, CODICMTAB, ' +
    '  TXVENDA, ALTERNATIVO, CONTROLANUMSERIE, CODFILIALRETIRA, CODEPTO, CODSEC, GERAICMSLIVROFISCAL, ' +
    '  NUMTRANSITEM, PERPIS, PERCOFINS, VLPIS, VLCOFINS, CODSITTRIBPISCOFINS, VLBASEPISCOFINS, ' +
    '  CUSTOFINEST, IVA, ALIQICMS1, ALIQICMS2, PAUTA, PERCBASEREDST, PERCBASERED) ' +
    'VALUES (0, 0, 0, 0, :NUMTRANSVENDA, :NUMNOTA, :CODFISCAL, ''S'', ' +
    '  0, :VLDESCRODAPE, ''AB'', ''N'', :CODFILIAL, :CODCLI, :CODPLPAG, :CODUSUR, :DTMOV, ' +
    '  :NUMREGIAO, :CODST, :SITTRIBUT, :CODPROD, :QT, :QT, :PTABELA, :PUNIT, :PUNIT, :CUSTOCONT, :CUSTOULTENT, ' +
    '  :CUSTOREAL, :CUSTOFIN, :PERCICM, 0, 0, :PERCOM, :VLFRETE, :NUMSEQ, :CODAUXILIAR, 0, :NUMPED, ' +
    '  :BASEICMS, :VLOUTROS, ''S'', ''S'', :CODECF, :PERDESCCUSTO, :CODICMTAB, ' +
    '  1, ''N'', ''N'', :CODFILIAL, ' +
    '  (SELECT NVL(CODEPTO, 0) FROM PCPRODUT WHERE CODPROD = :CODPROD), ' +
    '  (SELECT NVL(CODSEC, 0) FROM PCPRODUT WHERE CODPROD = :CODPROD), ' +
    '  NVL((SELECT NVL(GERAICMSLIVROFISCAL, ''S'') FROM PCPRODFILIAL WHERE CODPROD = :CODPROD AND CODFILIAL = :CODFILIAL), ''S''), ' +
    '  :NUMTRANSITEM, :PERPIS, :PERCOFINS, :VLPIS, :VLCOFINS, ' +
    '  DECODE(NVL(:CODSITTRIBPISCOFINS, 0), 0, NULL, :CODSITTRIBPISCOFINS), :VLBASEPISCOFINS, ' +
    '  :CUSTOFINEST, :IVA, :ALIQICMS1, :ALIQICMS2, :PAUTA, :PERCBASEREDST, :PERCBASERED)';

  SQL_ORA_PCMOVCOMPLE =
    'INSERT INTO PCMOVCOMPLE (NUMTRANSITEM, DTREGISTRO, VLSUBTOTITEM, VLITEMTRIBUTOS, VLITEMTRIBUTOSEST, ' +
    '  VLITEMTRIBUTOSMUNIC, VLICMS) ' +
    'VALUES (:NUMTRANSITEM, SYSDATE, :VLSUBTOTITEM, :VLITEMTRIBUTOS, 0, 0, :VLICMS)';

  SQL_ORA_PCPEDC =
    'INSERT INTO PCPEDC (VERSAOROTINA, NUMPED, DATA, VLTOTAL, CODCLI, CODUSUR, DTFAT, VLTABELA, CODFILIAL, ' +
    '  VLDESCONTO, TIPOVENDA, NUMNOTA, VLCUSTOREAL, VLCUSTOFIN, VLCUSTOREP, VLFRETE, VLOUTRASDESP, ' +
    '  PRAZOMEDIO, TOTPESO, TOTVOLUME, CODPRACA, NUMITENS, CODEMITENTE, ORIGEMPED, POSICAO, VLATEND, ' +
    '  OPERACAO, NUMCAR, CODCOB, HORA, MINUTO, CODSUPERVISOR, NUMCAIXAFISCAL, DTENTREGA, CONDVENDA, ' +
    '  PERCVENDA, PERDESC, CODPLPAG, GERARDADOSNFPAULISTA, CODUSUR2, CODUSUR3, CODUSUR4, CODFUNCCX, ' +
    '  NUMCAIXA, SERIEECF, NUMCUPOM, NUMSERIEEQUIP, NUMTRANSVENDA, NUMPEDECF, CODPROFISSIONAL, NUMREGIAO) ' +
    'VALUES (:VERSAOROTINA, :NUMPED, :DATA, :VLTOTAL, :CODCLI, :CODUSUR, :DATA, :VLTABELA, :CODFILIAL, ' +
    '  :VLDESCONTO, :TIPOVENDA, :NUMNOTA, :VLCUSTOREAL, :VLCUSTOFIN, 0, :VLFRETE, :VLOUTRASDESP, ' +
    '  :PRAZOMEDIO, :TOTPESO, :TOTVOLUME, :CODPRACA, :NUMITENS, :CODEMITENTE, ''A'', ''F'', :VLTOTAL, ' +
    '  ''N'', 0, :CODCOB, TO_CHAR(SYSDATE, ''HH24''), TO_CHAR(SYSDATE, ''MI''), :CODSUPERVISOR, :NUMCAIXAFISCAL, ' +
    '  TRUNC(:DTENTREGA), 1, ' +
    '  100, :PERDESC, :CODPLPAG, ''N'', 0, 0, 0, :CODFUNCCX, ' +
    '  :NUMCAIXA, :SERIEECF, :NUMCUPOM, :NUMSERIEEQUIP, :NUMTRANSVENDA, NULL, 0, :NUMREGIAO)';

  SQL_ORA_PCNFSAID =
    'INSERT INTO PCNFSAID (NUMTRANSVENDA, NUMNOTA, NUMNOTAORIGEM, SERIE, ESPECIE, CODFISCAL, NUMORCA, ' +
    '  NUMORCAFILIAL, CODCONT, CODDOC, CODFILIAL, CODCLI, CODPRACA, CODUSUR, NUMPREVENDA, HORAEMISSAO, ' +
    '  CODSUPERVISOR, CODPLPAG, DTSAIDA, DTENTREGA, CAIXA, CODEMITENTE, CONDVENDA, TIPOVENDA, NUMITENS, ' +
    '  VLTABELA, NUMCAIXAFISCAL, PRAZOMEDIO, VLDESCONTO, VLFRETE, VLOUTRASDESP, VLTOTAL, VLTOTGER, ' +
    '  CONTADORCUPOMFISCAL, VLCUSTOREAL, VLCUSTOFIN, VLCUSTOREP, TOTPESO, TOTVOLUME, STRIBUT, SERIEECF, ' +
    '  NUMSERIEEQUIP, CODUSUR2, CODUSUR3, CODUSUR4, DOCEMISSAO, DTSAIDANF, COMISSAO2, COMISSAO3, COMISSAO4, ' +
    '  CHAVENFE, SITUACAONFE, PROTOCOLONFE, TIPOEMISSAO, QRCODENFCE, DTHORAAUTORIZACAOSEFAZ, ' +
    '  CODIBGE, CODMUNICIPIO, PONTOSDOTZ, NUMREGIAO, ICMSRETIDO, BCST, COMISSAO, CODCOB, NUMPED, NUMCAR, ' +
    '  NUMCUPOM, VLCUSTOCONT, VLTRIBUTOS, AMBIENTE, VERSAOROTINA, IDENTIFICARCLIENTENFCE) ' +
    'VALUES (:NUMTRANSVENDA, :NUMNOTA, :NUMNOTA, :SERIE, :ESPECIE, :CODFISCAL, 0, ' +
    '  0, :CODCONT, :CODFISCAL, :CODFILIAL, :CODCLI, :CODPRACA, :CODUSUR, 0, :HORAEMISSAO, ' +
    '  :CODSUPERVISOR, :CODPLPAG, :DTSAIDA, TRUNC(:DTENTREGA), :CAIXA, :CODEMITENTE, 1, :TIPOVENDA, :NUMITENS, ' +
    '  :VLTABELA, :NUMCAIXAFISCAL, :PRAZOMEDIO, :VLDESCONTO, :VLFRETE, :VLOUTRASDESP, :VLTOTAL, :VLTOTAL, ' +
    '  0, :VLCUSTOREAL, :VLCUSTOFIN, 0, :TOTPESO, :TOTVOLUME, 0, :SERIEECF, ' +
    '  :NUMSERIEEQUIP, 0, 0, 0, :DOCEMISSAO, :DTSAIDA, 0, 0, 0, ' +
    '  :CHAVENFE, :SITUACAONFE, :PROTOCOLONFE, :TIPOEMISSAO, :QRCODENFCE, :DTHORAAUTORIZACAOSEFAZ, ' +
    '  (SELECT CODMUN FROM PCFILIAL WHERE CODIGO = :CODFILIAL), ' +
    '  (SELECT CODCIDADE FROM PCCIDADE WHERE CODIBGE IN (SELECT CODMUN FROM PCFILIAL WHERE CODIGO = :CODFILIAL) AND ROWNUM <= 1), ' +
    '  0, :NUMREGIAO, 0, 0, :COMISSAO, :CODCOB, :NUMPED, 0, ' +
    '  :NUMCUPOM, :VLCUSTOCONT, :VLTRIBUTOS, :AMBIENTE, :VERSAOROTINA, ''N'')';

  SQL_ORA_CUSTO_PCPEDC =
    'UPDATE PCPEDC SET ' +
    ' VLCUSTOFIN = (SELECT SUM(NVL(QT,0)*NVL(VLCUSTOFIN,0)) FROM PCPEDI WHERE NUMPED = :NUMPED), ' +
    ' VLCUSTOREAL = (SELECT SUM(NVL(QT,0)*NVL(VLCUSTOREAL,0)) FROM PCPEDI WHERE NUMPED = :NUMPED) ' +
    'WHERE NUMPED = :NUMPED';

  SQL_ORA_CUSTO_PCNFSAID =
    'UPDATE PCNFSAID SET ' +
    ' VLCUSTOFIN = (SELECT SUM(NVL(QTCONT,0)*NVL(CUSTOFIN,0)) FROM PCMOV WHERE NUMTRANSVENDA = :NUMTRANSVENDA), ' +
    ' VLCUSTOREAL = (SELECT SUM(NVL(QTCONT,0)*NVL(CUSTOREAL,0)) FROM PCMOV WHERE NUMTRANSVENDA = :NUMTRANSVENDA) ' +
    'WHERE NUMTRANSVENDA = :NUMTRANSVENDA';

  SQL_ORA_CLIENTE = 'UPDATE PCCLIENT SET DTULTCOMP = TRUNC(SYSDATE) WHERE CODCLI = :CODCLI';

  SQL_ORA_TRAVA_PCEST =
    'SELECT CODPROD FROM PCEST WHERE CODFILIAL = :CODFILIAL ' +
    '   AND EXISTS (SELECT CODPROD FROM PCMOV WHERE NUMTRANSVENDA = :NUMTRANSVENDA AND CODPROD = PCEST.CODPROD) ' +
    'FOR UPDATE';

  { "Update em PCEST - S" do 2030. }
  SQL_ORA_PCEST =
    'UPDATE PCEST SET ' +
    '  QTVENDDIA = NVL(QTVENDDIA,0) + (:QT), ' +
    '  VLVENDDIA = NVL(VLVENDDIA,0) + (:VLVENDA), ' +
    '  VLCUSTODIAREAL = NVL(VLCUSTODIAREAL,0) + (:VLCUSTOREAL), ' +
    '  QTVENDMES = NVL(QTVENDMES,0) + (:QT), ' +
    '  VLVENDMES = NVL(VLVENDMES,0) + (:VLVENDA), ' +
    '  VLCUSTOMESREAL = NVL(VLCUSTOMESREAL,0) + (:VLCUSTOREAL), ' +
    '  DTULTSAIDA = TRUNC(SYSDATE), ' +
    '  DTULTFAT = TRUNC(SYSDATE) ' +
    'WHERE CODPROD = :CODPROD AND CODFILIAL = :CODFILIAL';

  { "Insert em PCPREST" do 2030 + campos Payment Hub (BIN 39). }
  SQL_ORA_PCPREST =
    'INSERT INTO PCPREST (NUMPED, NUMTRANSVENDA, DUPLIC, PREST, CODFILIAL, CODCLI, CODUSUR, VALOR, ' +
    '  VALORORIG, CODCOB, CODCOBORIG, DTVENC, DTVENCORIG, DTEMISSAO, OPERACAO, STATUS, CODSUPERVISOR, ' +
    '  VLTXBOLETO, VALORLIQCOM, PERCOM, CODFUNCVEND, NUMCHECKOUT, CODFUNCCHECKOUT, NUMCAR, ' +
    '  NUMCONTACORRENTE, CODUSUR2, CODUSUR3, CODUSUR4, PERCOM2, PERCOM3, PERCOM4, TXPERM, CODCOBSEFAZ, ' +
    '  NSUPAGDIGITAL, NUMTRANSPAGDIGITAL, NSUTEF, CODAUTORIZACAOTEF, TIPOOPERACAOTEF, ' +
    '  PARCELAMENTOTEF, PRESTTEF, CODBANDEIRATEF, NSUHOST) ' +
    'VALUES (:NUMPED, :NUMTRANSVENDA, :DUPLIC, :PREST, :CODFILIAL, :CODCLI, :CODUSUR, :VALOR, ' +
    '  :VALOR, :CODCOB, :CODCOB, :DTVENC, :DTVENC, :DTEMISSAO, ''N'', ''A'', :CODSUPERVISOR, ' +
    '  0, :VALOR, :PERCOM, :CODFUNCVEND, :NUMCHECKOUT, :CODFUNCCHECKOUT, 0, ' +
    '  0, 0, 0, 0, 0, 0, 0, 0, :CODCOBSEFAZ, ' +
    '  :NSUPAGDIGITAL, :NUMTRANSPAGDIGITAL, :NSUTEF, :CODAUTORIZACAOTEF, :TIPOOPERACAOTEF, ' +
    '  :PARCELAMENTOTEF, :PRESTTEF, :CODBANDEIRATEF, :NSUHOST)';

  SQL_ORA_PCNFBASE =
    'INSERT INTO PCNFBASE (NUMTRANSVENDA, ALIQUOTA, VLBASE, VLICMS, CODCONT, TIPO) ' +
    'VALUES (:NUMTRANSVENDA, :ALIQUOTA, :VLBASE, :VLICMS, :CODCONT, 1)';

{ TRepoVendaWinThor }

constructor TRepoVendaWinThor.Create(AConexoes: TConexoes; const AVersaoRotina: string);
begin
  inherited Create;
  FConexoes := AConexoes;
  FVersao := AVersaoRotina;
end;

function TRepoVendaWinThor.Ora: TFDConnection;
begin
  Result := FConexoes.WinThor;
end;

function TRepoVendaWinThor.Proximo(const ATabela, ACampo, AWhere: string): Int64;
var
  Q: TFDQuery;
  W: string;
begin
  { Helper genérico do dm00000 do 2030. Roda dentro da transação da venda: o FOR UPDATE segura o número
    até o commit, como no original. }
  W := '';
  if AWhere <> '' then
    W := ' WHERE ' + AWhere;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := Format('SELECT NVL(%s, 1) FROM %s%s FOR UPDATE', [ACampo, ATabela, W]);
    Q.Open;
    if Q.IsEmpty then
      raise EPDVErro.CreateFmt('Não foi encontrado %s.%s%s no WinThor.', [ATabela, ACampo, W]);
    Result := Q.Fields[0].AsLargeInt;
    Q.Close;
    Q.SQL.Text := Format('UPDATE %s SET %s = NVL(%s, 1) + 1%s', [ATabela, ACampo, ACampo, W]);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TRepoVendaWinThor.ProximoNumTransItem: Int64;
{ O 2030 usa só DFSEQ_PCMOVCOMPLE.NEXTVAL. Se a sequence estiver atrás do maior NUMTRANSITEM
  já gravado (comum após restore do BDTESTE), o INSERT em PCMOV/PCMOVCOMPLE quebra com ORA-00001.
  Sem ALTER SEQUENCE (DDL faz commit implícito e estragaria a transação da venda): consome NEXTVAL
  até ficar acima do MAX das duas tabelas. }
var
  Q: TFDQuery;
  MaxExistente: Int64;
  Tentativas: Integer;
const
  MaxTentativas = 10000;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_ORA_MAX_TRANSITEM;
    Q.Open;
    MaxExistente := Q.Fields[0].AsLargeInt;
    Q.Close;

    Q.SQL.Text := SQL_ORA_TRANSITEM;
    Tentativas := 0;
    repeat
      Inc(Tentativas);
      if Tentativas > MaxTentativas then
        raise EPDVErro.Create(
          'DFSEQ_PCMOVCOMPLE está muito atrás de PCMOV/PCMOVCOMPLE. Peça ao DBA para alinhar a sequence.');
      Q.Open;
      Result := Q.Fields[0].AsLargeInt;
      Q.Close;
    until Result > MaxExistente;
  finally
    Q.Free;
  end;
end;

function TRepoVendaWinThor.JaEnviada(AQLocal: TFDQuery; const AContexto: TContextoPDV;
  out ANumTransVenda, ANumPed: Int64): Boolean;
var
  Q: TFDQuery;
begin
  ANumTransVenda := 0;
  ANumPed := 0;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_ORA_EXISTE;
    Q.ParamByName('NUMNOTA').AsInteger := AQLocal.FieldByName('NUMNOTA').AsInteger;
    Q.ParamByName('CODFILIAL').AsString := Trim(AQLocal.FieldByName('CODFILIAL').AsString);
    Q.ParamByName('CAIXA').AsInteger := AQLocal.FieldByName('NUMCX').AsInteger;
    Q.ParamByName('DTSAIDA').AsDateTime := DateOf(AQLocal.FieldByName('DTSAIDA').AsDateTime);
    Q.Open;
    Result := not Q.IsEmpty;
    if Result then
    begin
      ANumTransVenda := Q.Fields[0].AsLargeInt;
      ANumPed := Q.Fields[1].AsLargeInt;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoVendaWinThor.Enviar(const AContexto: TContextoPDV; ANumNota: Integer): TEnvioNota;
var
  QNF, QIt, QCr, QBase, Q: TFDQuery;
  CodFilial, CodCob: string;
  CodCli, CodUsur, CodSup, CodFunc, NumCx, NumSeq: Integer;
  DtSaida: TDateTime;
  NumTransItem, NAut: Int64;
  VlSubTot, VlIcms: Double;
begin
  Result := Default(TEnvioNota);
  Result.NumNota := ANumNota;

  QNF := FConexoes.NovaQueryLocal;
  QIt := FConexoes.NovaQueryLocal;
  QCr := FConexoes.NovaQueryLocal;
  QBase := FConexoes.NovaQueryLocal;
  Q := FConexoes.NovaQueryWinThor;
  try
    QNF.SQL.Text := SQL_FB_NFSAID;
    QNF.ParamByName('NUMNOTA').AsInteger := ANumNota;
    QNF.Open;
    if QNF.IsEmpty then
      raise EPDVErro.CreateFmt('Nota fiscal %d sem cabeçalho no banco local.', [ANumNota]);
    QIt.SQL.Text := SQL_FB_SAIDAI;
    QIt.ParamByName('NUMNOTA').AsInteger := ANumNota;
    QIt.Open;
    if QIt.IsEmpty then
      raise EPDVErro.CreateFmt('Nota fiscal %d sem itens no banco local.', [ANumNota]);
    QCr.SQL.Text := SQL_FB_CRECEBER;
    QCr.ParamByName('NUMNOTA').AsInteger := ANumNota;
    QCr.Open;
    QBase.SQL.Text := SQL_FB_NFBASE;
    QBase.ParamByName('NUMNOTA').AsInteger := ANumNota;
    QBase.Open;

    CodFilial := Trim(QNF.FieldByName('CODFILIAL').AsString);
    CodCli := QNF.FieldByName('CODCLI').AsInteger;
    CodUsur := QNF.FieldByName('CODVEND').AsInteger;
    CodSup := QNF.FieldByName('CODSUP').AsInteger;
    CodFunc := QNF.FieldByName('CODFUNC').AsInteger;
    NumCx := QNF.FieldByName('NUMCX').AsInteger;
    CodCob := Trim(QNF.FieldByName('CODCOB').AsString);
    DtSaida := DateOf(QNF.FieldByName('DTSAIDA').AsDateTime);

    FConexoes.ConectarWinThor;
    if JaEnviada(QNF, AContexto, Result.NumTransVenda, Result.NumPed) then
    begin
      Result.JaExistia := True;
      Exit;
    end;

    Ora.StartTransaction;
    try
      { 1. numeração }
      Result.NumTransVenda := Proximo('PCCONSUM', 'PROXNUMTRANSVENDA', '');
      Result.NumPed := Proximo('PCUSUARI', 'PROXNUMPED', Format('CODUSUR = %d', [CodUsur]));

      { 2. itens: PCPEDI, PCMOV, PCMOVCOMPLE }
      NumSeq := 0;
      QIt.First;
      while not QIt.Eof do
      begin
        Inc(NumSeq);
        Q.SQL.Text := SQL_ORA_PCPEDI;
        Q.ParamByName('NUMPED').AsLargeInt := Result.NumPed;
        Q.ParamByName('DATA').AsDateTime := DtSaida;
        Q.ParamByName('CODCLI').AsInteger := CodCli;
        Q.ParamByName('CODPROD').AsInteger := QIt.FieldByName('CODPROD').AsInteger;
        Q.ParamByName('CODUSUR').AsInteger := CodUsur;
        Q.ParamByName('QT').AsFloat := QIt.FieldByName('QT').AsFloat;
        Q.ParamByName('PVENDA').AsFloat := QIt.FieldByName('PVENDA').AsFloat;
        Q.ParamByName('PTABELA').AsFloat := QIt.FieldByName('PTABELA').AsFloat;
        Q.ParamByName('VLCUSTOFIN').AsFloat := QIt.FieldByName('CUSTOFIN').AsFloat;
        Q.ParamByName('VLCUSTOREAL').AsFloat := QIt.FieldByName('CUSTOREAL').AsFloat;
        Q.ParamByName('PERCOM').AsFloat := QIt.FieldByName('PERCOM').AsFloat;
        Q.ParamByName('NUMSEQ').AsInteger := NumSeq;
        Q.ParamByName('CODAUXILIAR').AsLargeInt := Round(QIt.FieldByName('CODBARRA').AsFloat);
        Q.ParamByName('VLCUSTOCONT').AsFloat := QIt.FieldByName('CUSTOCONT').AsFloat;
        Q.ParamByName('CODST').AsInteger := QIt.FieldByName('CODST').AsInteger;
        Q.ParamByName('CODFILIALRETIRA').AsString := CodFilial;
        Q.ParamByName('PERDESCCUSTO').AsFloat := QIt.FieldByName('PERDESCCUSTO').AsFloat;
        Q.ParamByName('CODICMTAB').AsFloat := QIt.FieldByName('CODICMTAB').AsFloat;
        Q.ParamByName('IVA').AsFloat := QIt.FieldByName('IVA').AsFloat;
        Q.ParamByName('ALIQICMS1').AsFloat := QIt.FieldByName('ALIQICMS1').AsFloat;
        Q.ParamByName('ALIQICMS2').AsFloat := QIt.FieldByName('ALIQICMS2').AsFloat;
        Q.ParamByName('PAUTA').AsFloat := QIt.FieldByName('PAUTA').AsFloat;
        Q.ParamByName('PERCBASEREDST').AsFloat := QIt.FieldByName('PERCBASEREDST').AsFloat;
        Q.ParamByName('PERCBASERED').AsFloat := QIt.FieldByName('PERCBASERED').AsFloat;
        Q.ParamByName('CUSTOFINEST').AsFloat := QIt.FieldByName('CUSTOFINESTOQUE').AsFloat;
        Q.ExecSQL;

        NumTransItem := ProximoNumTransItem;
        Q.SQL.Text := SQL_ORA_PCMOV;
        Q.ParamByName('NUMTRANSVENDA').AsLargeInt := Result.NumTransVenda;
        Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
        Q.ParamByName('CODFISCAL').AsInteger := QIt.FieldByName('CODFISCALITEM').AsInteger;
        Q.ParamByName('CODFILIAL').AsString := CodFilial;
        Q.ParamByName('CODCLI').AsInteger := CodCli;
        Q.ParamByName('CODPLPAG').AsInteger := QNF.FieldByName('CODPLPAG').AsInteger;
        Q.ParamByName('CODUSUR').AsInteger := CodUsur;
        Q.ParamByName('DTMOV').AsDateTime := DtSaida;
        Q.ParamByName('NUMREGIAO').AsInteger := QNF.FieldByName('NUMREGIAO').AsInteger;
        Q.ParamByName('CODST').AsInteger := QIt.FieldByName('CODST').AsInteger;
        Q.ParamByName('SITTRIBUT').AsString := Trim(QIt.FieldByName('SITTRIBUT').AsString);
        Q.ParamByName('CODPROD').AsInteger := QIt.FieldByName('CODPROD').AsInteger;
        Q.ParamByName('QT').AsFloat := QIt.FieldByName('QT').AsFloat;
        Q.ParamByName('PTABELA').AsFloat := QIt.FieldByName('PTABELA').AsFloat;
        Q.ParamByName('PUNIT').AsFloat := QIt.FieldByName('PVENDA').AsFloat;
        Q.ParamByName('CUSTOCONT').AsFloat := QIt.FieldByName('CUSTOCONT').AsFloat;
        Q.ParamByName('CUSTOULTENT').AsFloat := QIt.FieldByName('CUSTOULTENT').AsFloat;
        Q.ParamByName('CUSTOREAL').AsFloat := QIt.FieldByName('CUSTOREAL').AsFloat;
        Q.ParamByName('CUSTOFIN').AsFloat := QIt.FieldByName('CUSTOFIN').AsFloat;
        Q.ParamByName('PERCICM').AsFloat := QIt.FieldByName('PERICM').AsFloat;
        Q.ParamByName('PERCOM').AsFloat := QIt.FieldByName('PERCOM').AsFloat;
        Q.ParamByName('VLDESCRODAPE').AsFloat := QIt.FieldByName('VLDESCRODAPE').AsFloat;
        Q.ParamByName('VLFRETE').AsFloat := QIt.FieldByName('VLFRETE').AsFloat;
        Q.ParamByName('VLOUTROS').AsFloat := QIt.FieldByName('VLOUTRAS').AsFloat;
        Q.ParamByName('NUMSEQ').AsInteger := NumSeq;
        Q.ParamByName('CODAUXILIAR').AsLargeInt := Round(QIt.FieldByName('CODBARRA').AsFloat);
        Q.ParamByName('NUMPED').AsLargeInt := Result.NumPed;
        Q.ParamByName('BASEICMS').AsFloat := QIt.FieldByName('BASEICMS').AsFloat;
        Q.ParamByName('CODECF').AsString := Trim(QIt.FieldByName('CODECF').AsString);
        Q.ParamByName('PERDESCCUSTO').AsFloat := QIt.FieldByName('PERDESCCUSTO').AsFloat;
        Q.ParamByName('CODICMTAB').AsFloat := QIt.FieldByName('CODICMTAB').AsFloat;
        Q.ParamByName('NUMTRANSITEM').AsLargeInt := NumTransItem;
        Q.ParamByName('PERPIS').AsFloat := QIt.FieldByName('PERPIS').AsFloat;
        Q.ParamByName('PERCOFINS').AsFloat := QIt.FieldByName('PERCOFINS').AsFloat;
        Q.ParamByName('VLPIS').AsFloat := QIt.FieldByName('VLPIS').AsFloat;
        Q.ParamByName('VLCOFINS').AsFloat := QIt.FieldByName('VLCOFINS').AsFloat;
        Q.ParamByName('CODSITTRIBPISCOFINS').AsInteger := QIt.FieldByName('CODSITTRIBPISCOFINS').AsInteger;
        Q.ParamByName('VLBASEPISCOFINS').AsFloat := QIt.FieldByName('VLBASEPISCOFINS').AsFloat;
        Q.ParamByName('CUSTOFINEST').AsFloat := QIt.FieldByName('CUSTOFINESTOQUE').AsFloat;
        Q.ParamByName('IVA').AsFloat := QIt.FieldByName('IVA').AsFloat;
        Q.ParamByName('ALIQICMS1').AsFloat := QIt.FieldByName('ALIQICMS1').AsFloat;
        Q.ParamByName('ALIQICMS2').AsFloat := QIt.FieldByName('ALIQICMS2').AsFloat;
        Q.ParamByName('PAUTA').AsFloat := QIt.FieldByName('PAUTA').AsFloat;
        Q.ParamByName('PERCBASEREDST').AsFloat := QIt.FieldByName('PERCBASEREDST').AsFloat;
        Q.ParamByName('PERCBASERED').AsFloat := QIt.FieldByName('PERCBASERED').AsFloat;
        Q.ExecSQL;

        VlSubTot := QIt.FieldByName('VLSUBTOT').AsFloat;
        VlIcms := SimpleRoundTo(QIt.FieldByName('BASEICMS').AsFloat * QIt.FieldByName('PERICM').AsFloat / 100, -4);
        Q.SQL.Text := SQL_ORA_PCMOVCOMPLE;
        Q.ParamByName('NUMTRANSITEM').AsLargeInt := NumTransItem;
        Q.ParamByName('VLSUBTOTITEM').AsFloat := VlSubTot;
        Q.ParamByName('VLITEMTRIBUTOS').AsFloat := QIt.FieldByName('VLITEMTRIBUTOS').AsFloat;
        Q.ParamByName('VLICMS').AsFloat := VlIcms;
        Q.ExecSQL;

        QIt.Next;
      end;

      { 3. cabeçalho: PCPEDC e PCNFSAID }
      Q.SQL.Text := SQL_ORA_PCPEDC;
      Q.ParamByName('VERSAOROTINA').AsString := Copy(FVersao, 1, 40);
      Q.ParamByName('NUMPED').AsLargeInt := Result.NumPed;
      Q.ParamByName('DATA').AsDateTime := DtSaida;
      Q.ParamByName('VLTOTAL').AsFloat := QNF.FieldByName('VLTOTAL').AsFloat;
      Q.ParamByName('CODCLI').AsInteger := CodCli;
      Q.ParamByName('CODUSUR').AsInteger := CodUsur;
      Q.ParamByName('VLTABELA').AsFloat := QNF.FieldByName('VLTABELA').AsFloat;
      Q.ParamByName('CODFILIAL').AsString := CodFilial;
      Q.ParamByName('VLDESCONTO').AsFloat := QNF.FieldByName('VLDESCONTO').AsFloat;
      Q.ParamByName('TIPOVENDA').AsString := Trim(QNF.FieldByName('TIPOVENDA').AsString);
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ParamByName('VLCUSTOREAL').AsFloat := QNF.FieldByName('VLCUSTOREAL').AsFloat;
      Q.ParamByName('VLCUSTOFIN').AsFloat := QNF.FieldByName('VLCUSTOFIN').AsFloat;
      Q.ParamByName('VLFRETE').AsFloat := QNF.FieldByName('VLFRETE').AsFloat;
      Q.ParamByName('VLOUTRASDESP').AsFloat := QNF.FieldByName('VLOUTRAS').AsFloat;
      Q.ParamByName('PRAZOMEDIO').AsInteger := QNF.FieldByName('PRAZOMEDIO').AsInteger;
      Q.ParamByName('TOTPESO').AsFloat := QNF.FieldByName('TOTPESO').AsFloat;
      Q.ParamByName('TOTVOLUME').AsFloat := QNF.FieldByName('TOTVOLUME').AsFloat;
      Q.ParamByName('CODPRACA').AsInteger := QNF.FieldByName('CODPRACA').AsInteger;
      Q.ParamByName('NUMITENS').AsInteger := QNF.FieldByName('NUMITENS').AsInteger;
      Q.ParamByName('CODEMITENTE').AsInteger := CodFunc;
      Q.ParamByName('CODCOB').AsString := CodCob;
      Q.ParamByName('CODSUPERVISOR').AsInteger := CodSup;
      Q.ParamByName('NUMCAIXAFISCAL').AsInteger := AContexto.Parametros.NumCxFiscal;
      Q.ParamByName('DTENTREGA').AsDateTime := DtSaida;
      Q.ParamByName('PERDESC').AsFloat := 0;
      if QNF.FieldByName('VLTABELA').AsFloat > 0 then
        Q.ParamByName('PERDESC').AsFloat :=
          SimpleRoundTo(QNF.FieldByName('VLDESCONTO').AsFloat * 100 / QNF.FieldByName('VLTABELA').AsFloat, -4);
      Q.ParamByName('CODPLPAG').AsInteger := QNF.FieldByName('CODPLPAG').AsInteger;
      Q.ParamByName('CODFUNCCX').AsInteger := CodFunc;
      Q.ParamByName('NUMCAIXA').AsInteger := NumCx;
      Q.ParamByName('SERIEECF').AsString := Trim(QNF.FieldByName('SERIEECF').AsString);
      Q.ParamByName('NUMCUPOM').AsInteger := QNF.FieldByName('NUMCUPOM').AsInteger;
      Q.ParamByName('NUMSERIEEQUIP').AsString := NUMSERIEEQUIP_NOTAFISCAL;
      Q.ParamByName('NUMTRANSVENDA').AsLargeInt := Result.NumTransVenda;
      Q.ParamByName('NUMREGIAO').AsInteger := QNF.FieldByName('NUMREGIAO').AsInteger;
      Q.ExecSQL;

      Q.SQL.Text := SQL_ORA_PCNFSAID;
      Q.ParamByName('NUMTRANSVENDA').AsLargeInt := Result.NumTransVenda;
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ParamByName('SERIE').AsString := Trim(QNF.FieldByName('SERIE').AsString);
      Q.ParamByName('ESPECIE').AsString := Trim(QNF.FieldByName('ESPECIE').AsString);
      Q.ParamByName('CODFISCAL').AsInteger := QNF.FieldByName('CODFISCAL').AsInteger;
      Q.ParamByName('CODCONT').AsInteger := QNF.FieldByName('CODCONT').AsInteger;
      Q.ParamByName('CODFILIAL').AsString := CodFilial;
      Q.ParamByName('CODCLI').AsInteger := CodCli;
      Q.ParamByName('CODPRACA').AsInteger := QNF.FieldByName('CODPRACA').AsInteger;
      Q.ParamByName('CODUSUR').AsInteger := CodUsur;
      Q.ParamByName('HORAEMISSAO').AsString := Trim(QNF.FieldByName('HORAEMISSAO').AsString);
      Q.ParamByName('CODSUPERVISOR').AsInteger := CodSup;
      Q.ParamByName('CODPLPAG').AsInteger := QNF.FieldByName('CODPLPAG').AsInteger;
      Q.ParamByName('DTSAIDA').AsDateTime := DtSaida;
      Q.ParamByName('DTENTREGA').AsDateTime := DtSaida;
      Q.ParamByName('CAIXA').AsInteger := NumCx;
      Q.ParamByName('CODEMITENTE').AsInteger := CodFunc;
      Q.ParamByName('TIPOVENDA').AsString := Trim(QNF.FieldByName('TIPOVENDA').AsString);
      Q.ParamByName('NUMITENS').AsInteger := QNF.FieldByName('NUMITENS').AsInteger;
      Q.ParamByName('VLTABELA').AsFloat := QNF.FieldByName('VLTABELA').AsFloat;
      Q.ParamByName('NUMCAIXAFISCAL').AsInteger := AContexto.Parametros.NumCxFiscal;
      Q.ParamByName('PRAZOMEDIO').AsInteger := QNF.FieldByName('PRAZOMEDIO').AsInteger;
      Q.ParamByName('VLDESCONTO').AsFloat := QNF.FieldByName('VLDESCONTO').AsFloat;
      Q.ParamByName('VLFRETE').AsFloat := QNF.FieldByName('VLFRETE').AsFloat;
      Q.ParamByName('VLOUTRASDESP').AsFloat := QNF.FieldByName('VLOUTRAS').AsFloat;
      Q.ParamByName('VLTOTAL').AsFloat := QNF.FieldByName('VLTOTAL').AsFloat;
      Q.ParamByName('VLCUSTOREAL').AsFloat := QNF.FieldByName('VLCUSTOREAL').AsFloat;
      Q.ParamByName('VLCUSTOFIN').AsFloat := QNF.FieldByName('VLCUSTOFIN').AsFloat;
      Q.ParamByName('TOTPESO').AsFloat := QNF.FieldByName('TOTPESO').AsFloat;
      Q.ParamByName('TOTVOLUME').AsFloat := QNF.FieldByName('TOTVOLUME').AsFloat;
      Q.ParamByName('SERIEECF').AsString := Trim(QNF.FieldByName('SERIEECF').AsString);
      Q.ParamByName('NUMSERIEEQUIP').AsString := NUMSERIEEQUIP_NOTAFISCAL;
      { Dados da NFC-e: ficam vazios até a etapa da NFC-e (certificado A1 e CSC). }
      Q.ParamByName('DOCEMISSAO').AsString := DOCEMISSAO_NFCE;
      if Trim(QNF.FieldByName('CHAVENFCE').AsString) <> '' then
      begin
        Q.ParamByName('CHAVENFE').AsString := Trim(QNF.FieldByName('CHAVENFCE').AsString);
        Q.ParamByName('SITUACAONFE').AsInteger := StrToIntDef(Trim(QNF.FieldByName('SITUACAONFCE').AsString), 0);
        Q.ParamByName('PROTOCOLONFE').AsString := Trim(QNF.FieldByName('PROTOCOLONFCE').AsString);
        Q.ParamByName('QRCODENFCE').AsString := QNF.FieldByName('QRCODENFCE').AsString;
      end
      else
      begin
        Q.ParamByName('CHAVENFE').DataType := ftString;
        Q.ParamByName('CHAVENFE').Clear;
        Q.ParamByName('SITUACAONFE').DataType := ftInteger;
        Q.ParamByName('SITUACAONFE').Clear;
        Q.ParamByName('PROTOCOLONFE').DataType := ftString;
        Q.ParamByName('PROTOCOLONFE').Clear;
        Q.ParamByName('QRCODENFCE').DataType := ftString;
        Q.ParamByName('QRCODENFCE').Clear;
      end;
      Q.ParamByName('TIPOEMISSAO').AsString := '1';
      Q.ParamByName('DTHORAAUTORIZACAOSEFAZ').DataType := ftDateTime;
      Q.ParamByName('DTHORAAUTORIZACAOSEFAZ').Clear;
      Q.ParamByName('NUMREGIAO').AsInteger := QNF.FieldByName('NUMREGIAO').AsInteger;
      Q.ParamByName('COMISSAO').AsFloat := QNF.FieldByName('VLCOMISSAO').AsFloat;
      Q.ParamByName('CODCOB').AsString := CodCob;
      Q.ParamByName('NUMPED').AsLargeInt := Result.NumPed;
      Q.ParamByName('NUMCUPOM').AsInteger := QNF.FieldByName('NUMCUPOM').AsInteger;
      Q.ParamByName('VLCUSTOCONT').AsFloat := QNF.FieldByName('VLCUSTOCONT').AsFloat;
      Q.ParamByName('VLTRIBUTOS').AsFloat := QNF.FieldByName('VLTRIBUTOS').AsFloat;
      Q.ParamByName('AMBIENTE').AsString := Trim(QNF.FieldByName('AMBIENTE').AsString);
      { PCNFSAID.VERSAOROTINA VARCHAR2(20) — PCPEDC aceita 40. }
      Q.ParamByName('VERSAOROTINA').AsString := Copy(FVersao, 1, 20);
      Q.ExecSQL;

      Q.SQL.Text := SQL_ORA_CUSTO_PCPEDC;
      Q.ParamByName('NUMPED').AsLargeInt := Result.NumPed;
      Q.ExecSQL;
      Q.SQL.Text := SQL_ORA_CUSTO_PCNFSAID;
      Q.ParamByName('NUMTRANSVENDA').AsLargeInt := Result.NumTransVenda;
      Q.ExecSQL;
      Q.SQL.Text := SQL_ORA_CLIENTE;
      Q.ParamByName('CODCLI').AsInteger := CodCli;
      Q.ExecSQL;

      { 4. PCEST (mesma trava FOR UPDATE do 2030 antes de atualizar). }
      Q.SQL.Text := SQL_ORA_TRAVA_PCEST;
      Q.ParamByName('CODFILIAL').AsString := CodFilial;
      Q.ParamByName('NUMTRANSVENDA').AsLargeInt := Result.NumTransVenda;
      Q.Open;
      Q.Close;
      QIt.First;
      while not QIt.Eof do
      begin
        Q.SQL.Text := SQL_ORA_PCEST;
        Q.ParamByName('QT').AsFloat := QIt.FieldByName('QT').AsFloat;
        Q.ParamByName('VLVENDA').AsFloat := QIt.FieldByName('QT').AsFloat * QIt.FieldByName('PVENDA').AsFloat;
        Q.ParamByName('VLCUSTOREAL').AsFloat := QIt.FieldByName('QT').AsFloat * QIt.FieldByName('CUSTOREAL').AsFloat;
        Q.ParamByName('CODPROD').AsInteger := QIt.FieldByName('CODPROD').AsInteger;
        Q.ParamByName('CODFILIAL').AsString := CodFilial;
        Q.ExecSQL;
        QIt.Next;
      end;

      { 5. PCPREST, uma por pagamento (CRECEBER). }
      QCr.First;
      while not QCr.Eof do
      begin
        Q.SQL.Text := SQL_ORA_PCPREST;
        Q.ParamByName('NUMPED').AsLargeInt := Result.NumPed;
        Q.ParamByName('NUMTRANSVENDA').AsLargeInt := Result.NumTransVenda;
        Q.ParamByName('DUPLIC').AsInteger := ANumNota;
        Q.ParamByName('PREST').AsString := QCr.FieldByName('PREST').AsString;
        Q.ParamByName('CODFILIAL').AsString := CodFilial;
        Q.ParamByName('CODCLI').AsInteger := CodCli;
        Q.ParamByName('CODUSUR').AsInteger := CodUsur;
        Q.ParamByName('VALOR').AsFloat := QCr.FieldByName('VALOR').AsFloat;
        Q.ParamByName('CODCOB').AsString := Trim(QCr.FieldByName('CODCOB').AsString);
        Q.ParamByName('DTVENC').AsDateTime := DateOf(QCr.FieldByName('DTVENC').AsDateTime);
        Q.ParamByName('DTEMISSAO').AsDateTime := DateOf(QCr.FieldByName('DTEMISSAO').AsDateTime);
        Q.ParamByName('CODSUPERVISOR').AsInteger := CodSup;
        Q.ParamByName('PERCOM').AsFloat := QCr.FieldByName('PERCOM').AsFloat;
        Q.ParamByName('CODFUNCVEND').AsInteger := CodFunc;
        Q.ParamByName('NUMCHECKOUT').AsInteger := NumCx;
        Q.ParamByName('CODFUNCCHECKOUT').AsInteger := CodFunc;
        if Trim(QCr.FieldByName('CODCOBSEFAZ').AsString) <> '' then
          Q.ParamByName('CODCOBSEFAZ').AsString := Trim(QCr.FieldByName('CODCOBSEFAZ').AsString)
        else
        begin
          Q.ParamByName('CODCOBSEFAZ').DataType := ftString;
          Q.ParamByName('CODCOBSEFAZ').Clear;
        end;
        if (QCr.FindField('NSUPAGDIGITAL') <> nil) and
          (Trim(QCr.FieldByName('NSUPAGDIGITAL').AsString) <> '') then
          Q.ParamByName('NSUPAGDIGITAL').AsString :=
            Copy(Trim(QCr.FieldByName('NSUPAGDIGITAL').AsString), 1, 200)
        else
        begin
          Q.ParamByName('NSUPAGDIGITAL').DataType := ftString;
          Q.ParamByName('NSUPAGDIGITAL').Clear;
        end;
        if (QCr.FindField('NUMTRANSPAGDIGITAL') <> nil) and
          (Trim(QCr.FieldByName('NUMTRANSPAGDIGITAL').AsString) <> '') then
          Q.ParamByName('NUMTRANSPAGDIGITAL').AsString :=
            Copy(Trim(QCr.FieldByName('NUMTRANSPAGDIGITAL').AsString), 1, 200)
        else
        begin
          Q.ParamByName('NUMTRANSPAGDIGITAL').DataType := ftString;
          Q.ParamByName('NUMTRANSPAGDIGITAL').Clear;
        end;
        if (QCr.FindField('NSUTEF') <> nil) and (Trim(QCr.FieldByName('NSUTEF').AsString) <> '') then
          Q.ParamByName('NSUTEF').AsString := Copy(Trim(QCr.FieldByName('NSUTEF').AsString), 1, 128)
        else
        begin
          Q.ParamByName('NSUTEF').DataType := ftString;
          Q.ParamByName('NSUTEF').Clear;
        end;
        if (QCr.FindField('CODAUTORIZACAOTEF') <> nil) and
          (Trim(QCr.FieldByName('CODAUTORIZACAOTEF').AsString) <> '') then
        begin
          { PCPREST.CODAUTORIZACAOTEF é NUMBER no WinThor. }
          if TryStrToInt64(Trim(QCr.FieldByName('CODAUTORIZACAOTEF').AsString), NAut) then
            Q.ParamByName('CODAUTORIZACAOTEF').AsLargeInt := NAut
          else
          begin
            Q.ParamByName('CODAUTORIZACAOTEF').DataType := ftString;
            Q.ParamByName('CODAUTORIZACAOTEF').Clear;
          end;
        end
        else
        begin
          Q.ParamByName('CODAUTORIZACAOTEF').DataType := ftString;
          Q.ParamByName('CODAUTORIZACAOTEF').Clear;
        end;
        if (QCr.FindField('TIPOOPERACAOTEF') <> nil) and
          (Trim(QCr.FieldByName('TIPOOPERACAOTEF').AsString) <> '') then
          Q.ParamByName('TIPOOPERACAOTEF').AsString :=
            Copy(Trim(QCr.FieldByName('TIPOOPERACAOTEF').AsString), 1, 4)
        else
        begin
          Q.ParamByName('TIPOOPERACAOTEF').DataType := ftString;
          Q.ParamByName('TIPOOPERACAOTEF').Clear;
        end;
        if (QCr.FindField('PARCELAMENTOTEF') <> nil) and
          (Trim(QCr.FieldByName('PARCELAMENTOTEF').AsString) <> '') then
          Q.ParamByName('PARCELAMENTOTEF').AsString :=
            Copy(Trim(QCr.FieldByName('PARCELAMENTOTEF').AsString), 1, 1)
        else
        begin
          Q.ParamByName('PARCELAMENTOTEF').DataType := ftString;
          Q.ParamByName('PARCELAMENTOTEF').Clear;
        end;
        if (QCr.FindField('PRESTTEF') <> nil) and (not QCr.FieldByName('PRESTTEF').IsNull) then
          Q.ParamByName('PRESTTEF').AsInteger := QCr.FieldByName('PRESTTEF').AsInteger
        else
        begin
          Q.ParamByName('PRESTTEF').DataType := ftInteger;
          Q.ParamByName('PRESTTEF').Clear;
        end;
        if (QCr.FindField('CODBANDEIRATEF') <> nil) and
          (Trim(QCr.FieldByName('CODBANDEIRATEF').AsString) <> '') then
          Q.ParamByName('CODBANDEIRATEF').AsString :=
            Copy(Trim(QCr.FieldByName('CODBANDEIRATEF').AsString), 1, 5)
        else
        begin
          Q.ParamByName('CODBANDEIRATEF').DataType := ftString;
          Q.ParamByName('CODBANDEIRATEF').Clear;
        end;
        if (QCr.FindField('NSUHOST') <> nil) and (Trim(QCr.FieldByName('NSUHOST').AsString) <> '') then
          Q.ParamByName('NSUHOST').AsString := Copy(Trim(QCr.FieldByName('NSUHOST').AsString), 1, 15)
        else
        begin
          Q.ParamByName('NSUHOST').DataType := ftString;
          Q.ParamByName('NSUHOST').Clear;
        end;
        Q.ExecSQL;
        QCr.Next;
      end;

      { 6. PCNFBASE, uma por alíquota. }
      QBase.First;
      while not QBase.Eof do
      begin
        Q.SQL.Text := SQL_ORA_PCNFBASE;
        Q.ParamByName('NUMTRANSVENDA').AsLargeInt := Result.NumTransVenda;
        Q.ParamByName('ALIQUOTA').AsFloat := QBase.FieldByName('PERICM').AsFloat;
        Q.ParamByName('VLBASE').AsFloat := QBase.FieldByName('VLBASE').AsFloat;
        Q.ParamByName('VLICMS').AsFloat := QBase.FieldByName('VLICM').AsFloat;
        Q.ParamByName('CODCONT').AsInteger := QBase.FieldByName('CODCONT').AsInteger;
        Q.ExecSQL;
        QBase.Next;
      end;

      Ora.Commit;
    except
      if Ora.InTransaction then
        Ora.Rollback;
      raise;
    end;
  finally
    Q.Free;
    QBase.Free;
    QCr.Free;
    QIt.Free;
    QNF.Free;
  end;
end;

end.
