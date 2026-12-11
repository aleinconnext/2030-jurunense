unit uPDV.Repo.Exportacao;

{ Exportação do caixa para o WinThor que o 2030 faz junto com o F5 (TempoArquivosTimer) e no grava on-line.
  Ver docs/OPERACAO-CAIXA.md e docs/IMPORTACAO-F5.md.

  1. Sangria / suprimento (Unt00001, rotina em 0x2D9069E e helper de PCESTCR/PCMOVCR em 0x2D8E2D0):
     cada PCDETALHECUPOM local com TIPO 'A' (sangria) ou 'U' (suprimento) e IMPORTADO 'N' vira, numa
     transação Oracle:
       - PCVALECX (NUMVALE = PCVALECX_SEQ, histórico 'SANGRIA|SUPRIMENTO ROTINA PCINF2030 - NUMCAIXA: ...');
       - NUMTRANS = PCCONSUM.PROXNUMTRANS;
       - dois lançamentos de PCESTCR + PCMOVCR (CODROTINALANC 2030), na cobrança da linha (D) e na
         cobrança de contrapartida (SANG / SUPR):
           sangria:    D  -> tipo 'A' (PCMOVCR TIPO 'D', soma)   SANG -> tipo 'U' (TIPO 'C', subtrai, conciliado)
           suprimento: D  -> tipo 'U' (TIPO 'C', subtrai)        SUPR -> tipo 'A' (TIPO 'D', soma)
       - PCVALECX.NUMTRANS;
       - PCESTCRCOMPENSACAO (saldo do banco no mês, CODMOEDA '00') para cada lançamento conciliado.
     No banco local a linha passa a 'X' antes do envio e a 'S' depois do commit no Oracle (se o Oracle
     falhar, volta a 'N' para a próxima tentativa). Conferido com os lançamentos reais do 2030 (PCVALECX
     141452/141453, NUMTRANS 1200481/1200482).
  2. PCDETALHECUPOM (Firebird -> Oracle, rotina em 0x2D552F8): as linhas do dia com EXPORTOU nulo são
     inseridas no PCDETALHECUPOM do WinThor (se ainda não existirem) e marcadas EXPORTOU = 'S'
     (Confirma_PcDetalheCupom_Apartir_Do_Oracle).
  3. PCMEIOSPAGTO (Firebird -> Oracle, rotina em 0x2D54B48): os totais do dia por cobrança; se a linha já
     existe no Oracle, UPDATE SET VALOR = :VALOR, senão INSERT. }

interface

uses
  System.SysUtils, System.Classes, System.StrUtils, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Tipos, uPDV.Conexoes;

type
  TRepoExportacao = class
  private
    FConexoes: TConexoes;
    FParametros: TParametrosPDV;
    FNumSerieEquip: string;
    FConciliarAutomatico: Boolean;
    procedure LerParametros;
    function ProximoNumTrans: Int64;
    function ProximoNumVale: Int64;
    procedure LancarCaixaBanco(ATipo: Char; const ACodCob: string; ANumTrans: Int64; ACodFunc: Integer;
      ANumVale: Int64; ACodBanco: Integer; AValor: Currency; const AHistorico: string);
    procedure AtualizaSaldoPCESTCRCOMPENSACAO(ACodBanco: Integer; ATipo: Char; AValor: Currency);
    procedure MarcarImportado(Q: TFDQuery; const ADe, APara: string);
  public
    constructor Create(AConexoes: TConexoes; const AParametros: TParametrosPDV);
    { Envia sangrias/suprimentos pendentes. Devolve os erros (vazio = tudo certo). }
    function ExportarSangriaSuprimento: string;
    function ExportarDetalheCupom: string;
    function ExportarMeiosPagto: string;
    { As três, na ordem do 2030. Off-line não faz nada. }
    function ExportarCaixa: string;
  end;

implementation

