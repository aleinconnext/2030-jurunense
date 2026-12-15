unit uPDV.Repo.PedidoVA;

{ Consultas e dados do consumidor do pedido da venda assistida (Oracle WinThor), como nas telas auxiliares do
  fVendaAssistida do 2030:
  - I  Itens do pedido (frmItensPedido): SELECT do qryItensPedido do .dfm original.
  - O  Forma de pagamento do pedido (frmFormaPagtoPedido.Exibir): PCPRESTPEDIDO + PCCOB.
  - B  Dados do consumidor final (frmClienteBALCAO.InformarCPF_VA): PCVENDACONSUM do pedido; sem linha, os dados
       vêm do cliente do pedido (cdsPCPEDC, que lê PCCLIENT). Ao confirmar, INSERT/UPDATE em PCVENDACONSUM do
       TV7 e, se o TV8 já existir (PCPEDC.NUMPEDENTFUT = TV7 e CONDVENDA = 8), também do TV8.
  - Reimpressão da Venda Assistida (frmReimpressaoVendaAssistida.edtNumPedKeyDown): PCPEDC do pedido TV7/TV1.
  - V  Validar Retirada Imediata (frmValidarRI): itens 'RI' do pedido que o produto manda conferir no
       checkout (PCPRODUT.CONFERENOCHECKOUT = 'S'), como no prc_AlimentarQueryValidacaoRI.
  - T  Lotes do pedido (frmInserirLotesPedido): produtos 'RI' com PCPRODUT.ESTOQUEPORLOTE = 'S', lotes do
       PCLOTE da filial de retirada e o vínculo PCPEDI.NUMLOTE/CODAGREGACAO + reserva PCLOTE.QTRESERV.
  Os textos SQL são os literais do binário (fontes\untFormaPagtoPedido.pas, untClienteBALCAO.pas,
  untReimpressaoVendaAssistida.pas, untInserirLotesPedido.pas e o .dfm do ufrmItensPedido). }

interface

uses
  System.SysUtils, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Conexoes;

