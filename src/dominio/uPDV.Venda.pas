unit uPDV.Venda;

{ Venda de balcão/autosserviço: tipos usados da tela de venda até a gravação no Firebird local e o
  envio ao WinThor. Sem dependência de banco ou de tela.

  Os campos seguem as colunas que o 2030 grava em SAIDAI/NFSAID/CRECEBER (ver docs/VENDA-BALCAO.md). }

interface

uses
  System.SysUtils, System.Math;

type
  { Produto como a tela de venda encontra no banco local (EMBALAGEM + PRODUTO + ESTOQUE + TABPR + TRIBUTACAO). }
  TProdutoVenda = record
    CodProd: Integer;
    Descricao: string;
    CodBarra: string;
    CodBarraNum: Double;     // EMBALAGEM.CODBARRA (DOUBLE PRECISION), gravado em SAIDAI.CODBARRA
    Embalagem: string;
    Unidade: string;
    QtUnit: Double;          // EMBALAGEM.QTUNIT -> SAIDAI.QTUNITEMB
    PTabela: Currency;       // EMBALAGEM.PVENDA (preço de tabela, sem oferta)
    PVenda: Currency;        // preço já considerando oferta vigente
    EmOferta: Boolean;
    AceitaFracao: Boolean;
    ProibidaVenda: Boolean;
    { Custos (ESTOQUE da filial). }
    CustoCont: Double;
    CustoReal: Double;
    CustoFin: Double;
    CustoRep: Double;
    CustoUltEnt: Double;
    { Tributação (TABPR.CODST -> TRIBUTACAO). }
    CodSt: Integer;
    SitTribut: string;
    PerIcm: Double;          // alíquota de ICMS do item (0 quando ST/isento)
    PerBaseRed: Double;
    CodFiscal: Integer;      // CFOP do item (TRIBUTACAO.CODFISCALEST)
    CodIcmTab: Double;
    PercTributos: Double;    // carga tributária aproximada (Lei 12.741)
    CodEcf: string;
    Iva: Double;
    AliqIcms1: Double;
    AliqIcms2: Double;
    Pauta: Double;
    PercBaseRedSt: Double;
    PerDescCusto: Double;
    { Produto. }
    Peso: Double;
    Volume: Double;
    Ncm: string;
    CodCest: string;
    PerPis: Double;
    PerCofins: Double;
    CodSitTribPisCofins: Integer;
    PerCom: Double;
  end;

  TItemVenda = record
    Produto: TProdutoVenda;
    Qtde: Double;
    Total: Currency;
    { Rateio de rodapé (prc_RateioDescontoAcrescimo do 2030), preenchido no fechamento. }
    VlDescRodape: Currency;
    VlFrete: Currency;
    VlOutras: Currency;
    { Valores fiscais do item, calculados como o 2030 grava em SAIDAI. }
    function BaseIcms: Currency;
    function VlIcms: Currency;
    function VlTributos: Currency;
    function BasePisCofins: Currency;
  end;
  TItensVenda = TArray<TItemVenda>;

  TPagamentoVenda = record
    CodCob: string;
    Descricao: string;
    CodCobSefaz: string;
    Valor: Currency;         // valor aplicado à venda (CRECEBER.VALOR)
    ValorEntregue: Currency; // valor informado pelo operador (CRECEBER.VLAUX)
    Troco: Currency;
    { Payment Hub / PIX (CRECEBER.NSUPAGDIGITAL / NUMTRANSPAGDIGITAL). }
    CarteiraDigital: Boolean;
    NsuPagDigital: string;
    NumTransPagDigital: string;
    ProcessadorTransPagDigital: string;
    NomeCarteiraDigital: string;
    { TEF do cartão (2030: CRECEBER.NSUTEF / CODAUTORIZACAOTEF). Vazio = TEF N, como o dinheiro. }
    Tef: string;
    PosTef: string;
    NsuTef: string;
    CodAutorizacaoTef: string;
    TipoOperacaoTef: string;
    CodBandeiraTef: string;
    QtParcelas: Integer;
    ParcelamentoTef: string;
    PrestTef: Integer;
    NsuHost: string;
    SerialPos: string;
  end;
  TPagamentosVenda = TArray<TPagamentoVenda>;

  { Dados do consumidor final informados com B no fechamento (PCVENDACONSUM local entra com a NFC-e). }
  TConsumidorBalcao = record
    Informado: Boolean;
    Cliente: string;
    CgcEnt: string;
    EnderecoEnt: string;
    BairroEnt: string;
    MunicipioEnt: string;
    EstEnt: string;
    IeEnt: string;
    IdEstrangeiro: string;
  end;

  TVendaBalcao = record
    CodCli: Integer;
    CodVend: Integer;
    CodSup: Integer;
    CodPlPag: Integer;
    CodCob: string;
    NumRegiao: Integer;
    Itens: TItensVenda;
    Pagamentos: TPagamentosVenda;
    HoraInicio: TDateTime;
    { Rodapé do fechamento (frm00300): D desconto, F frete, E despesas adicionais. }
    VlDesconto: Currency;
    PerDesc: Double;
    VlFrete: Currency;
    VlDespesas: Currency;
    CodFuncLibDesc: Integer; // matrícula do supervisor que liberou o desconto (0 = sem)
    Obs: string;             // NFSAID.OBS (até 40 na gravação; tela aceita 75)
    Consumidor: TConsumidorBalcao;
    function SubtotalItens: Currency;
    function Total: Currency;
    function TotalPago: Currency;
    { Espelha prc_RateioDescontoAcrescimo: distribui desconto/frete/despesas nos itens; o último leva o centavo. }
    procedure RatearRodape;
  end;

  { Retorno da emissão NFC-e (ACBr) no fechamento. }
  TResultadoNFCe = record
    TentouEmitir: Boolean;
    Autorizada: Boolean;
    Contingencia: Boolean;
    Chave: string;
    Protocolo: string;
    QRCode: string;
    Situacao: string;       // NFSAID.SITUACAONFCE
    TipoEmissao: string;    // '1' normal, '9' contingência off-line, etc.
    XmlPath: string;
    Mensagem: string;
  end;

  TResultadoVendaBalcao = record
    NumNota: Integer;
    Troco: Currency;
    EnviadaWinThor: Boolean;
    NumTransVenda: Int64;
    NumPed: Int64;
    MensagemEnvio: string;
    NFCe: TResultadoNFCe;
  end;

  { Resultado do envio de uma nota local ao WinThor (prc_GRAVAONLINE / ValidaNFnoOracle do 2030). }
  TEnvioNota = record
    NumNota: Integer;
    NumTransVenda: Int64;
    NumPed: Int64;
    JaExistia: Boolean;
  end;

  TResumoValidaNotas = record
    Verificadas: Integer;
    Enviadas: Integer;
    JaExistiam: Integer;
    Erros: Integer;
    Mensagens: string;
  end;