const
  SQL_FB_PENDENTES =
    'SELECT CODFILIAL, NUMCAIXA, COO, DATA, TIPO, CODCOB, VALORPAGO, CODBANCO, CODFUNC ' +
    '  FROM PCDETALHECUPOM ' +
    ' WHERE IMPORTADO = ''N'' ' +
    '   AND TIPO IN (''U'', ''A'') ' +
    '   AND CODFILIAL = :CODFILIAL ' +
    '   AND NUMCAIXA = :NUMCAIXA ' +
    ' ORDER BY DATA, COO';

  SQL_FB_MARCAR =
    'UPDATE PCDETALHECUPOM SET IMPORTADO = :PARA ' +
    ' WHERE IMPORTADO = :DE ' +
    '   AND COO = :COO ' +
    '   AND CODFILIAL = :CODFILIAL ' +
    '   AND DATA = :DATA ' +
    '   AND NUMCAIXA = :NUMCAIXA ' +
    '   AND TIPO IN (''U'', ''A'')';

  SQL_ORA_PCVALECX =
    'INSERT INTO PCVALECX (NUMVALE, DTLANC, TIPO, HISTORICO, CODFUNC, NUMCX, CODCOB, VALOR, CODBANCO, ' +
    '  NUMSERIEEQUIP) ' +
    'VALUES (:NUMVALE, :DATA, :TIPO, :HISTORICO, :CODFUNC, :NUMCAIXA, :CODCOB, :VALOR, :CODBANCO, ' +
    '  :NUMSERIEEQUIP)';

  SQL_ORA_PCESTCR_UPD =
    'UPDATE PCESTCR SET VALOR = NVL(VALOR, 0) + (:VALOR), ' +
    '       VALORCONCILIADO = NVL(VALORCONCILIADO, 0) + :VALORCONCILIADO, ' +
    '       VALORCOMPENSADO = NVL(VALORCOMPENSADO, 0) + :VALORCOMPENSADO, ' +
    '       VALORSALDOTOTALCOMP = NVL(VALORSALDOTOTALCOMP, 0) + :VALORCOMPENSADO, ' +
    '       VALORSALDOTOTALCONCIL = NVL(VALORSALDOTOTALCONCIL, 0) + :VALORSALDOTOTALCONCIL, ' +
    '       DTULTCONCILIA = SYSDATE, DTULTCOMPENSACAO = SYSDATE ' +
    ' WHERE CODBANCO = :CODBANCO AND CODCOB = :CODCOB';

  SQL_ORA_PCESTCR_INS =
    'INSERT INTO PCESTCR (CODBANCO, CODCOB, VALOR, VALORCONCILIADO, DTULTCONCILIA, VALORCOMPENSADO, ' +
    '  VALORSALDOTOTALCONCIL) ' +
    'VALUES (:CODBANCO, :CODCOB, :VALOR, :VALORCONCILIADO, SYSDATE, :VALORCOMPENSADO, :VALORSALDOTOTALCONCIL)';

  SQL_ORA_PCESTCR_SALDO =
    'SELECT VALOR, NVL(VALORCONCILIADO, 0) VALORCONCILIADO, NVL(VALORCOMPENSADO, 0) VALORCOMPENSADO ' +
    '  FROM PCESTCR WHERE CODBANCO = :CODBANCO AND CODCOB = :CODCOB';

  SQL_ORA_PCMOVCR =
    'INSERT INTO PCMOVCR (CODROTINALANC, NUMTRANS, CODBANCO, CODCOB, DATA, VALOR, VLSALDO, TIPO, HISTORICO, ' +
    '  CODFUNC, HORA, MINUTO, INDICE, DTCONCIL, DTCOMPENSACAO, CONCILIACAO, VLSALDOCONCIL, VLSALDOCOMP) ' +
    'VALUES (2030, :NUMTRANS, :CODBANCO, :CODCOB, TRUNC(SYSDATE), :VALOR, :VLSALDO, :TIPO, :HISTORICO, ' +
    '  :CODFUNC, TO_CHAR(SYSDATE, ''HH24''), TO_CHAR(SYSDATE, ''MI''), ''A'', ';
  SQL_ORA_PCMOVCR_CONCILIADO =
    'SYSDATE, TRUNC(SYSDATE), ''OK'', :VLSALDOCONCIL, :VLSALDOCOMP)';
  SQL_ORA_PCMOVCR_ABERTO =
    'NULL, NULL, NULL, NULL, NULL)';

  { Saldo mensal do banco por moeda (o 2030 ajusta no fim do helper de PCESTCR/PCMOVCR, só para o
    lançamento conciliado). MES/ANO saem como texto do SYSDATE: a conversão implícita funciona tanto
    com coluna NUMBER quanto VARCHAR2 ('01'), ao contrário do caminho inverso. }
  SQL_ORA_PCESTCRCOMP_SEL =
    'SELECT 1 FROM PCESTCRCOMPENSACAO ' +
    ' WHERE CODBANCO = :CODBANCO AND CODMOEDA = ''00'' ' +
    '   AND MES = TO_CHAR(SYSDATE, ''MM'') AND ANO = TO_CHAR(SYSDATE, ''YYYY'')';

  SQL_ORA_PCESTCRCOMP_UPD =
    'UPDATE PCESTCRCOMPENSACAO SET ' +
    '       VALORCREDITO = NVL(VALORCREDITO, 0) + :VALORCREDITO, ' +
    '       VALORDEBITO = NVL(VALORDEBITO, 0) + :VALORDEBITO, ' +
    '       SALDO = NVL(SALDO, 0) + :VALORDEBITO - :VALORCREDITO ' +
    ' WHERE CODBANCO = :CODBANCO AND CODMOEDA = ''00'' ' +
    '   AND MES = TO_CHAR(SYSDATE, ''MM'') AND ANO = TO_CHAR(SYSDATE, ''YYYY'')';

  SQL_ORA_PCESTCRCOMP_INS =
    'INSERT INTO PCESTCRCOMPENSACAO (CODBANCO, CODMOEDA, MES, ANO, VALORDEBITO, VALORCREDITO, SALDO, ' +
    '  SALDOINICIAL, DATASALDOINICIAL) ' +
    'VALUES (:CODBANCO, ''00'', TO_CHAR(SYSDATE, ''MM''), TO_CHAR(SYSDATE, ''YYYY''), ' +
    '  :VALORDEBITO, :VALORCREDITO, :VALORDEBITO - :VALORCREDITO, 0, TRUNC(SYSDATE, ''MM''))';

  SQL_FB_DETALHE =
    'SELECT CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, COO, CCF, GNF, CODCOB, VALORPAGO, INDICADORESTORNO, ' +
    '       VALORESTORNO, TIPO, DATA, IMPORTADO, CODBANCO, CODFUNC ' +
    '  FROM PCDETALHECUPOM ' +
    ' WHERE DATA = :DATA ' +
    '   AND NUMCAIXA = :NUMCAIXA ' +
    '   AND EXPORTOU IS NULL';

  SQL_ORA_DETALHE_EXISTE =
    'SELECT COO FROM PCDETALHECUPOM ' +
    ' WHERE CODFILIAL = :CODFILIAL AND NUMCAIXA = :NUMCAIXA AND NUMCAIXAFISCAL = :NUMCAIXAFISCAL ' +
    '   AND COO = :COO AND CCF = :CCF AND CODCOB = :CODCOB AND DATA = :DATA';

  SQL_ORA_DETALHE_INS =
    'INSERT INTO PCDETALHECUPOM (CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, COO, CCF, GNF, CODCOB, VALORPAGO, ' +
    '  INDICADORESTORNO, VALORESTORNO, TIPO, DATA, IMPORTADO, CODBANCO, CODFUNC) ' +
    'VALUES (:CODFILIAL, :NUMCAIXA, :NUMCAIXAFISCAL, :COO, :CCF, :GNF, :CODCOB, :VALORPAGO, ' +
    '  :INDICADORESTORNO, :VALORESTORNO, :TIPO, :DATA, :IMPORTADO, :CODBANCO, :CODFUNC)';

  SQL_FB_DETALHE_EXPORTOU =
    'UPDATE PCDETALHECUPOM SET EXPORTOU = ''S'' ' +
    ' WHERE CODFILIAL = :CODFILIAL AND NUMCAIXA = :NUMCAIXA AND NUMCAIXAFISCAL = :NUMCAIXAFISCAL ' +
    '   AND COO = :COO AND CODCOB = :CODCOB AND DATA = :DATA AND EXPORTOU IS NULL';

  SQL_FB_MEIOSPAGTO =
    'SELECT CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, CODCOB, DATA, TIPODOC, VALOR, EXPORTOU ' +
    '  FROM PCMEIOSPAGTO ' +
    ' WHERE DATA BETWEEN :DATA AND :DATAFIN';

  SQL_ORA_MEIOSPAGTO_SEL =
    'SELECT VALOR FROM PCMEIOSPAGTO ' +
    ' WHERE CODFILIAL = :CODFILIAL AND NUMCAIXA = :NUMCAIXA AND NUMCAIXAFISCAL = :NUMCAIXAFISCAL ' +
    '   AND CODCOB = :CODCOB AND DATA = :DATA AND TIPODOC = :TIPODOC';

  SQL_ORA_MEIOSPAGTO_INS =
    'INSERT INTO PCMEIOSPAGTO (CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, CODCOB, DATA, TIPODOC, VALOR) ' +
    'VALUES (:CODFILIAL, :NUMCAIXA, :NUMCAIXAFISCAL, :CODCOB, :DATA, :TIPODOC, :VALOR)';

  SQL_ORA_MEIOSPAGTO_UPD =
    'UPDATE PCMEIOSPAGTO SET VALOR = :VALOR ' +
    ' WHERE CODFILIAL = :CODFILIAL AND NUMCAIXA = :NUMCAIXA AND NUMCAIXAFISCAL = :NUMCAIXAFISCAL ' +
    '   AND CODCOB = :CODCOB AND DATA = :DATA AND TIPODOC = :TIPODOC';

  CHAVES_DETALHE_ORA: array[0..6] of string = ('CODFILIAL', 'NUMCAIXA', 'NUMCAIXAFISCAL', 'COO', 'CCF', 'CODCOB',
    'DATA');
  CHAVES_DETALHE_FB: array[0..5] of string = ('CODFILIAL', 'NUMCAIXA', 'NUMCAIXAFISCAL', 'COO', 'CODCOB', 'DATA');
  CHAVES_MEIOSPAGTO: array[0..5] of string = ('CODFILIAL', 'NUMCAIXA', 'NUMCAIXAFISCAL', 'CODCOB', 'DATA', 'TIPODOC');
  CAMPOS_MEIOSPAGTO: array[0..6] of string = ('CODFILIAL', 'NUMCAIXA', 'NUMCAIXAFISCAL', 'CODCOB', 'DATA', 'TIPODOC',
    'VALOR');