type
  TItemPedidoVA = record
    CodProd: Int64;
    Descricao: string;
    TipoEntrega: string;
    CodFilial: string;
    CodFilialRetira: string;
    DtEntrega: TDateTime;
    PVenda: Double;
    Qt: Double;
  end;

  TPrestPedidoVA = record
    CodCob: string;
    Cobranca: string;
    QtParcelas: Double;
    DtVenc: TDateTime;
    Valor: Double;
  end;

  { Campos do frmClienteBALCAO (PCVENDACONSUM). }
  TDadosConsumidor = record
    Cliente: string;
    EnderEnt: string;
    BairroEnt: string;
    MunicEnt: string;
    EstEnt: string;
    CepEnt: string;
    CgcEnt: string;
    IeEnt: string;
    IdEstrangeiro: string;
  end;

  TPedidoReimpressao = record
    Posicao: string;
    CondVenda: Integer;
    VendaAssistida: string;
    VlTotal: Currency;
  end;

  { Linha das grades "Itens à Confirmar"/"Itens Confirmados" do frmValidarRI (cdsValidar/cdsValido). }
  TItemRI = record
    NumSeq: Integer;
    CodAuxiliar: string;
    CodProd: Int64;
    Descricao: string;
    PVenda: Double;
    Qt: Double;
    QtValida: Double;
    Embalagem: string;
    Unidade: string;
    CodFormula: string;
    CodBase: string;
    VolumeDesejado: Double;
    SiglaQualidade: string;
    Alternativo: string;
    Marca: string;
    ItemCesta: string;
  end;

  { Linha da grade "Produtos com Lotes" do frmInserirLotesPedido (qryLotesProdutos). }
  TProdutoComLote = record
    NumSeq: Integer;
    CodProd: Int64;
    Descricao: string;
    Embalagem: string;
    Unidade: string;
    CodFilialRetira: string;
    Qt: Double;
  end;

  { Linha da grade "Lotes" (cdsItemLotesProduto, alimentada pelo PCLOTE da filial de retirada). }
  TLoteProduto = record
    CodFilial: string;
    CodProd: Int64;
    Qt: Double;
    DtValidade: TDateTime;
    DataFabricacao: TDateTime;
    NumLote: string;
    NumLoteFab: string;
    NumLoteFornec: string;
    Fabricante: string;
    CodBarra: string;
    CodAgregacao: string;
  end;

  { Linha da grade "Lotes Selecionados" (cdsItemLotesInseridos). }
  TLoteSelecionado = record
    NumSeq: Integer;
    CodProd: Int64;
    CodFilial: string;
    NumLote: string;
    Qt: Double;
    QtPedido: Double;
    DtValidade: TDateTime;
  end;

  TRepoPedidoVA = class
  private
    FConexoes: TConexoes;
    procedure GravarConsumidorPedido(Q: TFDQuery; ANumPed: Int64; const ADados: TDadosConsumidor);
  public
    constructor Create(AConexoes: TConexoes);
    function ItensPedido(ANumPed: Int64): TArray<TItemPedidoVA>;
    function FormaPagtoPedido(ANumPed: Int64): TArray<TPrestPedidoVA>;
    { PCVENDACONSUM do pedido; sem linha, os dados do cliente do pedido. }
    function LerConsumidor(ANumPed, ACodCli: Int64): TDadosConsumidor;
    procedure GravarConsumidor(ANumPed: Int64; const ADados: TDadosConsumidor);
    { PARAMETRO (Firebird): SOLICITACPFCNPJECF = 'S' e VALOROBRIGDIGCPFCNPJ > 0 tornam o CPF/CNPJ obrigatório
      nas vendas a partir desse valor. }
    function ValorObrigaCpfCnpj: Currency;
    function BuscarPedidoReimpressao(ANumPed: Int64; out APedido: TPedidoReimpressao): Boolean;

    { ---- V: validação dos itens de retirada imediata ---- }
    { Itens 'RI' do pedido que o produto manda conferir no checkout (CONFERENOCHECKOUT = 'S'). }
    function ItensRIaConferir(ANumPed: Int64): TArray<TItemRI>;
    { Há item 'RI' no pedido (habilita o V, como no cdsPCPEDCAfterScroll). }
    function TemItemRI(ANumPed: Int64): Boolean;

    { ---- T: lotes do pedido ---- }
    { Há item 'RI' de produto com ESTOQUEPORLOTE = 'S' (habilita o T). }
    function TemProdutoComLote(ANumPed: Int64): Boolean;
    function ProdutosComLote(ANumPed: Int64; const ACodFilial: string): TArray<TProdutoComLote>;
    { Lotes disponíveis do produto na filial (PCLOTE, SQL montado em tempo de execução pelo 2030). }
    function LotesDoProduto(const ACodFilial: string; ACodProd: Int64): TArray<TLoteProduto>;
    { Qtde total em lotes do produto na filial (PCESTROLO, SQL de projeto do qryTotalLotesProd no .dfm). }
    function QtEstoqueLotes(const ACodFilial: string; ACodProd: Int64): Double;
    { Lotes já vinculados aos itens do pedido (PCPEDI.NUMLOTE preenchido). }
    function LotesInformados(ANumPed: Int64): TArray<TLoteSelecionado>;
    { Produtos 'RI' com ESTOQUEPORLOTE = 'S' ainda sem lote (validarQuantidadeLoteComQtPedida). }
    function ProdutosSemLote(ANumPed: Int64): TArray<string>;
    { Vincula/desvincula o lote ao item do pedido e reserva/libera a quantidade no PCLOTE. }
    procedure VincularLote(ANumPed: Int64; ANumSeq: Integer; ACodProd: Int64;
      const ANumLote, ACodAgregacao, ACodBarra: string; AQtPedido: Double);
    procedure DesvincularLote(ANumPed: Int64; ANumSeq: Integer; ACodProd: Int64;
      const ANumLote, ACodBarra: string; AQtPedido: Double);
    { Limpa todos os lotes informados no pedido (actCancelarExecute). }
    procedure CancelarLotesPedido(ANumPed: Int64);
  end;

implementation

