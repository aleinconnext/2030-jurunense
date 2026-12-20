unit uPDV.Repo.VendaLocal;

{ Grava a venda de balcão no banco local (Firebird, TSD_DADOS.GDB), como o 2030 faz no fechamento
  (Tfrm00300.spfecharClick + GuardaUltimaNota):
    NFSAID (cabeçalho), SAIDAI (itens), NFBASE (base de ICMS por alíquota), CRECEBER (um por forma de
    pagamento), PCDETALHECUPOM (detalhe do pagamento) e PARAMETRO.NUMNOTAULT, tudo numa transação.
  Número da nota: PARAMETRO.PROXNUMAUX (fuc_BUSCANUMAUX). Na NFC-e o 2030 usa NUMNOTA = NUMCUPOM.
  Se o número já existir em NFSAID, avança para o próximo (mesma regra do 2030: "Foi encontrado um cupom
  NumNota=%d ... será incrementado e obtido o próximo").

  Diferença em relação ao 2030: o 2030 grava cada item em SAIDAI no momento em que é lançado; aqui os
  itens ficam em memória e tudo é gravado junto no fechamento. O resultado nas tabelas é o mesmo. }

interface

uses
  System.SysUtils, System.DateUtils, System.Math, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Tipos, uPDV.Venda, uPDV.Conexoes;

type
  TRepoVendaLocal = class
  private
    FConexoes: TConexoes;
    function ReservarNumNota: Integer;
    procedure InserirCabecalho(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
      ANumNota: Integer; AData: TDateTime; const AVersao: string);
    procedure InserirItens(const AVenda: TVendaBalcao; ANumNota: Integer);
    procedure InserirNFBase(const AContexto: TContextoPDV; const AVenda: TVendaBalcao; ANumNota: Integer);
    procedure InserirPagamentos(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
      ANumNota: Integer; AData: TDateTime);
    procedure AcumularMeiosPagto(AQ: TFDQuery; const AContexto: TContextoPDV;
      const ACodCob: string; AValor: Currency; AData: TDateTime; const ATipoDoc: string);
    procedure GuardarUltimaNota(ANumNota: Integer);
  public
    constructor Create(AConexoes: TConexoes);
    { Grava a venda e devolve o NUMNOTA. Levanta exceção (com rollback) se algo falhar. }
    function Gravar(const AContexto: TContextoPDV; const AVenda: TVendaBalcao; const AVersao: string): Integer;
    { Marca a nota como enviada ao WinThor (prc_GRAVAONLINE grava NFSAID.NUMTRANSVENDA; ValidaNFnoOracle grava
      JAVALIDOU = 'S'). }
    procedure MarcarEnviada(ANumNota: Integer; ANumTransVenda: Int64);
    { Após a emissão ACBr: grava chave/protocolo/QR na NFSAID (como o 2030 após autorizar). }
    procedure AtualizarDadosNFCe(ANumNota: Integer; const ADados: TResultadoNFCe);
    { Destinatário da NFC-e no Firebird local (PCVENDACONSUM por NUMNOTA). }
    procedure GravarConsumidor(ANumNota: Integer; const AConsumidor: TConsumidorBalcao);
    { Notas do período ainda não confirmadas no WinThor (base do "W - Valida Notas"). }
    function NotasPendentes(ADataIni, ADataFim: TDate): TArray<Integer>;
    { Notas do dia sem CHAVENFCE (pendentes de emissão/reenvio SEFAZ) — base do F4. }
    function NotasSemChaveNFCe(AData: TDate): TArray<Integer>;
    { Notas do dia com CHAVENFCE (autorizadas) — cancelamento no F4. }
    function NotasComChaveNFCe(AData: TDate): TArray<Integer>;
    { Chave/protocolo da nota para evento de cancelamento. }
    function DadosNFCeNota(ANumNota: Integer; out AChave, AProtocolo: string): Boolean;
    { Marca cancelamento local após evento SEFAZ aceito. }
    procedure MarcarCanceladaNFCe(ANumNota: Integer; const AProtocoloCancel: string);
    { Pagamentos Hub/PIX da nota (para estorno). }
    function PagamentosDigitais(ANumNota: Integer): TPagamentosVenda;
  end;

implementation

const
  SQL_PROXNUMAUX_INC = 'UPDATE PARAMETRO SET PROXNUMAUX = COALESCE(PROXNUMAUX, 1) + 1';
  SQL_PROXNUMAUX_LER = 'SELECT PROXNUMAUX FROM PARAMETRO';
  SQL_EXISTE_NOTA = 'SELECT COUNT(*) FROM NFSAID WHERE NUMNOTA = :NUMNOTA';

  { Colunas do upNFSAID.InsertSQL do 2030 que a venda de balcão preenche. }
  SQL_INS_NFSAID =
    'INSERT INTO NFSAID (NUMNOTA, SERIE, ESPECIE, DTSAIDA, CODFISCAL, CODCONT, CODFILIAL, CODCLI, NUMCX, ' +
    '  CODFUNC, CONDVENDA, CODPLPAG, CODCOB, NUMCUPOM, VLCUSTOFIN, VLCUSTOREAL, VLFRETE, VLDESCONTO, ' +
    '  TOTPESO, NUMITENS, VLTABELA, VLTOTAL, CODFUNCCANCEL, VLOUTRAS, CODVEND, TOTVOLUME, VLBASEST, VLST, ' +
    '  VLCOMISSAO, STRIBUT, DTENTREGA, VLCUSTOCONT, CODSUP, SERIEECF, NUMREGIAO, PRAZOMEDIO, HORAEMISSAO, ' +
    '  CONTADORCUPOMFISCAL, GERARDADOSNFPAULISTA, NUMECF, VLTABELAORCA, VLTRIBUTOS, VLCUSTOREP, ' +
    '  TIPOEMISSAO, CODPROFISSIONAL, CODUSUR2, CODUSUR3, CODUSUR4, VLTRIBUTOSEST, VLTRIBUTOSMUNIC, ' +
    '  VLDESCONTOBRINDE, AMBIENTE, COMISSAO2, COMISSAO3, COMISSAO4, NUMSERIEEQUIP, POSICAO, ' +
    '  IDENTIFICARCLIENTENFCE, VERSAOROTINA, HORAINICIO, HORAFIM, VLDINHEIRO, VLCARTAO, OBS) ' +
    'VALUES (:NUMNOTA, :SERIE, :ESPECIE, :DTSAIDA, :CODFISCAL, :CODCONT, :CODFILIAL, :CODCLI, :NUMCX, ' +
    '  :CODFUNC, :CONDVENDA, :CODPLPAG, :CODCOB, :NUMCUPOM, :VLCUSTOFIN, :VLCUSTOREAL, :VLFRETE, :VLDESCONTO, ' +
    '  :TOTPESO, :NUMITENS, :VLTABELA, :VLTOTAL, 0, :VLOUTRAS, :CODVEND, :TOTVOLUME, 0, 0, ' +
    '  :VLCOMISSAO, 0, :DTENTREGA, :VLCUSTOCONT, :CODSUP, :SERIEECF, :NUMREGIAO, 0, :HORAEMISSAO, ' +
    '  0, ''N'', :NUMECF, :VLTABELAORCA, :VLTRIBUTOS, 0, ' +
    '  ''1'', 0, 0, 0, 0, 0, 0, ' +
    '  0, :AMBIENTE, 0, 0, 0, :NUMSERIEEQUIP, :POSICAO, ' +
    '  ''N'', :VERSAOROTINA, :HORAINICIO, :HORAFIM, :VLDINHEIRO, :VLCARTAO, :OBS)';

  { GRAVARMEIOSPAGTO do 2030 (antes do CRECEBER). No binário com TIPOIMP E/A/M a rotina sai sem gravar;
    aqui gravamos sempre para o F5 exportar (decisão do AGENTS.md item 3). }
  SQL_UPD_MEIOSPAGTO =
    'UPDATE PCMEIOSPAGTO SET VALOR = VALOR + :VALOR ' +
    ' WHERE CODFILIAL = :CODFILIAL AND NUMCAIXA = :NUMCAIXA AND NUMCAIXAFISCAL = :NUMCAIXAFISCAL ' +
    '   AND CODCOB = :CODCOB AND DATA = :DATA AND TIPODOC = :TIPODOC';
  SQL_INS_MEIOSPAGTO =
    'INSERT INTO PCMEIOSPAGTO (CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, CODCOB, DATA, TIPODOC, VALOR) ' +
    'VALUES (:CODFILIAL, :NUMCAIXA, :NUMCAIXAFISCAL, :CODCOB, :DATA, :TIPODOC, :VALOR)';

  TIPODOC_CUPOM = 'Cupom Fiscal';

  SQL_INS_SAIDAI =
    'INSERT INTO SAIDAI (NUMNOTA, CODPROD, SEQ, QT, CUSTOCONT, CUSTOREAL, CUSTOFIN, PTABELA, PVENDA, PERICM, ' +
    '  CODBARRA, VLST, PERCOM, CODFUNCLIB, CODFISCALITEM, VLSUBTOT, QTUNIT, QTUNITEMB, ACRESCIMO, BASEICMS, ' +
    '  PTABELAORCA, PERDESCORCA, PVENDAORIGEM, CUSTOCONTESTOQUE, CUSTOREALESTOQUE, CUSTOFINESTOQUE, ' +
    '  SITTRIBUT, CODST, PTABELAORCAEPTABELA, CODICMTAB, ITEMDECESTA, NUMLISTA, VLITEMTRIBUTOS, CUSTOREP, ' +
    '  CODECF, VLFRETE, VLOUTRAS, VLITEMTRIBUTOSEST, VLITEMTRIBUTOSMUNIC, CODCLI, NCM, PRODUTOCOMPRECOFIXO, ' +
    '  CUSTOULTENT, PERCBASERED, CODCEST, CODSITTRIBPISCOFINS, PERPIS, PERCOFINS, VLPIS, VLCOFINS, ' +
    '  VLBASEPISCOFINS, VLDESCONTO, VLDESCRODAPE, ESPECIE) ' +
    'VALUES (:NUMNOTA, :CODPROD, :SEQ, :QT, :CUSTOCONT, :CUSTOREAL, :CUSTOFIN, :PTABELA, :PVENDA, :PERICM, ' +
    '  :CODBARRA, 0, :PERCOM, 0, :CODFISCALITEM, :VLSUBTOT, 1, :QTUNITEMB, 0, :BASEICMS, ' +
    '  0, 0, :PVENDAORIGEM, :CUSTOCONT, :CUSTOREAL, :CUSTOFIN, ' +
    '  :SITTRIBUT, :CODST, :PTABELA, :CODICMTAB, ''N'', 0, :VLITEMTRIBUTOS, :CUSTOREP, ' +
    '  :CODECF, :VLFRETE, :VLOUTRAS, 0, 0, :CODCLI, :NCM, ''N'', ' +
    '  :CUSTOULTENT, :PERCBASERED, :CODCEST, :CODSITTRIBPISCOFINS, :PERPIS, :PERCOFINS, :VLPIS, :VLCOFINS, ' +
    '  :VLBASEPISCOFINS, 0, :VLDESCRODAPE, :ESPECIE)';

  { Mesmos comandos do spfecharClick (UPDATE ... VLBASE + ; INSERT; zerar alíquota 0). }
  SQL_UPD_NFBASE =
    'UPDATE NFBASE SET VLBASE = VLBASE + (:VLBASE), VLICM = VLICM + (:VLICM) ' +
    ' WHERE NUMNOTA = :NUMNOTA AND PERICM = :PERICM';
  SQL_INS_NFBASE =
    'INSERT INTO NFBASE (NUMNOTA, PERICM, CODCONT, VLBASE, VLICM) VALUES (:NUMNOTA, :PERICM, :CODCONT, :VLBASE, :VLICM)';
  SQL_ZERA_NFBASE =
    'UPDATE NFBASE SET VLBASE = 0, VLICM = 0 WHERE NUMNOTA = :NUMNOTA AND ((PERICM = 0) OR (PERICM IS NULL))';

  { Colunas do upCRECEBER do 2030 + Payment Hub (NSUPAGDIGITAL / NUMTRANSPAGDIGITAL) + TEF do cartão. }
  SQL_INS_CRECEBER =
    'INSERT INTO CRECEBER (NUMNOTA, PREST, CODCLI, CODFILIAL, NUMCX, CODFUNC, DTEMISSAO, DTVENC, VALOR, ' +
    '  CODCOB, VLAUX, CODVEND, VLTXBOLETO, PERCOM, VLLIQCOM, CODSUP, TEF, POS, QTPARCELAS, PARCELAMENTOTEF, ' +
    '  PRESTTEF, FORMAPGTONOECF, VALORPAGORI, VALORCREDITO, CODCLICC, PERCOM2, PERCOM3, PERCOM4, ' +
    '  CODUSUR2, CODUSUR3, CODUSUR4, ISENTOTXBOLETO, CODCOBSEFAZ, VLTROCO, VLRTOTDESPESASEJUROS, TXPERM, ' +
    '  NSUPAGDIGITAL, NUMTRANSPAGDIGITAL, PROCESSADORTRANSPAGDIGITAL, ' +
    '  NSUTEF, CODAUTORIZACAOTEF, TIPOOPERACAOTEF, CODBANDEIRATEF, NSUHOST, SERIALPOS) ' +
    'VALUES (:NUMNOTA, :PREST, :CODCLI, :CODFILIAL, :NUMCX, :CODFUNC, :DTEMISSAO, :DTVENC, :VALOR, ' +
    '  :CODCOB, :VLAUX, :CODVEND, 0, :PERCOM, :VALOR, :CODSUP, :TEF, :POS, :QTPARCELAS, :PARCELAMENTOTEF, ' +
    '  :PRESTTEF, :FORMAPGTONOECF, :VALOR, 0, 0, 0, 0, 0, ' +
    '  0, 0, 0, ''N'', :CODCOBSEFAZ, :VLTROCO, 0, 0, ' +
    '  :NSUPAGDIGITAL, :NUMTRANSPAGDIGITAL, :PROCESSADORTRANSPAGDIGITAL, ' +
    '  :NSUTEF, :CODAUTORIZACAOTEF, :TIPOOPERACAOTEF, :CODBANDEIRATEF, :NSUHOST, :SERIALPOS)';

  SQL_PAG_DIGITAL_NOTA =
    'SELECT PREST, CODCOB, NSUPAGDIGITAL, NUMTRANSPAGDIGITAL, PROCESSADORTRANSPAGDIGITAL, VALOR ' +
    '  FROM CRECEBER ' +
    ' WHERE NUMNOTA = :NUMNOTA AND NUMTRANSPAGDIGITAL IS NOT NULL';

  SQL_INS_DETALHECUPOM =
    'INSERT INTO PCDETALHECUPOM (CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, COO, CCF, GNF, CODCOB, VALORPAGO, ' +
    '  INDICADORESTORNO, VALORESTORNO, DATA, CODBANCO, CODFUNC) ' +
    'VALUES (:CODFILIAL, :NUMCAIXA, :NUMCAIXAFISCAL, 0, 0, 0, :CODCOB, :VALORPAGO, ''N'', 0, :DATA, 0, :CODFUNC)';

  SQL_ULTIMA_NOTA = 'UPDATE PARAMETRO SET NUMNOTAULT = :NUMNOTAULT, VENDAASSISTIDATV1 = ''N''';

  SQL_MARCAR_ENVIADA =
    'UPDATE NFSAID SET NUMTRANSVENDA = :NUMTRANSVENDA, JAVALIDOU = ''S'' WHERE NUMNOTA = :NUMNOTA';

  SQL_UPD_NFCE =
    'UPDATE NFSAID SET CHAVENFCE = :CHAVENFCE, SITUACAONFCE = :SITUACAONFCE, ' +
    '  PROTOCOLONFCE = :PROTOCOLONFCE, QRCODENFCE = :QRCODENFCE, TIPOEMISSAO = :TIPOEMISSAO ' +
    ' WHERE NUMNOTA = :NUMNOTA';

  SQL_INS_CONSUM =
    'INSERT INTO PCVENDACONSUM (NUMNOTA, CLIENTE, ENDERENT, BAIRROENT, MUNICENT, CEPENT, IEENT, ' +
    '  ESTENT, CGCENT, NUMPEDECF, EXPORTADO, IDENTIFICACAO_ESTRANGEIRO) ' +
    'VALUES (:NUMNOTA, :CLIENTE, :ENDERENT, :BAIRROENT, :MUNICENT, :CEPENT, :IEENT, ' +
    '  :ESTENT, :CGCENT, 0, ''N'', :IDENTIFICACAO_ESTRANGEIRO)';

  SQL_DEL_CONSUM = 'DELETE FROM PCVENDACONSUM WHERE NUMNOTA = :NUMNOTA';

  SQL_PENDENTES =
    'SELECT NUMNOTA FROM NFSAID ' +
    ' WHERE DTSAIDA BETWEEN :DTINI AND :DTFIM ' +
    '   AND DTCANCEL IS NULL AND COALESCE(JAVALIDOU, ''N'') <> ''S'' ' +
    '   AND CONDVENDA = 1 AND ESPECIE = ''NF'' ' +
    ' ORDER BY NUMNOTA';

  SQL_SEM_CHAVE =
    'SELECT NUMNOTA FROM NFSAID ' +
    ' WHERE DTSAIDA BETWEEN :DTINI AND :DTFIM ' +
    '   AND DTCANCEL IS NULL AND CONDVENDA = 1 AND ESPECIE = ''NF'' ' +
    '   AND (CHAVENFCE IS NULL OR TRIM(CHAVENFCE) = '''') ' +
    ' ORDER BY NUMNOTA';

  SQL_COM_CHAVE =
    'SELECT NUMNOTA FROM NFSAID ' +
    ' WHERE DTSAIDA BETWEEN :DTINI AND :DTFIM ' +
    '   AND DTCANCEL IS NULL AND CONDVENDA = 1 AND ESPECIE = ''NF'' ' +
    '   AND CHAVENFCE IS NOT NULL AND TRIM(CHAVENFCE) <> '''' ' +
    ' ORDER BY NUMNOTA';

  SQL_DADOS_NFCE =
    'SELECT CHAVENFCE, PROTOCOLONFCE FROM NFSAID WHERE NUMNOTA = :NUMNOTA';

  SQL_CANCELAR_NFCE =
    'UPDATE NFSAID SET DTCANCEL = CURRENT_TIMESTAMP, SITUACAONFCE = ''101'', ' +
    '       PROTOCOLONFCE = COALESCE(:PROTOCOLO, PROTOCOLONFCE) WHERE NUMNOTA = :NUMNOTA';

constructor TRepoVendaLocal.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

function TRepoVendaLocal.ReservarNumNota: Integer;
var
  Q: TFDQuery;
  Tentativas: Integer;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Tentativas := 0;
    repeat
      Inc(Tentativas);
      { O UPDATE trava a linha de PARAMETRO até o fim da transação da venda. }
      Q.SQL.Text := SQL_PROXNUMAUX_INC;
      Q.ExecSQL;
      Q.SQL.Text := SQL_PROXNUMAUX_LER;
      Q.Open;
      Result := Q.Fields[0].AsInteger - 1;
      Q.Close;
      if Result <= 0 then
        raise EPDVErro.Create('Não é possível obter o próximo número de cupom!'#13#10 +
          'Favor verificar o parâmetro "Prox.Núm.Nota" (PARAMETRO.PROXNUMAUX).');
      Q.SQL.Text := SQL_EXISTE_NOTA;
      Q.ParamByName('NUMNOTA').AsInteger := Result;
      Q.Open;
      if Q.Fields[0].AsInteger = 0 then
        Exit;
      Q.Close;
    until Tentativas >= 1000;
    raise EPDVErro.Create('Não é possível obter o próximo número de cupom: os números seguintes já existem em NFSAID.');
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaLocal.InserirCabecalho(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
  ANumNota: Integer; AData: TDateTime; const AVersao: string);
var
  Q: TFDQuery;
  VlTabela, VlCustoFin, VlCustoReal, VlCustoCont, Peso, Volume, Comissao, Tributos: Double;
  VlDinheiro, VlCartao: Currency;
  It: TItemVenda;
  Cob: TPagamentoVenda;
begin
  VlTabela := 0; VlCustoFin := 0; VlCustoReal := 0; VlCustoCont := 0;
  Peso := 0; Volume := 0; Comissao := 0; Tributos := 0;
  for It in AVenda.Itens do
  begin
    VlTabela := VlTabela + It.Produto.PTabela * It.Qtde;
    VlCustoFin := VlCustoFin + It.Produto.CustoFin * It.Qtde;
    VlCustoReal := VlCustoReal + It.Produto.CustoReal * It.Qtde;
    VlCustoCont := VlCustoCont + It.Produto.CustoCont * It.Qtde;
    Peso := Peso + It.Produto.Peso * It.Qtde;
    Volume := Volume + It.Produto.Volume * It.Qtde;
    Comissao := Comissao + It.Total * It.Produto.PerCom / 100;
    Tributos := Tributos + It.VlTributos;
  end;
  VlDinheiro := 0;
  VlCartao := 0;
  for Cob in AVenda.Pagamentos do
    if Cob.CodCob = 'D' then
      VlDinheiro := VlDinheiro + Cob.Valor
    else
      VlCartao := VlCartao + Cob.Valor;

  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_INS_NFSAID;
    Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
    Q.ParamByName('SERIE').AsString := IntToStr(AContexto.Parametros.NumCxFiscal);
    Q.ParamByName('ESPECIE').AsString := ESPECIE_NF;
    Q.ParamByName('DTSAIDA').AsDateTime := DateOf(AData);
    Q.ParamByName('CODFISCAL').AsInteger := CODFISCAL_VENDA_CONSUMIDOR;
    Q.ParamByName('CODCONT').AsInteger := AContexto.Parametros.CodContCli;
    Q.ParamByName('CODFILIAL').AsString := AContexto.Parametros.CodFilial;
    Q.ParamByName('CODCLI').AsInteger := AVenda.CodCli;
    Q.ParamByName('NUMCX').AsInteger := AContexto.Parametros.NumCx;
    Q.ParamByName('CODFUNC').AsInteger := AContexto.Operador.CodFunc;
    Q.ParamByName('CONDVENDA').AsInteger := CONDVENDA_BALCAO;
    Q.ParamByName('CODPLPAG').AsInteger := AVenda.CodPlPag;
    Q.ParamByName('CODCOB').AsString := AVenda.CodCob;
    Q.ParamByName('NUMCUPOM').AsInteger := ANumNota;
    Q.ParamByName('VLCUSTOFIN').AsFloat := SimpleRoundTo(VlCustoFin, -4);
    Q.ParamByName('VLCUSTOREAL').AsFloat := SimpleRoundTo(VlCustoReal, -4);
    Q.ParamByName('VLFRETE').AsFloat := AVenda.VlFrete;
    Q.ParamByName('VLDESCONTO').AsFloat := AVenda.VlDesconto;
    Q.ParamByName('TOTPESO').AsFloat := SimpleRoundTo(Peso, -4);
    Q.ParamByName('NUMITENS').AsInteger := Length(AVenda.Itens);
    Q.ParamByName('VLTABELA').AsFloat := SimpleRoundTo(VlTabela, -2);
    Q.ParamByName('VLTOTAL').AsFloat := AVenda.Total;
    Q.ParamByName('VLOUTRAS').AsFloat := AVenda.VlDespesas;
    Q.ParamByName('CODVEND').AsInteger := AVenda.CodVend;
    Q.ParamByName('TOTVOLUME').AsFloat := SimpleRoundTo(Volume, -4);
    Q.ParamByName('VLCOMISSAO').AsFloat := SimpleRoundTo(Comissao, -4);
    Q.ParamByName('DTENTREGA').AsDateTime := AData;
    Q.ParamByName('VLCUSTOCONT').AsFloat := SimpleRoundTo(VlCustoCont, -4);
    Q.ParamByName('CODSUP').AsInteger := AVenda.CodSup;
    Q.ParamByName('SERIEECF').AsString := SERIEECF_NFCE;
    Q.ParamByName('NUMREGIAO').AsInteger := AVenda.NumRegiao;
    Q.ParamByName('HORAEMISSAO').AsString := FormatDateTime('h:n:s', AData);
    Q.ParamByName('NUMECF').AsInteger := AContexto.Parametros.NumCxFiscal;
    Q.ParamByName('VLTABELAORCA').AsFloat := AVenda.SubtotalItens;
    Q.ParamByName('VLTRIBUTOS').AsFloat := SimpleRoundTo(Tributos, -4);
    Q.ParamByName('AMBIENTE').AsString := Copy(AContexto.Parametros.AmbienteNFCe, 1, 1);
    Q.ParamByName('NUMSERIEEQUIP').AsString := NUMSERIEEQUIP_NOTAFISCAL;
    Q.ParamByName('POSICAO').AsString := POSICAO_LIBERADA;
    Q.ParamByName('VERSAOROTINA').AsString := Copy(AVersao, 1, 40);
    Q.ParamByName('HORAINICIO').AsString := FormatDateTime('hh:nn:ss', AVenda.HoraInicio);
    Q.ParamByName('HORAFIM').AsString := FormatDateTime('hh:nn:ss', AData);
    Q.ParamByName('VLDINHEIRO').AsFloat := VlDinheiro;
    Q.ParamByName('VLCARTAO').AsFloat := VlCartao;
    Q.ParamByName('OBS').AsString := Copy(Trim(AVenda.Obs), 1, 40);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaLocal.AcumularMeiosPagto(AQ: TFDQuery; const AContexto: TContextoPDV;
  const ACodCob: string; AValor: Currency; AData: TDateTime; const ATipoDoc: string);
begin
  AQ.SQL.Text := SQL_UPD_MEIOSPAGTO;
  AQ.ParamByName('VALOR').AsFloat := AValor;
  AQ.ParamByName('CODFILIAL').AsString := AContexto.Parametros.CodFilial;
  AQ.ParamByName('NUMCAIXA').AsInteger := AContexto.Parametros.NumCx;
  AQ.ParamByName('NUMCAIXAFISCAL').AsInteger := AContexto.Parametros.NumCxFiscal;
  AQ.ParamByName('CODCOB').AsString := ACodCob;
  AQ.ParamByName('DATA').AsDateTime := DateOf(AData);
  AQ.ParamByName('TIPODOC').AsString := ATipoDoc;
  AQ.ExecSQL;
  if AQ.RowsAffected = 0 then
  begin
    AQ.SQL.Text := SQL_INS_MEIOSPAGTO;
    AQ.ParamByName('CODFILIAL').AsString := AContexto.Parametros.CodFilial;
    AQ.ParamByName('NUMCAIXA').AsInteger := AContexto.Parametros.NumCx;
    AQ.ParamByName('NUMCAIXAFISCAL').AsInteger := AContexto.Parametros.NumCxFiscal;
    AQ.ParamByName('CODCOB').AsString := ACodCob;
    AQ.ParamByName('DATA').AsDateTime := DateOf(AData);
    AQ.ParamByName('TIPODOC').AsString := ATipoDoc;
    AQ.ParamByName('VALOR').AsFloat := AValor;
    AQ.ExecSQL;
  end;
end;

procedure TRepoVendaLocal.InserirItens(const AVenda: TVendaBalcao; ANumNota: Integer);
var
  Q: TFDQuery;
  I: Integer;
  It: TItemVenda;
  BasePC: Currency;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_INS_SAIDAI;
    for I := 0 to High(AVenda.Itens) do
    begin
      It := AVenda.Itens[I];
      BasePC := It.BasePisCofins;
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ParamByName('CODPROD').AsInteger := It.Produto.CodProd;
      Q.ParamByName('SEQ').AsInteger := I + 1;
      Q.ParamByName('QT').AsFloat := It.Qtde;
      Q.ParamByName('CUSTOCONT').AsFloat := It.Produto.CustoCont;
      Q.ParamByName('CUSTOREAL').AsFloat := It.Produto.CustoReal;
      Q.ParamByName('CUSTOFIN').AsFloat := It.Produto.CustoFin;
      Q.ParamByName('PTABELA').AsFloat := It.Produto.PTabela;
      Q.ParamByName('PVENDA').AsFloat := It.Produto.PVenda;
      Q.ParamByName('PERICM').AsFloat := It.Produto.PerIcm;
      Q.ParamByName('CODBARRA').AsFloat := It.Produto.CodBarraNum;
      Q.ParamByName('PERCOM').AsFloat := It.Produto.PerCom;
      Q.ParamByName('CODFISCALITEM').AsInteger := It.Produto.CodFiscal;
      Q.ParamByName('VLSUBTOT').AsFloat := It.Total;
      Q.ParamByName('QTUNITEMB').AsFloat := Max(It.Produto.QtUnit, 1);
      Q.ParamByName('BASEICMS').AsFloat := It.BaseIcms;
      Q.ParamByName('PVENDAORIGEM').AsFloat := It.Produto.PVenda;
      Q.ParamByName('SITTRIBUT').AsString := It.Produto.SitTribut;
      Q.ParamByName('CODST').AsInteger := It.Produto.CodSt;
      Q.ParamByName('CODICMTAB').AsFloat := It.Produto.CodIcmTab;
      Q.ParamByName('VLITEMTRIBUTOS').AsFloat := It.VlTributos;
      Q.ParamByName('CUSTOREP').AsFloat := It.Produto.CustoRep;
      Q.ParamByName('CODECF').AsString := Copy(It.Produto.CodEcf, 1, 4);
      Q.ParamByName('VLFRETE').AsFloat := It.VlFrete;
      Q.ParamByName('VLOUTRAS').AsFloat := It.VlOutras;
      Q.ParamByName('CODCLI').AsInteger := AVenda.CodCli;
      Q.ParamByName('NCM').AsString := Copy(It.Produto.Ncm, 1, 15);
      Q.ParamByName('CUSTOULTENT').AsFloat := It.Produto.CustoUltEnt;
      Q.ParamByName('PERCBASERED').AsFloat := It.Produto.PerBaseRed;
      Q.ParamByName('CODCEST').AsString := Copy(It.Produto.CodCest, 1, 7);
      Q.ParamByName('CODSITTRIBPISCOFINS').AsInteger := It.Produto.CodSitTribPisCofins;
      Q.ParamByName('PERPIS').AsFloat := It.Produto.PerPis;
      Q.ParamByName('PERCOFINS').AsFloat := It.Produto.PerCofins;
      Q.ParamByName('VLPIS').AsFloat := SimpleRoundTo(BasePC * It.Produto.PerPis / 100, -6);
      Q.ParamByName('VLCOFINS').AsFloat := SimpleRoundTo(BasePC * It.Produto.PerCofins / 100, -6);
      Q.ParamByName('VLBASEPISCOFINS').AsFloat := BasePC;
      Q.ParamByName('VLDESCRODAPE').AsFloat := It.VlDescRodape;
      Q.ParamByName('ESPECIE').AsString := ESPECIE_NF;
      Q.ExecSQL;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaLocal.InserirNFBase(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
  ANumNota: Integer);
var
  Q: TFDQuery;
  It: TItemVenda;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    for It in AVenda.Itens do
    begin
      Q.SQL.Text := SQL_UPD_NFBASE;
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ParamByName('PERICM').AsFloat := It.Produto.PerIcm;
      Q.ParamByName('VLBASE').AsFloat := It.BaseIcms;
      Q.ParamByName('VLICM').AsFloat := It.VlIcms;
      Q.ExecSQL;
      if Q.RowsAffected = 0 then
      begin
        Q.SQL.Text := SQL_INS_NFBASE;
        Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
        Q.ParamByName('PERICM').AsFloat := It.Produto.PerIcm;
        Q.ParamByName('CODCONT').AsInteger := AContexto.Parametros.CodContCli;
        Q.ParamByName('VLBASE').AsFloat := It.BaseIcms;
        Q.ParamByName('VLICM').AsFloat := It.VlIcms;
        Q.ExecSQL;
      end;
    end;
    Q.SQL.Text := SQL_ZERA_NFBASE;
    Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaLocal.InserirPagamentos(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
  ANumNota: Integer; AData: TDateTime);
var
  Q: TFDQuery;
  I: Integer;
  Pg: TPagamentoVenda;
  PerCom: Double;
begin
  PerCom := 0;
  if (Length(AVenda.Itens) > 0) then
    PerCom := AVenda.Itens[0].Produto.PerCom;
  Q := FConexoes.NovaQueryLocal;
  try
    for I := 0 to High(AVenda.Pagamentos) do
    begin
      Pg := AVenda.Pagamentos[I];
      Q.SQL.Text := SQL_INS_CRECEBER;
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ParamByName('PREST').AsInteger := I + 1;
      Q.ParamByName('CODCLI').AsInteger := AVenda.CodCli;
      Q.ParamByName('CODFILIAL').AsString := AContexto.Parametros.CodFilial;
      Q.ParamByName('NUMCX').AsInteger := AContexto.Parametros.NumCx;
      Q.ParamByName('CODFUNC').AsInteger := AContexto.Operador.CodFunc;
      Q.ParamByName('DTEMISSAO').AsDateTime := DateOf(AData);
      Q.ParamByName('DTVENC').AsDateTime := DateOf(AData);
      Q.ParamByName('VALOR').AsFloat := Pg.Valor;
      Q.ParamByName('CODCOB').AsString := Pg.CodCob;
      Q.ParamByName('VLAUX').AsFloat := Pg.ValorEntregue;
      Q.ParamByName('CODVEND').AsInteger := AVenda.CodVend;
      Q.ParamByName('PERCOM').AsFloat := PerCom;
      Q.ParamByName('CODSUP').AsInteger := AVenda.CodSup;
      if SameText(Trim(Pg.Tef), 'S') then
        Q.ParamByName('TEF').AsString := 'S'
      else
        Q.ParamByName('TEF').AsString := 'N';
      if SameText(Trim(Pg.PosTef), 'S') then
        Q.ParamByName('POS').AsString := 'S'
      else
        Q.ParamByName('POS').AsString := 'N';
      if Pg.QtParcelas > 0 then
        Q.ParamByName('QTPARCELAS').AsInteger := Pg.QtParcelas
      else
        Q.ParamByName('QTPARCELAS').AsInteger := 0;
      if SameText(Trim(Pg.ParcelamentoTef), 'S') then
        Q.ParamByName('PARCELAMENTOTEF').AsString := 'S'
      else
        Q.ParamByName('PARCELAMENTOTEF').AsString := 'N';
      Q.ParamByName('PRESTTEF').AsInteger := Pg.PrestTef;
      Q.ParamByName('FORMAPGTONOECF').AsString := Copy(UpperCase(Pg.Descricao), 1, 16);
      if Pg.CodCobSefaz <> '' then
        Q.ParamByName('CODCOBSEFAZ').AsString := Pg.CodCobSefaz
      else
      begin
        Q.ParamByName('CODCOBSEFAZ').DataType := ftString;
        Q.ParamByName('CODCOBSEFAZ').Clear;
      end;
      Q.ParamByName('VLTROCO').AsFloat := Pg.Troco;
      if Trim(Pg.NsuPagDigital) <> '' then
        Q.ParamByName('NSUPAGDIGITAL').AsString := Copy(Pg.NsuPagDigital, 1, 200)
      else
      begin
        Q.ParamByName('NSUPAGDIGITAL').DataType := ftString;
        Q.ParamByName('NSUPAGDIGITAL').Clear;
      end;
      if Trim(Pg.NumTransPagDigital) <> '' then
        Q.ParamByName('NUMTRANSPAGDIGITAL').AsString := Copy(Pg.NumTransPagDigital, 1, 200)
      else
      begin
        Q.ParamByName('NUMTRANSPAGDIGITAL').DataType := ftString;
        Q.ParamByName('NUMTRANSPAGDIGITAL').Clear;
      end;
      if Trim(Pg.ProcessadorTransPagDigital) <> '' then
        Q.ParamByName('PROCESSADORTRANSPAGDIGITAL').AsString :=
          Copy(Pg.ProcessadorTransPagDigital, 1, 100)
      else
      begin
        Q.ParamByName('PROCESSADORTRANSPAGDIGITAL').DataType := ftString;
        Q.ParamByName('PROCESSADORTRANSPAGDIGITAL').Clear;
      end;
      if Trim(Pg.NsuTef) <> '' then
        Q.ParamByName('NSUTEF').AsString := Copy(Pg.NsuTef, 1, 15)
      else
      begin
        Q.ParamByName('NSUTEF').DataType := ftString;
        Q.ParamByName('NSUTEF').Clear;
      end;
      if Trim(Pg.CodAutorizacaoTef) <> '' then
        Q.ParamByName('CODAUTORIZACAOTEF').AsString := Copy(Pg.CodAutorizacaoTef, 1, 15)
      else
      begin
        Q.ParamByName('CODAUTORIZACAOTEF').DataType := ftString;
        Q.ParamByName('CODAUTORIZACAOTEF').Clear;
      end;
      if Trim(Pg.TipoOperacaoTef) <> '' then
        Q.ParamByName('TIPOOPERACAOTEF').AsString := Copy(Pg.TipoOperacaoTef, 1, 4)
      else
      begin
        Q.ParamByName('TIPOOPERACAOTEF').DataType := ftString;
        Q.ParamByName('TIPOOPERACAOTEF').Clear;
      end;
      if Trim(Pg.CodBandeiraTef) <> '' then
        Q.ParamByName('CODBANDEIRATEF').AsString := Copy(Pg.CodBandeiraTef, 1, 5)
      else
      begin
        Q.ParamByName('CODBANDEIRATEF').DataType := ftString;
        Q.ParamByName('CODBANDEIRATEF').Clear;
      end;
      if Trim(Pg.NsuHost) <> '' then
        Q.ParamByName('NSUHOST').AsString := Copy(Pg.NsuHost, 1, 15)
      else
      begin
        Q.ParamByName('NSUHOST').DataType := ftString;
        Q.ParamByName('NSUHOST').Clear;
      end;
      if Trim(Pg.SerialPos) <> '' then
        Q.ParamByName('SERIALPOS').AsString := Copy(Pg.SerialPos, 1, 20)
      else
      begin
        Q.ParamByName('SERIALPOS').DataType := ftString;
        Q.ParamByName('SERIALPOS').Clear;
      end;
      Q.ExecSQL;

      { GRAVARMEIOSPAGTO antes do detalhe, como o prc_CRECEBER do 2030. }
      AcumularMeiosPagto(Q, AContexto, Pg.CodCob, Pg.Valor, AData, TIPODOC_CUPOM);

      Q.SQL.Text := SQL_INS_DETALHECUPOM;
      Q.ParamByName('CODFILIAL').AsString := AContexto.Parametros.CodFilial;
      Q.ParamByName('NUMCAIXA').AsInteger := AContexto.Parametros.NumCx;
      Q.ParamByName('NUMCAIXAFISCAL').AsInteger := AContexto.Parametros.NumCxFiscal;
      Q.ParamByName('CODCOB').AsString := Pg.CodCob;
      Q.ParamByName('VALORPAGO').AsFloat := Pg.Valor;
      Q.ParamByName('DATA').AsDateTime := DateOf(AData);
      Q.ParamByName('CODFUNC').AsInteger := AContexto.Operador.CodFunc;
      Q.ExecSQL;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaLocal.GuardarUltimaNota(ANumNota: Integer);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_ULTIMA_NOTA;
    Q.ParamByName('NUMNOTAULT').AsInteger := ANumNota;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TRepoVendaLocal.Gravar(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
  const AVersao: string): Integer;
var
  Conn: TFDConnection;
  Agora: TDateTime;
begin
  if Length(AVenda.Itens) = 0 then
    raise EPDVErro.Create('Nota fiscal sem itens.');
  if Length(AVenda.Pagamentos) = 0 then
    raise EPDVErro.Create('Informe o pagamento da venda.');
  if AVenda.TotalPago < AVenda.Total then
    raise EPDVErro.Create('O valor pago é menor que o valor da venda.');

  Conn := FConexoes.Local;
  Agora := Now;
  Conn.StartTransaction;
  try
    Result := ReservarNumNota;
    InserirCabecalho(AContexto, AVenda, Result, Agora, AVersao);
    InserirItens(AVenda, Result);
    InserirNFBase(AContexto, AVenda, Result);
    InserirPagamentos(AContexto, AVenda, Result, Agora);
    GuardarUltimaNota(Result);
    Conn.Commit;
  except
    Conn.Rollback;
    raise;
  end;
end;

procedure TRepoVendaLocal.MarcarEnviada(ANumNota: Integer; ANumTransVenda: Int64);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    FConexoes.Local.StartTransaction;
    try
      Q.SQL.Text := SQL_MARCAR_ENVIADA;
      Q.ParamByName('NUMTRANSVENDA').AsFloat := ANumTransVenda;
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ExecSQL;
      FConexoes.Local.Commit;
    except
      FConexoes.Local.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaLocal.AtualizarDadosNFCe(ANumNota: Integer; const ADados: TResultadoNFCe);
var
  Q: TFDQuery;
begin
  if Trim(ADados.Chave) = '' then
    Exit;
  Q := FConexoes.NovaQueryLocal;
  try
    FConexoes.Local.StartTransaction;
    try
      Q.SQL.Text := SQL_UPD_NFCE;
      Q.ParamByName('CHAVENFCE').AsString := Copy(Trim(ADados.Chave), 1, 44);
      Q.ParamByName('SITUACAONFCE').AsString := Copy(Trim(ADados.Situacao), 1, 10);
      Q.ParamByName('PROTOCOLONFCE').AsString := Copy(Trim(ADados.Protocolo), 1, 20);
      Q.ParamByName('QRCODENFCE').AsString := ADados.QRCode;
      Q.ParamByName('TIPOEMISSAO').AsString := Copy(Trim(ADados.TipoEmissao), 1, 1);
      if Q.ParamByName('TIPOEMISSAO').AsString = '' then
        Q.ParamByName('TIPOEMISSAO').AsString := '1';
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ExecSQL;
      FConexoes.Local.Commit;
    except
      FConexoes.Local.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaLocal.GravarConsumidor(ANumNota: Integer; const AConsumidor: TConsumidorBalcao);
var
  Q: TFDQuery;
begin
  if not AConsumidor.Informado then
    Exit;
  Q := FConexoes.NovaQueryLocal;
  try
    FConexoes.Local.StartTransaction;
    try
      Q.SQL.Text := SQL_DEL_CONSUM;
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ExecSQL;
      Q.SQL.Text := SQL_INS_CONSUM;
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ParamByName('CLIENTE').AsString := Copy(Trim(AConsumidor.Cliente), 1, 40);
      Q.ParamByName('ENDERENT').AsString := Copy(Trim(AConsumidor.EnderecoEnt), 1, 40);
      Q.ParamByName('BAIRROENT').AsString := Copy(Trim(AConsumidor.BairroEnt), 1, 40);
      Q.ParamByName('MUNICENT').AsString := Copy(Trim(AConsumidor.MunicipioEnt), 1, 40);
      Q.ParamByName('CEPENT').AsString := '';
      Q.ParamByName('IEENT').AsString := Copy(Trim(AConsumidor.IeEnt), 1, 15);
      Q.ParamByName('ESTENT').AsString := Copy(Trim(AConsumidor.EstEnt), 1, 2);
      Q.ParamByName('CGCENT').AsString := Copy(Trim(AConsumidor.CgcEnt), 1, 18);
      Q.ParamByName('IDENTIFICACAO_ESTRANGEIRO').AsString :=
        Copy(Trim(AConsumidor.IdEstrangeiro), 1, 20);
      Q.ExecSQL;
      FConexoes.Local.Commit;
    except
      FConexoes.Local.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoVendaLocal.NotasPendentes(ADataIni, ADataFim: TDate): TArray<Integer>;
var
  Q: TFDQuery;
begin
  Result := nil;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_PENDENTES;
    Q.ParamByName('DTINI').AsDateTime := DateOf(ADataIni);
    Q.ParamByName('DTFIM').AsDateTime := DateOf(ADataFim) + EncodeTime(23, 59, 59, 0);
    Q.Open;
    while not Q.Eof do
    begin
      Result := Result + [Q.Fields[0].AsInteger];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoVendaLocal.NotasSemChaveNFCe(AData: TDate): TArray<Integer>;
var
  Q: TFDQuery;
begin
  Result := nil;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_SEM_CHAVE;
    Q.ParamByName('DTINI').AsDateTime := DateOf(AData);
    Q.ParamByName('DTFIM').AsDateTime := DateOf(AData) + EncodeTime(23, 59, 59, 0);
    Q.Open;
    while not Q.Eof do
    begin
      Result := Result + [Q.Fields[0].AsInteger];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoVendaLocal.NotasComChaveNFCe(AData: TDate): TArray<Integer>;
var
  Q: TFDQuery;
begin
  Result := nil;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_COM_CHAVE;
    Q.ParamByName('DTINI').AsDateTime := DateOf(AData);
    Q.ParamByName('DTFIM').AsDateTime := DateOf(AData) + EncodeTime(23, 59, 59, 0);
    Q.Open;
    while not Q.Eof do
    begin
      Result := Result + [Q.Fields[0].AsInteger];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoVendaLocal.DadosNFCeNota(ANumNota: Integer; out AChave, AProtocolo: string): Boolean;
var
  Q: TFDQuery;
begin
  AChave := '';
  AProtocolo := '';
  Result := False;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_DADOS_NFCE;
    Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
    Q.Open;
    if Q.IsEmpty then
      Exit;
    AChave := Trim(Q.FieldByName('CHAVENFCE').AsString);
    AProtocolo := Trim(Q.FieldByName('PROTOCOLONFCE').AsString);
    Result := AChave <> '';
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaLocal.MarcarCanceladaNFCe(ANumNota: Integer; const AProtocoloCancel: string);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    FConexoes.Local.StartTransaction;
    try
      Q.SQL.Text := SQL_CANCELAR_NFCE;
      Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
      Q.ParamByName('PROTOCOLO').AsString := Copy(Trim(AProtocoloCancel), 1, 20);
      Q.ExecSQL;
      FConexoes.Local.Commit;
    except
      FConexoes.Local.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoVendaLocal.PagamentosDigitais(ANumNota: Integer): TPagamentosVenda;
var
  Q: TFDQuery;
  Pg: TPagamentoVenda;
begin
  Result := nil;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_PAG_DIGITAL_NOTA;
    Q.ParamByName('NUMNOTA').AsInteger := ANumNota;
    Q.Open;
    while not Q.Eof do
    begin
      Pg := Default(TPagamentoVenda);
      Pg.CodCob := Trim(Q.FieldByName('CODCOB').AsString);
      Pg.Valor := Q.FieldByName('VALOR').AsFloat;
      Pg.CarteiraDigital := True;
      Pg.NsuPagDigital := Trim(Q.FieldByName('NSUPAGDIGITAL').AsString);
      Pg.NumTransPagDigital := Trim(Q.FieldByName('NUMTRANSPAGDIGITAL').AsString);
      Pg.ProcessadorTransPagDigital := Trim(Q.FieldByName('PROCESSADORTRANSPAGDIGITAL').AsString);
      Result := Result + [Pg];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

end.