{ Parâmetro Oracle com o tipo do campo local (um valor nulo sem tipo dá erro no FireDAC). }
procedure CopiarValor(P: TFDParam; F: TField);
begin
  P.DataType := F.DataType;
  P.Value := F.Value;
end;

constructor TRepoExportacao.Create(AConexoes: TConexoes; const AParametros: TParametrosPDV);
begin
  inherited Create;
  FConexoes := AConexoes;
  FParametros := AParametros;
end;

procedure TRepoExportacao.LerParametros;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT TIPOIMP, NUMSERIE, CONCILIARAUTOMATICO FROM PARAMETRO';
    Q.Open;
    { NUMSERIEEQUIP: 'NotaFiscal' no caixa de nota (TIPOIMP 'E'), senão o número de série do equipamento. }
    if UpperCase(Trim(Q.FieldByName('TIPOIMP').AsString)) = 'E' then
      FNumSerieEquip := 'NotaFiscal'
    else
      FNumSerieEquip := Trim(Q.FieldByName('NUMSERIE').AsString);
    FConciliarAutomatico := UpperCase(Trim(Q.FieldByName('CONCILIARAUTOMATICO').AsString)) = 'S';
  finally
    Q.Free;
  end;
end;

function TRepoExportacao.ProximoNumTrans: Int64;
var
  Q: TFDQuery;