const
  SQL_ITENS =
    'SELECT I.CODPROD, ' +
    '       P.DESCRICAO, ' +
    '       I.TIPOENTREGA, ' +
    '       C.CODFILIAL, ' +
    '       NVL(I.CODFILIALRETIRA, C.CODFILIAL) CODFILIALRETIRA, ' +
    '       I.DTENTREGA, ' +
    '       I.PVENDA, ' +
    '       (I.QT / DECODE(NVL(I.QTUNITEMB, 0), 0, 1, I.QTUNITEMB)) QT ' +
    '  FROM PCPEDC C, PCPEDI I, PCPRODUT P ' +
    ' WHERE C.NUMPED = I.NUMPED ' +
    '   AND I.CODPROD = P.CODPROD ' +
    '   AND C.NUMPED = :NUMPED ' +
    ' ORDER BY I.TIPOENTREGA, CODFILIALRETIRA, P.DESCRICAO';

  SQL_FORMA_PAGTO =
    '  SELECT PCPRESTPEDIDO.CODCOB ' +
    '       , PCPRESTPEDIDO.DTVENC ' +
    '       , PCPRESTPEDIDO.VALOR ' +
    '       , NVL(PCPRESTPEDIDO.QTPARCELAS, 1) QTPARCELAS ' +
    '       , PCCOB.COBRANCA ' +
    '    FROM PCPRESTPEDIDO ' +
    '       , PCCOB ' +
    '   WHERE PCPRESTPEDIDO.CODCOB = PCCOB.CODCOB(+) ' +
    '     AND PCPRESTPEDIDO.NUMPED = :NUMPED ' +
    'ORDER BY PCPRESTPEDIDO.PREST';

  SQL_CONSUMIDOR =
    'SELECT NUMPED ' +
    '     , CLIENTE ' +
    '     , ENDERENT ' +
    '     , BAIRROENT ' +
    '     , MUNICENT ' +
    '     , CEPENT  ' +
    '     , IEENT' +
    '     , ESTENT' +
    '     , IDENTIFICACAO_ESTRANGEIRO ' +
    '     , CGCENT ' +
    '  FROM PCVENDACONSUM ' +
    ' WHERE NUMPED =:NUMPED';

  { Campos do cliente que o cdsPCPEDC do fVendaAssistida traz de PCCLIENT. }
  SQL_CLIENTE_PEDIDO =
    'SELECT CLIENTE, ENDERENT, BAIRROENT, MUNICENT, ESTENT, CEPENT, CGCENT, IEENT ' +
    '  FROM PCCLIENT WHERE CODCLI = :CODCLI';

  SQL_TV8 =
    'SELECT NUMPED' +
    ' FROM PCPEDC' +
    ' WHERE NUMPEDENTFUT = :NUMPED' +
    ' AND CONDVENDA = 8';

  SQL_EXISTE_CONSUMIDOR = 'SELECT NUMPED FROM PCVENDACONSUM WHERE NUMPED =:NUMPED';

  SQL_INS_CONSUMIDOR =
    'INSERT INTO PCVENDACONSUM ' +
    '(NUMPED, CLIENTE, ' +
    'ENDERENT, BAIRROENT, ' +
    'MUNICENT, CEPENT, ' +
    'IEENT, ESTENT, ' +
    'CGCENT, IDENTIFICACAO_ESTRANGEIRO )' +
    'VALUES' +
    '(:NUMPED, :CLIENTE, ' +
    ':ENDERENT, :BAIRROENT, ' +
    ':MUNICENT, :CEPENT,' +
    ':IEENT, :ESTENT, ' +
    ':CGCENT, :IDENTIFICACAO_ESTRANGEIRO )';

  SQL_UPD_CONSUMIDOR =
    'UPDATE PCVENDACONSUM SET ' +
    'CLIENTE = :CLIENTE, IDENTIFICACAO_ESTRANGEIRO = :IDENTIFICACAO_ESTRANGEIRO,' +
    'ENDERENT = :ENDERENT, BAIRROENT = :BAIRROENT, ' +
    'MUNICENT = :MUNICENT, CEPENT = :CEPENT, ' +
    'IEENT = :IEENT, ESTENT = :ESTENT, ' +
    'CGCENT = :CGCENT ' +
    'WHERE NUMPED = :NUMPED ';

  SQL_PEDIDO_REIMPRESSAO =
    'SELECT POSICAO, CONDVENDA, VENDAASSISTIDA, VLTOTAL FROM PCPEDC ' +
    'WHERE NUMPED=:NUMPED AND (CONDVENDA = 7 OR CONDVENDA = 1)';

  { Itens do cdsPCPedI do fVendaAssistida restritos ao que o prc_AlimentarQueryValidacaoRI leva para o
    cdsValidar: TIPOENTREGA 'RI' e produto marcado para conferir no checkout (rotina 203). }
  { EMBALAGEM/CODFORMULA/etc. no cdsValidar do 2030 vêm do cdsPCPedI (dataset local), não de colunas
    literais de PCPEDI no BDTESTE — PCPEDI.EMBALAGEM não existe (ORA-00904). Usamos PCPRODUT e nulos. }
  SQL_ITENS_RI =
    'SELECT PCPEDI.NUMSEQ ' +
    '     , PCPEDI.CODAUXILIAR ' +
    '     , PCPEDI.CODPROD ' +
    '     , PCPRODUT.DESCRICAO ' +
    '     , PCPEDI.COMPLEMENTO ' +
    '     , PCPEDI.PVENDA ' +
    '     , NVL(PCPEDI.QT, 0) QT ' +
    '     , NVL(PCPRODUT.EMBALAGEM, '''') EMBALAGEM ' +
    '     , PCPRODUT.UNIDADE ' +
    '     , CAST(NULL AS VARCHAR2(40)) CODFORMULA ' +
    '     , CAST(NULL AS VARCHAR2(40)) CODBASE ' +
    '     , CAST(NULL AS NUMBER) VOLUMEDESEJADO ' +
    '     , CAST(NULL AS VARCHAR2(20)) SIGLAQUALIDADE ' +
    '     , CAST(NULL AS VARCHAR2(1)) ALTERNATIVO ' +
    '     , PCMARCA.MARCA ' +
    '  FROM PCPEDI ' +
    '     , PCPRODUT ' +
    '     , PCMARCA ' +
    ' WHERE PCPEDI.CODPROD = PCPRODUT.CODPROD ' +
    '   AND PCPRODUT.CODMARCA = PCMARCA.CODMARCA(+) ' +
    '   AND PCPEDI.NUMPED = :NUMPED ' +
    '   AND NVL(PCPEDI.TIPOENTREGA, ''RI'') = ''RI'' ' +
    '   AND NVL(PCPRODUT.CONFERENOCHECKOUT, ''N'') = ''S'' ' +
    ' ORDER BY PCPEDI.NUMSEQ';

  SQL_TEM_ITEM_RI =
    'SELECT COUNT(*) CONTADOR FROM PCPEDI ' +
    ' WHERE PCPEDI.NUMPED = :NUMPED ' +
    '   AND NVL(PCPEDI.TIPOENTREGA, ''RI'') = ''RI''';

  { cdsPCPEDCAfterScroll: Locate('TIPOENTREGA;ESTOQUEPORLOTE', ['RI', 'S']) habilita o botão de lote. }
  SQL_TEM_PRODUTO_LOTE =
    'SELECT COUNT(*) CONTADOR ' +
    '  FROM PCPEDI ' +
    '     , PCPRODUT ' +
    ' WHERE PCPEDI.CODPROD = PCPRODUT.CODPROD ' +
    '   AND PCPEDI.NUMPED = :NUMPED ' +
    '   AND NVL(PCPRODUT.ESTOQUEPORLOTE, ''N'') = ''S'' ' +
    '   AND NVL(PCPEDI.TIPOENTREGA, ''RI'') = ''RI''';

  { qryLotesProdutos do frmInserirLotesPedido (pnTIPOVENDA = 2, venda assistida). }
  SQL_PRODUTOS_COM_LOTE =
    'SELECT PCPEDI.CODPROD, ' +
    '       PCPEDI.NUMSEQ, ' +
    '       NVL(PCPEDI.QT,0) QT, ' +
    '       NVL(PCPEDI.CODFILIALRETIRA, :CODFILIAL) CODFILIALRETIRA, ' +
    '       PCPRODUT.DESCRICAO, ' +
    '       PCPRODUT.EMBALAGEM, ' +
    '       PCPRODUT.UNIDADE ' +
    'FROM PCPEDI, PCPRODUT' +
    ' WHERE PCPEDI.CODPROD = PCPRODUT.CODPROD ' +
    'AND PCPEDI.NUMPED = :NUMPED' +
    ' AND NVL(PCPRODUT.ESTOQUEPORLOTE, ''N'') = ''S'' ' +
    'AND NVL(PCPEDI.TIPOENTREGA, ''RI'') = ''RI''';

  { qryItemLotesProd do qryLotesProdutosAfterScroll. }
  SQL_LOTES_PRODUTO =
    'SELECT CODFILIAL, CODPROD, (NVL(QT, 0) - NVL(QTRESERV, 0)) QT, DTVALIDADE, DATAFABRICACAO, NUMLOTE, ' +
    '       CODBARRA,' +
    '       NUMLOTEFAB, NUMLOTEFORNEC, FABRICANTE, CODAGREGACAO ' +
    'FROM PCLOTE ' +
    'WHERE CODFILIAL = :CODFILIAL ' +
    'AND CODPROD = :CODPROD ' +
    'ORDER BY DTVALIDADE ';

  { qryTotalLotesProd (SQL de projeto do .dfm do v36). }
  SQL_TOTAL_LOTES_PROD =
    'SELECT SUM(QT) QT' +
    ' FROM PCESTROLO' +
    ' WHERE CODFILIAL = :CODFILIAL' +
    ' AND CODPROD = :CODPROD' +
    ' AND QT > 0';

  SQL_LOTES_INFORMADOS =
    'SELECT PCPEDI.NUMSEQ' +
    '     , PCLOTE.CODFILIAL' +
    '     , PCLOTE.CODPROD ' +
    '     , (NVL(PCLOTE.QT, 0) - NVL(PCLOTE.QTRESERV, 0)) QT' +
    '     , PCPEDI.QT QTPEDIDO' +
    '     , PCLOTE.DTVALIDADE' +
    '     , PCLOTE.NUMLOTE ' +
    '  FROM PCPEDI' +
    '     , PCLOTE' +
    '     , PCPRODUT ' +
    '     , PCPEDC ' +
    ' WHERE PCPEDI.CODPROD = PCPRODUT.CODPROD ' +
    '   AND PCPEDI.NUMLOTE = PCLOTE.NUMLOTE ' +
    '   AND PCPEDI.CODPROD = PCLOTE.CODPROD ' +
    '   AND NVL(PCPEDI.CODFILIALRETIRA, PCPEDC.CODFILIAL) = PCLOTE.CODFILIAL  ' +
    '   AND PCPEDI.NUMPED = PCPEDC.NUMPED' +
    '   AND PCPEDI.NUMLOTE IS NOT NULL ' +
    '   AND PCPEDI.NUMPED = :NUMPED' +
    '   AND NVL(PCPRODUT.ESTOQUEPORLOTE, ''N'') = ''S'' ' +
    '   AND NVL(PCPEDI.TIPOENTREGA, ''RI'') = ''RI''';

  SQL_PRODUTOS_SEM_LOTE =
    'SELECT (PCPEDI.CODPROD || ''-'' || PCPRODUT.DESCRICAO) PRODUTO ' +
    '  FROM PCPEDI ' +
    '     , PCPRODUT ' +
    ' WHERE PCPEDI.NUMPED = :NUMPED ' +
    '   AND PCPEDI.CODPROD = PCPRODUT.CODPROD ' +
    '   AND PCPEDI.NUMLOTE IS NULL ' +
    '   AND NVL(PCPRODUT.ESTOQUEPORLOTE, ''N'') = ''S'' ' +
    '   AND NVL(PCPEDI.TIPOENTREGA, ''RI'') = ''RI''';

  SQL_VINCULAR_LOTE =
    'UPDATE PCPEDI SET NUMLOTE = :NUMLOTE,                  ' +
    '                  CODAGREGACAO = :CODAGREGACAO         ' +
    'WHERE  ( (NUMPED = :NUMPED) OR                         ' +
    '       (NUMPED IN (SELECT C.NUMPED                     ' +
    '                     FROM PCPEDC C                     ' +
    '                    WHERE C.NUMPEDENTFUT = :NUMPED)) ) ' +
    'AND CODPROD = :CODPROD AND NUMSEQ = :NUMSEQ            ';

  SQL_DESVINCULAR_LOTE =
    'UPDATE PCPEDI SET NUMLOTE = NULL,                      ' +
    '                  CODAGREGACAO =  NULL                 ' +
    'WHERE  ( (NUMPED = :NUMPED) OR                         ' +
    '       (NUMPED IN (SELECT C.NUMPED                     ' +
    '                     FROM PCPEDC C                     ' +
    '                    WHERE C.NUMPEDENTFUT = :NUMPED)) ) ' +
    'AND CODPROD = :CODPROD AND NUMSEQ = :NUMSEQ            ';

  SQL_RESERVAR_LOTE =
    'UPDATE PCLOTE SET QTRESERV = QTRESERV + :QT ' +
    'WHERE CODPROD = :CODPROD ' +
    'AND NUMLOTE = :NUMLOTE ' +
    'AND CODBARRA = :CODBARRA ';

  SQL_LIBERAR_LOTE =
    'UPDATE PCLOTE SET QTRESERV = GREATEST(QTRESERV - :QT, 0) ' +
    'WHERE CODPROD = :CODPROD ' +
    'AND NUMLOTE = :NUMLOTE ' +
    'AND CODBARRA = :CODBARRA ';

  SQL_CANCELAR_LOTES =
    'BEGIN' +
    '  FOR ITENS IN ( ' +
    '                 SELECT PCPEDI.CODPROD ' +
    '                      , PCPEDI.QT ' +
    '                      , PCPEDI.CODAUXILIAR ' +
    '                      , PCPEDI.NUMLOTE' +
    '                   FROM PCPEDI ' +
    '                      , PCPRODUT ' +
    '                  WHERE PCPEDI.CODPROD = PCPRODUT.CODPROD' +
    '                    AND NVL(PCPRODUT.ESTOQUEPORLOTE, ''N'') = ''S'' ' +
    '                    AND PCPEDI.NUMPED = :NUMPED ' +
    '                    AND PCPEDI.NUMLOTE IS NOT NULL' +
    '                    AND NVL(PCPEDI.TIPOENTREGA, ''RI'') = ''RI''' +
    '               ) ' +
    '  LOOP ' +
    '    UPDATE PCLOTE ' +
    '       SET QTRESERV = GREATEST(QTRESERV - ITENS.QT, 0) ' +
    '     WHERE CODPROD = ITENS.CODPROD ' +
    '       AND NUMLOTE = ITENS.NUMLOTE ' +
    '       AND CODBARRA = ITENS.CODAUXILIAR; ' +
    '  END LOOP; ' +
    '  UPDATE PCPEDI ' +
    '     SET NUMLOTE = NULL,                      ' +
    '         CODAGREGACAO =  NULL                 ' +
    '  WHERE NUMPED IN (SELECT C.NUMPED                     ' +
    '                       FROM PCPEDC C                     ' +
    '                      WHERE NVL(C.NUMPED, C.NUMPEDENTFUT) = :NUMPED) ' +
    '    AND NVL(PCPEDI.TIPOENTREGA, ''RI'') = ''RI'';' +
    'END;';