const
  { Valores fixos que o 2030 grava na venda de balcão com NFC-e (conferidos numa venda real, NUMNOTA 128556). }
  ESPECIE_NF = 'NF';
  CODFISCAL_VENDA_CONSUMIDOR = 512;   // NFSAID.CODFISCAL / PCNFSAID.CODFISCAL e CODDOC
  CONDVENDA_BALCAO = 1;
  SERIEECF_NFCE = 'X';
  POSICAO_LIBERADA = 'L';
  NUMSERIEEQUIP_NOTAFISCAL = 'NotaFiscal';
  DOCEMISSAO_NFCE = 'CE';

function ArredondaValor(const AValor: Double): Currency;

implementation

function ArredondaValor(const AValor: Double): Currency;
begin
  Result := SimpleRoundTo(AValor, -2);
end;

{ TItemVenda }

function TItemVenda.BaseIcms: Currency;
begin
  if Produto.PerIcm <= 0 then
    Exit(0);
  Result := ArredondaValor(Total * (1 - Produto.PerBaseRed / 100));
end;

function TItemVenda.VlIcms: Currency;
begin
  Result := SimpleRoundTo(BaseIcms * Produto.PerIcm / 100, -4);
end;

function TItemVenda.VlTributos: Currency;
begin
  Result := SimpleRoundTo(Total * Produto.PercTributos / 100, -4);
end;

function TItemVenda.BasePisCofins: Currency;
begin
  { O 2030 grava a base de PIS/COFINS sem o ICMS (ex.: 27,99 - 5,3181 = 22,6719). }
  Result := SimpleRoundTo(Total - VlIcms, -4);
end;

{ TVendaBalcao }

function TVendaBalcao.SubtotalItens: Currency;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(Itens) do
    Result := Result + Itens[I].Total;
end;

function TVendaBalcao.Total: Currency;
begin
  { edVLTOTALPAGAR do 2030: itens + frete + despesas − desconto. }
  Result := SubtotalItens + VlFrete + VlDespesas - VlDesconto;
  if Result < 0 then
    Result := 0;
end;

function TVendaBalcao.TotalPago: Currency;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(Pagamentos) do
    Result := Result + Pagamentos[I].Valor;
end;

procedure TVendaBalcao.RatearRodape;
var
  I, Ult: Integer;
  Base, AcDesc, AcFrete, AcOutras, Parte: Currency;
begin
  Ult := High(Itens);
  for I := 0 to Ult do
  begin
    Itens[I].VlDescRodape := 0;
    Itens[I].VlFrete := 0;
    Itens[I].VlOutras := 0;
  end;
  if Ult < 0 then
    Exit;
  Base := SubtotalItens;
  if Base <= 0 then
  begin
    { Sem base: joga tudo no primeiro item. }
    Itens[0].VlDescRodape := VlDesconto;
    Itens[0].VlFrete := VlFrete;
    Itens[0].VlOutras := VlDespesas;
    Exit;
  end;
  AcDesc := 0;
  AcFrete := 0;
  AcOutras := 0;
  for I := 0 to Ult - 1 do
  begin
    Parte := Itens[I].Total / Base;
    Itens[I].VlDescRodape := ArredondaValor(VlDesconto * Parte);
    Itens[I].VlFrete := ArredondaValor(VlFrete * Parte);
    Itens[I].VlOutras := ArredondaValor(VlDespesas * Parte);
    AcDesc := AcDesc + Itens[I].VlDescRodape;
    AcFrete := AcFrete + Itens[I].VlFrete;
    AcOutras := AcOutras + Itens[I].VlOutras;
  end;
  Itens[Ult].VlDescRodape := VlDesconto - AcDesc;
  Itens[Ult].VlFrete := VlFrete - AcFrete;
  Itens[Ult].VlOutras := VlDespesas - AcOutras;
end;

end.