begin
  { Tdm00000.ProximoPROXNUMTRANS: o FOR UPDATE segura o número até o commit da transação. }
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := 'SELECT NVL(PROXNUMTRANS, 1) FROM PCCONSUM FOR UPDATE';
    Q.Open;
    Result := Q.Fields[0].AsLargeInt;
    Q.Close;
    Q.SQL.Text := 'UPDATE PCCONSUM SET PROXNUMTRANS = NVL(PROXNUMTRANS, 1) + 1';
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TRepoExportacao.ProximoNumVale: Int64;
{ O 2030 usa só PCVALECX_SEQ.NEXTVAL. No BDTESTE a sequence atrasa do MAX(NUMVALE) após restore
  e o INSERT em PCVALECX_PK quebra com ORA-00001. Consome NEXTVAL até ficar acima do MAX (sem DDL). }
var
  Q: TFDQuery;
  MaxExistente: Int64;
  Tentativas: Integer;
const
  MaxTentativas = 10000;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := 'SELECT NVL(MAX(NUMVALE), 0) FROM PCVALECX';
    Q.Open;
    MaxExistente := Q.Fields[0].AsLargeInt;
    Q.Close;

    Q.SQL.Text := 'SELECT PCVALECX_SEQ.NEXTVAL FROM DUAL';
    Tentativas := 0;
    repeat
      Inc(Tentativas);
      if Tentativas > MaxTentativas then
        raise EPDVErro.Create(
          'PCVALECX_SEQ está muito atrás de PCVALECX. Peça ao DBA para alinhar a sequence.');
      Q.Open;
      Result := Q.Fields[0].AsLargeInt;
      Q.Close;
    until Result > MaxExistente;
  finally
    Q.Free;
  end;