constructor TRepoPedidoVA.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

function TRepoPedidoVA.ItensPedido(ANumPed: Int64): TArray<TItemPedidoVA>;
var
  Q: TFDQuery;
  I: Integer;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_ITENS;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I].CodProd := Q.FieldByName('CODPROD').AsLargeInt;
      Result[I].Descricao := Q.FieldByName('DESCRICAO').AsString;
      Result[I].TipoEntrega := Q.FieldByName('TIPOENTREGA').AsString;
      Result[I].CodFilial := Q.FieldByName('CODFILIAL').AsString;
      Result[I].CodFilialRetira := Q.FieldByName('CODFILIALRETIRA').AsString;
      Result[I].DtEntrega := Q.FieldByName('DTENTREGA').AsDateTime;
      Result[I].PVenda := Q.FieldByName('PVENDA').AsFloat;
      Result[I].Qt := Q.FieldByName('QT').AsFloat;
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.FormaPagtoPedido(ANumPed: Int64): TArray<TPrestPedidoVA>;
var
  Q: TFDQuery;
  I: Integer;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_FORMA_PAGTO;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I].CodCob := Q.FieldByName('CODCOB').AsString;
      Result[I].Cobranca := Q.FieldByName('COBRANCA').AsString;
      Result[I].QtParcelas := Q.FieldByName('QTPARCELAS').AsFloat;
      Result[I].DtVenc := Q.FieldByName('DTVENC').AsDateTime;
      Result[I].Valor := Q.FieldByName('VALOR').AsFloat;
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.LerConsumidor(ANumPed, ACodCli: Int64): TDadosConsumidor;
var
  Q: TFDQuery;
begin
  Result := Default(TDadosConsumidor);
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_CONSUMIDOR;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    if not Q.IsEmpty then
    begin
      Result.IdEstrangeiro := Q.FieldByName('IDENTIFICACAO_ESTRANGEIRO').AsString;
    end
    else
    begin
      { Sem PCVENDACONSUM: dados do cliente do pedido (cdsPCPEDC). }
      Q.Close;
      Q.SQL.Text := SQL_CLIENTE_PEDIDO;
      Q.ParamByName('CODCLI').AsLargeInt := ACodCli;
      Q.Open;
      if Q.IsEmpty then
        Exit;
    end;
    Result.Cliente := Q.FieldByName('CLIENTE').AsString;
    Result.EnderEnt := Q.FieldByName('ENDERENT').AsString;
    Result.BairroEnt := Q.FieldByName('BAIRROENT').AsString;
    Result.MunicEnt := Q.FieldByName('MUNICENT').AsString;
    Result.EstEnt := Q.FieldByName('ESTENT').AsString;
    Result.CepEnt := Q.FieldByName('CEPENT').AsString;
    Result.CgcEnt := Q.FieldByName('CGCENT').AsString;
    Result.IeEnt := Q.FieldByName('IEENT').AsString;
  finally
    Q.Free;
  end;