end;

procedure TRepoExportacao.LancarCaixaBanco(ATipo: Char; const ACodCob: string; ANumTrans: Int64;
  ACodFunc: Integer; ANumVale: Int64; ACodBanco: Integer; AValor: Currency; const AHistorico: string);
var
  Q: TFDQuery;
  Valor, Conciliado: Currency;
  Saldo, SaldoConcil, SaldoComp: Currency;
  Conciliar: Boolean;
begin
  { Tipo 'U' tira do banco/cobrança (já conciliado); 'A' soma (conciliado só com CONCILIARAUTOMATICO). }
  Conciliar := (ATipo = 'U') or FConciliarAutomatico;
  if ATipo = 'U' then
    Valor := -AValor
  else
    Valor := AValor;
  if Conciliar then
    Conciliado := Valor
  else
    Conciliado := 0;

  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_ORA_PCESTCR_UPD;
    Q.ParamByName('VALOR').AsCurrency := Valor;
    Q.ParamByName('VALORCONCILIADO').AsCurrency := Conciliado;
    Q.ParamByName('VALORCOMPENSADO').AsCurrency := Conciliado;
    Q.ParamByName('VALORSALDOTOTALCONCIL').AsCurrency := Conciliado;
    Q.ParamByName('CODBANCO').AsInteger := ACodBanco;
    Q.ParamByName('CODCOB').AsString := ACodCob;
    Q.ExecSQL;
    if Q.RowsAffected = 0 then
    begin
      Q.SQL.Text := SQL_ORA_PCESTCR_INS;
      Q.ParamByName('CODBANCO').AsInteger := ACodBanco;
      Q.ParamByName('CODCOB').AsString := ACodCob;
      Q.ParamByName('VALOR').AsCurrency := Valor;
      Q.ParamByName('VALORCONCILIADO').AsCurrency := Conciliado;
      Q.ParamByName('VALORCOMPENSADO').AsCurrency := Conciliado;
      Q.ParamByName('VALORSALDOTOTALCONCIL').AsCurrency := Conciliado;
      Q.ExecSQL;
    end;

    Q.SQL.Text := SQL_ORA_PCESTCR_SALDO;
    Q.ParamByName('CODBANCO').AsInteger := ACodBanco;
    Q.ParamByName('CODCOB').AsString := ACodCob;
    Q.Open;
    Saldo := Q.FieldByName('VALOR').AsCurrency;
    SaldoConcil := Q.FieldByName('VALORCONCILIADO').AsCurrency;
    SaldoComp := Q.FieldByName('VALORCOMPENSADO').AsCurrency;
    Q.Close;

    if Conciliar then
      Q.SQL.Text := SQL_ORA_PCMOVCR + SQL_ORA_PCMOVCR_CONCILIADO
    else
      Q.SQL.Text := SQL_ORA_PCMOVCR + SQL_ORA_PCMOVCR_ABERTO;
    Q.ParamByName('NUMTRANS').AsLargeInt := ANumTrans;
    Q.ParamByName('CODBANCO').AsInteger := ACodBanco;
    Q.ParamByName('CODCOB').AsString := ACodCob;
    Q.ParamByName('VALOR').AsCurrency := AValor;
    Q.ParamByName('VLSALDO').AsCurrency := Saldo;
    if ATipo = 'U' then
      Q.ParamByName('TIPO').AsString := 'C'
    else
      Q.ParamByName('TIPO').AsString := 'D';
    Q.ParamByName('HISTORICO').AsString := AHistorico;
    Q.ParamByName('CODFUNC').AsInteger := ACodFunc;
    if Conciliar then
    begin
      Q.ParamByName('VLSALDOCONCIL').AsCurrency := SaldoConcil;
      Q.ParamByName('VLSALDOCOMP').AsCurrency := SaldoComp;
    end;
    Q.ExecSQL;

    if Conciliar then
      AtualizaSaldoPCESTCRCOMPENSACAO(ACodBanco, ATipo, AValor);

    if ANumVale <> 0 then
    begin
      Q.SQL.Text := 'UPDATE PCVALECX SET NUMTRANS = :NUMTRANS WHERE NUMVALE = :NUMVALE';
      Q.ParamByName('NUMTRANS').AsLargeInt := ANumTrans;
      Q.ParamByName('NUMVALE').AsLargeInt := ANumVale;
      Q.ExecSQL;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoExportacao.AtualizaSaldoPCESTCRCOMPENSACAO(ACodBanco: Integer; ATipo: Char;
  AValor: Currency);
{ Acompanha o PCMOVCR conciliado: tipo 'A' (PCMOVCR 'D') é débito, 'U' (PCMOVCR 'C') é crédito.
  Valor sempre positivo; o sinal fica no SALDO (débito - crédito). }