end;

procedure TRepoPedidoVA.GravarConsumidorPedido(Q: TFDQuery; ANumPed: Int64; const ADados: TDadosConsumidor);

  procedure Texto(const AParam, AValor: string);
  begin
    Q.ParamByName(AParam).DataType := ftString;
    if AValor = '' then
      Q.ParamByName(AParam).Clear
    else
      Q.ParamByName(AParam).AsString := AValor;
  end;

var
  Existe: Boolean;
begin
  Q.SQL.Text := SQL_EXISTE_CONSUMIDOR;
  Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
  Q.Open;
  Existe := not Q.IsEmpty;
  Q.Close;
  if Existe then
    Q.SQL.Text := SQL_UPD_CONSUMIDOR
  else
    Q.SQL.Text := SQL_INS_CONSUMIDOR;
  Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
  Texto('CLIENTE', ADados.Cliente);
  Texto('ENDERENT', ADados.EnderEnt);
  Texto('BAIRROENT', ADados.BairroEnt);
  Texto('MUNICENT', ADados.MunicEnt);
  Texto('CEPENT', ADados.CepEnt);
  Texto('IEENT', ADados.IeEnt);
  Texto('ESTENT', ADados.EstEnt);
  Texto('CGCENT', ADados.CgcEnt);
  Texto('IDENTIFICACAO_ESTRANGEIRO', ADados.IdEstrangeiro);
  Q.ExecSQL;
end;

procedure TRepoPedidoVA.GravarConsumidor(ANumPed: Int64; const ADados: TDadosConsumidor);
var
  Q: TFDQuery;
  NumPedTV8: Int64;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    FConexoes.WinThor.StartTransaction;
    try
      GravarConsumidorPedido(Q, ANumPed, ADados);
      Q.SQL.Text := SQL_TV8;
      Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
      Q.Open;
      NumPedTV8 := 0;
      if not Q.IsEmpty then
        NumPedTV8 := Q.FieldByName('NUMPED').AsLargeInt;
      Q.Close;
      if NumPedTV8 > 0 then
        GravarConsumidorPedido(Q, NumPedTV8, ADados);
      FConexoes.WinThor.Commit;
    except
      FConexoes.WinThor.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.ValorObrigaCpfCnpj: Currency;