var
  Q: TFDQuery;
  Debito, Credito: Currency;
  Existe: Boolean;
begin
  if ATipo = 'U' then
  begin
    Debito := 0;
    Credito := Abs(AValor);
  end
  else
  begin
    Debito := Abs(AValor);
    Credito := 0;
  end;

  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_ORA_PCESTCRCOMP_SEL;
    Q.ParamByName('CODBANCO').AsInteger := ACodBanco;
    Q.Open;
    Existe := not Q.IsEmpty;
    Q.Close;

    if Existe then
      Q.SQL.Text := SQL_ORA_PCESTCRCOMP_UPD
    else
      Q.SQL.Text := SQL_ORA_PCESTCRCOMP_INS;
    Q.ParamByName('CODBANCO').AsInteger := ACodBanco;
    Q.ParamByName('VALORDEBITO').AsCurrency := Debito;
    Q.ParamByName('VALORCREDITO').AsCurrency := Credito;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TRepoExportacao.MarcarImportado(Q: TFDQuery; const ADe, APara: string);
var
  U: TFDQuery;
begin
  U := FConexoes.NovaQueryLocal;
  try
    U.SQL.Text := SQL_FB_MARCAR;
    U.ParamByName('DE').AsString := ADe;
    U.ParamByName('PARA').AsString := APara;
    U.ParamByName('COO').AsInteger := Q.FieldByName('COO').AsInteger;
    U.ParamByName('CODFILIAL').AsString := Q.FieldByName('CODFILIAL').AsString;
    U.ParamByName('DATA').AsDate := Q.FieldByName('DATA').AsDateTime;
    U.ParamByName('NUMCAIXA').AsInteger := Q.FieldByName('NUMCAIXA').AsInteger;
    FConexoes.Local.StartTransaction;
    try
      U.ExecSQL;
      FConexoes.Local.Commit;
    except
      FConexoes.Local.Rollback;
      raise;
    end;
  finally
    U.Free;
  end;
end;

function TRepoExportacao.ExportarSangriaSuprimento: string;
var
  QL, QO: TFDQuery;
  Erros: TStringList;
  Sangria: Boolean;
  NumVale, NumTrans: Int64;
  CodFunc, CodBanco: Integer;
  Valor: Currency;
  CodCob, Hist, HistMov, DataTxt: string;
begin
  Erros := TStringList.Create;
  QL := FConexoes.NovaQueryLocal;
  QO := FConexoes.NovaQueryWinThor;
  try
    LerParametros;
    QL.SQL.Text := SQL_FB_PENDENTES;
    QL.ParamByName('CODFILIAL').AsString := FParametros.CodFilial;
    QL.ParamByName('NUMCAIXA').AsInteger := FParametros.NumCx;
    QL.Open;
    QL.FetchAll; // a transação de cada linha não pode pegar o cursor aberto
    DataTxt := FormatDateTime('dd/mm/yyyy', Date);
    while not QL.Eof do
    begin
      Sangria := QL.FieldByName('TIPO').AsString = 'A';
      CodFunc := QL.FieldByName('CODFUNC').AsInteger;
      CodBanco := QL.FieldByName('CODBANCO').AsInteger;
      Valor := QL.FieldByName('VALORPAGO').AsCurrency;
      CodCob := Trim(QL.FieldByName('CODCOB').AsString);
      if Sangria then
        Hist := 'SANGRIA ROTINA PCINF2030 - NUMCAIXA: '
      else
        Hist := 'SUPRIMENTO ROTINA PCINF2030 - NUMCAIXA: ';
      Hist := Copy(Hist + IntToStr(FParametros.NumCx) + ' - NUMSERIEEQUIP: ' + FNumSerieEquip +
        ' - CODOPERADORCX: ' + IntToStr(CodFunc) + ' - FILIAL.: ' + FParametros.CodFilial +
        ' - DATA: ' + DataTxt, 1, 200);
      if Sangria then
        HistMov := 'Sangria Oper:'
      else
        HistMov := 'Suprimento Oper:';
      HistMov := Copy(HistMov + IntToStr(CodFunc) + ' Cx:' + IntToStr(FParametros.NumCx) + ' Fl:' +
        FParametros.CodFilial + ' Dt:' + DataTxt, 1, 40);

      MarcarImportado(QL, 'N', 'X');
      try
        FConexoes.WinThor.StartTransaction;
        try
          NumVale := ProximoNumVale;

          QO.SQL.Text := SQL_ORA_PCVALECX;
          QO.ParamByName('NUMVALE').AsLargeInt := NumVale;
          QO.ParamByName('DATA').AsDate := QL.FieldByName('DATA').AsDateTime;
          QO.ParamByName('TIPO').AsString := QL.FieldByName('TIPO').AsString;
          QO.ParamByName('HISTORICO').AsString := Hist;
          QO.ParamByName('CODFUNC').AsInteger := CodFunc;
          QO.ParamByName('NUMCAIXA').AsInteger := FParametros.NumCx;
          QO.ParamByName('CODCOB').AsString := CodCob;
          QO.ParamByName('VALOR').AsCurrency := Valor;
          QO.ParamByName('CODBANCO').AsInteger := CodBanco;
          QO.ParamByName('NUMSERIEEQUIP').AsString := FNumSerieEquip;
          QO.ExecSQL;

          NumTrans := ProximoNumTrans;
          if Sangria then
          begin
            LancarCaixaBanco('A', CodCob, NumTrans, CodFunc, NumVale, CodBanco, Valor, HistMov);
            LancarCaixaBanco('U', 'SANG', NumTrans, CodFunc, 0, CodBanco, Valor, HistMov);
          end
          else
          begin
            LancarCaixaBanco('U', CodCob, NumTrans, CodFunc, NumVale, CodBanco, Valor, HistMov);
            LancarCaixaBanco('A', 'SUPR', NumTrans, CodFunc, 0, CodBanco, Valor, HistMov);
          end;
          FConexoes.WinThor.Commit;
        except
          FConexoes.WinThor.Rollback;
          raise;
        end;
        MarcarImportado(QL, 'X', 'S');
      except
        on E: Exception do
        begin
          Erros.Add(Format('%s COO %d: %s', [IfThen(Sangria, 'Sangria', 'Suprimento'),
            QL.FieldByName('COO').AsInteger, E.Message]));
          try
            MarcarImportado(QL, 'X', 'N');
          except
            on E2: Exception do
              Erros.Add(E2.Message);
          end;
        end;
      end;
      QL.Next;
    end;
    Result := Erros.Text;
  finally
    QO.Free;
    QL.Free;
    Erros.Free;
  end;
end;

function TRepoExportacao.ExportarDetalheCupom: string;
var
  QL, QO, QU: TFDQuery;
  I: Integer;
  Campo: string;