var
  Q: TFDQuery;
begin
  Result := 0;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT SOLICITACPFCNPJECF, VALOROBRIGDIGCPFCNPJ FROM PARAMETRO';
    Q.Open;
    if UpperCase(Trim(Q.FieldByName('SOLICITACPFCNPJECF').AsString)) = 'S' then
      Result := Q.FieldByName('VALOROBRIGDIGCPFCNPJ').AsCurrency;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.BuscarPedidoReimpressao(ANumPed: Int64; out APedido: TPedidoReimpressao): Boolean;
var
  Q: TFDQuery;
begin
  APedido := Default(TPedidoReimpressao);
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_PEDIDO_REIMPRESSAO;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Result := not Q.IsEmpty;
    if Result then
    begin
      APedido.Posicao := Trim(Q.FieldByName('POSICAO').AsString);
      APedido.CondVenda := Q.FieldByName('CONDVENDA').AsInteger;
      APedido.VendaAssistida := Q.FieldByName('VENDAASSISTIDA').AsString;
      APedido.VlTotal := Q.FieldByName('VLTOTAL').AsCurrency;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.ItensRIaConferir(ANumPed: Int64): TArray<TItemRI>;
var
  Q: TFDQuery;
  I: Integer;
  Compl: string;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_ITENS_RI;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I].NumSeq := Q.FieldByName('NUMSEQ').AsInteger;
      Result[I].CodAuxiliar := Trim(Q.FieldByName('CODAUXILIAR').AsString);
      Result[I].CodProd := Q.FieldByName('CODPROD').AsLargeInt;
      { No 2030 a descrição do cdsValidar é DESCRICAO + COMPLEMENTO. }
      Compl := Trim(Q.FieldByName('COMPLEMENTO').AsString);
      Result[I].Descricao := Trim(Q.FieldByName('DESCRICAO').AsString);
      if Compl <> '' then
        Result[I].Descricao := Result[I].Descricao + ' ' + Compl;
      Result[I].PVenda := Q.FieldByName('PVENDA').AsFloat;
      Result[I].Qt := Q.FieldByName('QT').AsFloat;
      Result[I].QtValida := 0;
      Result[I].Embalagem := Trim(Q.FieldByName('EMBALAGEM').AsString);
      Result[I].Unidade := Trim(Q.FieldByName('UNIDADE').AsString);
      Result[I].CodFormula := Trim(Q.FieldByName('CODFORMULA').AsString);
      Result[I].CodBase := Trim(Q.FieldByName('CODBASE').AsString);
      Result[I].VolumeDesejado := Q.FieldByName('VOLUMEDESEJADO').AsFloat;
      Result[I].SiglaQualidade := Trim(Q.FieldByName('SIGLAQUALIDADE').AsString);
      Result[I].Alternativo := Trim(Q.FieldByName('ALTERNATIVO').AsString);
      Result[I].Marca := Trim(Q.FieldByName('MARCA').AsString);
      Result[I].ItemCesta := 'N';
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.TemItemRI(ANumPed: Int64): Boolean;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_TEM_ITEM_RI;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Result := Q.FieldByName('CONTADOR').AsInteger > 0;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.TemProdutoComLote(ANumPed: Int64): Boolean;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_TEM_PRODUTO_LOTE;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Result := Q.FieldByName('CONTADOR').AsInteger > 0;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.ProdutosComLote(ANumPed: Int64; const ACodFilial: string): TArray<TProdutoComLote>;
var
  Q: TFDQuery;
  I: Integer;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_PRODUTOS_COM_LOTE;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.ParamByName('CODFILIAL').AsString := ACodFilial;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I].NumSeq := Q.FieldByName('NUMSEQ').AsInteger;
      Result[I].CodProd := Q.FieldByName('CODPROD').AsLargeInt;
      Result[I].Qt := Q.FieldByName('QT').AsFloat;
      Result[I].CodFilialRetira := Trim(Q.FieldByName('CODFILIALRETIRA').AsString);
      Result[I].Descricao := Trim(Q.FieldByName('DESCRICAO').AsString);
      Result[I].Embalagem := Trim(Q.FieldByName('EMBALAGEM').AsString);
      Result[I].Unidade := Trim(Q.FieldByName('UNIDADE').AsString);
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.LotesDoProduto(const ACodFilial: string; ACodProd: Int64): TArray<TLoteProduto>;
var
  Q: TFDQuery;
  I: Integer;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_LOTES_PRODUTO;
    Q.ParamByName('CODFILIAL').AsString := ACodFilial;
    Q.ParamByName('CODPROD').AsLargeInt := ACodProd;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I].CodFilial := Trim(Q.FieldByName('CODFILIAL').AsString);
      Result[I].CodProd := Q.FieldByName('CODPROD').AsLargeInt;
      Result[I].Qt := Q.FieldByName('QT').AsFloat;
      Result[I].DtValidade := Q.FieldByName('DTVALIDADE').AsDateTime;
      Result[I].DataFabricacao := Q.FieldByName('DATAFABRICACAO').AsDateTime;
      Result[I].NumLote := Trim(Q.FieldByName('NUMLOTE').AsString);
      Result[I].NumLoteFab := Trim(Q.FieldByName('NUMLOTEFAB').AsString);
      Result[I].NumLoteFornec := Trim(Q.FieldByName('NUMLOTEFORNEC').AsString);
      Result[I].Fabricante := Trim(Q.FieldByName('FABRICANTE').AsString);
      Result[I].CodBarra := Trim(Q.FieldByName('CODBARRA').AsString);
      Result[I].CodAgregacao := Trim(Q.FieldByName('CODAGREGACAO').AsString);
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.QtEstoqueLotes(const ACodFilial: string; ACodProd: Int64): Double;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_TOTAL_LOTES_PROD;
    Q.ParamByName('CODFILIAL').AsString := ACodFilial;
    Q.ParamByName('CODPROD').AsLargeInt := ACodProd;
    Q.Open;
    Result := Q.FieldByName('QT').AsFloat;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.LotesInformados(ANumPed: Int64): TArray<TLoteSelecionado>;
var
  Q: TFDQuery;
  I: Integer;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_LOTES_INFORMADOS;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I].NumSeq := Q.FieldByName('NUMSEQ').AsInteger;
      Result[I].CodFilial := Trim(Q.FieldByName('CODFILIAL').AsString);
      Result[I].CodProd := Q.FieldByName('CODPROD').AsLargeInt;
      Result[I].Qt := Q.FieldByName('QT').AsFloat;
      Result[I].QtPedido := Q.FieldByName('QTPEDIDO').AsFloat;
      Result[I].DtValidade := Q.FieldByName('DTVALIDADE').AsDateTime;
      Result[I].NumLote := Trim(Q.FieldByName('NUMLOTE').AsString);
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.ProdutosSemLote(ANumPed: Int64): TArray<string>;
var
  Q: TFDQuery;
  I: Integer;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_PRODUTOS_SEM_LOTE;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I] := Trim(Q.FieldByName('PRODUTO').AsString);
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoPedidoVA.VincularLote(ANumPed: Int64; ANumSeq: Integer; ACodProd: Int64;
  const ANumLote, ACodAgregacao, ACodBarra: string; AQtPedido: Double);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    FConexoes.WinThor.StartTransaction;
    try
      Q.SQL.Text := SQL_VINCULAR_LOTE;
      Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
      Q.ParamByName('CODPROD').AsLargeInt := ACodProd;
      Q.ParamByName('NUMSEQ').AsInteger := ANumSeq;
      Q.ParamByName('NUMLOTE').AsString := ANumLote;
      Q.ParamByName('CODAGREGACAO').DataType := ftString;
      if ACodAgregacao = '' then
        Q.ParamByName('CODAGREGACAO').Clear
      else
        Q.ParamByName('CODAGREGACAO').AsString := ACodAgregacao;
      Q.ExecSQL;

      Q.SQL.Text := SQL_RESERVAR_LOTE;
      Q.ParamByName('QT').AsFloat := AQtPedido;
      Q.ParamByName('CODPROD').AsLargeInt := ACodProd;
      Q.ParamByName('NUMLOTE').AsString := ANumLote;
      Q.ParamByName('CODBARRA').AsString := ACodBarra;
      Q.ExecSQL;
      FConexoes.WinThor.Commit;
    except
      FConexoes.WinThor.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoPedidoVA.DesvincularLote(ANumPed: Int64; ANumSeq: Integer; ACodProd: Int64;
  const ANumLote, ACodBarra: string; AQtPedido: Double);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    FConexoes.WinThor.StartTransaction;
    try
      Q.SQL.Text := SQL_DESVINCULAR_LOTE;
      Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
      Q.ParamByName('CODPROD').AsLargeInt := ACodProd;
      Q.ParamByName('NUMSEQ').AsInteger := ANumSeq;
      Q.ExecSQL;

      Q.SQL.Text := SQL_LIBERAR_LOTE;
      Q.ParamByName('QT').AsFloat := AQtPedido;
      Q.ParamByName('CODPROD').AsLargeInt := ACodProd;
      Q.ParamByName('NUMLOTE').AsString := ANumLote;
      Q.ParamByName('CODBARRA').AsString := ACodBarra;
      Q.ExecSQL;
      FConexoes.WinThor.Commit;
    except
      FConexoes.WinThor.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoPedidoVA.CancelarLotesPedido(ANumPed: Int64);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    FConexoes.WinThor.StartTransaction;
    try
      Q.SQL.Text := SQL_CANCELAR_LOTES;
      Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
      Q.ExecSQL;
      FConexoes.WinThor.Commit;
    except
      FConexoes.WinThor.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

end.