begin
  Result := '';
  QL := FConexoes.NovaQueryLocal;
  QO := FConexoes.NovaQueryWinThor;
  QU := FConexoes.NovaQueryLocal;
  try
    QL.SQL.Text := SQL_FB_DETALHE;
    QL.ParamByName('DATA').AsDate := Date;
    QL.ParamByName('NUMCAIXA').AsInteger := FParametros.NumCx;
    QL.Open;
    QL.FetchAll;
    if QL.IsEmpty then
      Exit;
    FConexoes.WinThor.StartTransaction;
    try
      while not QL.Eof do
      begin
        QO.SQL.Text := SQL_ORA_DETALHE_EXISTE;
        for Campo in CHAVES_DETALHE_ORA do
          CopiarValor(QO.ParamByName(Campo), QL.FieldByName(Campo));
        QO.Open;
        if QO.IsEmpty then
        begin
          QO.Close;
          QO.SQL.Text := SQL_ORA_DETALHE_INS;
          for I := 0 to QO.Params.Count - 1 do
            CopiarValor(QO.Params[I], QL.FieldByName(QO.Params[I].Name));
          QO.ExecSQL;
        end
        else
          QO.Close;
        QL.Next;
      end;
      FConexoes.WinThor.Commit;
    except
      on E: Exception do
      begin
        FConexoes.WinThor.Rollback;
        Exit('PCDETALHECUPOM: ' + E.Message);
      end;
    end;

    { Confirma_PcDetalheCupom_Apartir_Do_Oracle }
    QU.SQL.Text := SQL_FB_DETALHE_EXPORTOU;
    FConexoes.Local.StartTransaction;
    try
      QL.First;
      while not QL.Eof do
      begin
        for Campo in CHAVES_DETALHE_FB do
          CopiarValor(QU.ParamByName(Campo), QL.FieldByName(Campo));
        QU.ExecSQL;
        QL.Next;
      end;
      FConexoes.Local.Commit;
    except
      on E: Exception do
      begin
        FConexoes.Local.Rollback;
        Result := 'PCDETALHECUPOM (EXPORTOU): ' + E.Message;
      end;
    end;
  finally
    QU.Free;
    QO.Free;
    QL.Free;
  end;
end;

function TRepoExportacao.ExportarMeiosPagto: string;
var
  QL, QO: TFDQuery;
  Campo: string;
  Existe: Boolean;
begin
  Result := '';
  QL := FConexoes.NovaQueryLocal;
  QO := FConexoes.NovaQueryWinThor;
  try
    QL.SQL.Text := SQL_FB_MEIOSPAGTO;
    QL.ParamByName('DATA').AsDate := Date;
    QL.ParamByName('DATAFIN').AsDate := Date;
    QL.Open;
    QL.FetchAll;
    if QL.IsEmpty then
      Exit;
    FConexoes.WinThor.StartTransaction;
    try
      while not QL.Eof do
      begin
        QO.SQL.Text := SQL_ORA_MEIOSPAGTO_SEL;
        for Campo in CHAVES_MEIOSPAGTO do
          CopiarValor(QO.ParamByName(Campo), QL.FieldByName(Campo));
        QO.Open;
        Existe := not QO.IsEmpty;
        QO.Close;
        if Existe then
          QO.SQL.Text := SQL_ORA_MEIOSPAGTO_UPD
        else
          QO.SQL.Text := SQL_ORA_MEIOSPAGTO_INS;
        for Campo in CAMPOS_MEIOSPAGTO do
          CopiarValor(QO.ParamByName(Campo), QL.FieldByName(Campo));
        QO.ExecSQL;
        QL.Next;
      end;
      FConexoes.WinThor.Commit;
    except
      on E: Exception do
      begin
        FConexoes.WinThor.Rollback;
        Result := 'PCMEIOSPAGTO: ' + E.Message;
      end;
    end;
  finally
    QO.Free;
    QL.Free;
  end;
end;

function TRepoExportacao.ExportarCaixa: string;
begin
  Result := '';
  if not FConexoes.WinThorDisponivel then
    Exit;
  Result := ExportarMeiosPagto + ExportarDetalheCupom + ExportarSangriaSuprimento;
end;

end.
