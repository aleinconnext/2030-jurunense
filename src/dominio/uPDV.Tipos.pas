unit uPDV.Tipos;

{ Tipos de domínio do PDV. Sem dependência de banco ou de tela. }

interface

uses
  System.SysUtils;

type
  EPDVErro = class(Exception);
  EPedidoEmUso = class(EPDVErro);
  EFaturamentoVA = class(EPDVErro);

  { Subconjunto de PARAMETRO (Firebird local) usado pelos dois fluxos.
    A tabela tem 407 colunas; só entram aqui as que o PDV reduzido usa. }
  TParametrosPDV = record
    CodFilial: string;
    NumCx: Integer;
    NumCxFiscal: Integer;
    Serie: string;
    Estado: string;
    Empresa: string;
    CpfCnpj: string;
    IE: string;
    ControlarAberturaCx: Boolean;
    ConsumidorFinal: Integer;
    CodVendedor: Integer;
    TipoDeTef: string;
    AmbienteNFCe: string;
    TipoImpNFCe: string;
    UsaVendaAssistida: Boolean;
    ValidarRI: Boolean;
    PainelTouch: Boolean;
    CodContCli: Integer;  // PARAMETRO.CODCONTCLI -> NFSAID.CODCONT / NFBASE.CODCONT (101 na venda conferida)
    CancelarItem: string; // PARAMETRO.CANCELARITEM: 'S' libera sem senha; 'N' pede frm00900 ('Cancelar item')
    CancelarVenda: string; // PARAMETRO.CANCELARVENDA: 'S' libera sem senha; 'N' pede frm00900 ('Cancelar venda')
    UltimoCupomTV8: string; // PARAMETRO.ULTIMOCUPOMTV8: 'S' bloqueia cancelar venda (devolução do TV8)
    { Dados do emitente (PARAMETRO) usados na montagem da NFC-e. }
    CodIbgeCidade: Integer;
    Endereco: string;
    Numero: string;
    Bairro: string;
    Cidade: string;
    Cep: string;
    Telefone: string;
    Regime: string; // 'N' = regime normal, etc.
    { Payment Hub (rotina 535 / PCFILIAL → PARAMETRO). Ver docs/PIX-PAYMENT-HUB.md. }
    UtilizaPaymentHub: Boolean;
    HubBaseUrl: string;
    HubUserName: string;
    HubPassword: string;
    HubClientId: string;
    HubClientSecret: string;
    HubToken: string;
    HubApi: string;
    VinculaPagtoNFe: Boolean;
    { Certificado A1 + CSC da rotina 535 (PCFILIAL → PARAMETRO). Ver docs/PIX-PAYMENT-HUB.md. }
    CertificadoA1: TBytes;
    SenhaCertificado: string;
    IdTokenCertificadoA1: string;
    TokenCertificadoA1: string;
    VersaoLayoutNFCe: string;
    VersaoQRCode: string;
    function Certificado535Pronto: Boolean;
  end;

  TOperador = record
    CodFunc: Integer;
    Nome: string;
    Usuario: string;
    CodVend: Integer;
    CodSup: Integer;
    CodSetor: Integer;
  end;

  { Estado da sessão do caixa, passado entre as telas. }
  TContextoPDV = record
    Parametros: TParametrosPDV;
    Operador: TOperador;
  end;

  { Resumo de um pedido TV7 (CONDVENDA = 7) aguardando o caixa. }
  { Linha da grade de pedidos da venda assistida (mesmas colunas do dbGridPedido do 2030). }
  TPedidoVAResumo = record
    NumPed: Int64;
    Data: TDateTime;
    CodCli: Int64;
    Cliente: string;
    NumPedCli: string;
    VlAtend: Currency;
    VlTotal: Currency;
    VlFrete: Currency;
    VlOutrasDesp: Currency;
    Posicao: string;
    CondVenda: Integer;
    EnderEnt: string;
    NumeroEnt: string;
    BairroEnt: string;
    MunicEnt: string;
    CepEnt: string;
    ComplementoEnt: string;
    TipoFJ: string;
    CodUsur: Integer;
    Vendedor: string;
    CodPlPag: Integer;
    PlPag: string;
    CodCob: string;
    Cobranca: string;
  end;

  { Filtros da tela (Nr. Pedido, Cliente e Período do fVendaAssistida). Zero = sem filtro. }
  TFiltroPedidosVA = record
    NumPed: Int64;
    CodCli: Int64;
    DataIni: TDate;
    DataFim: TDate;
  end;
  TPedidosVAResumo = TArray<TPedidoVAResumo>;

  { Pedido TV7 travado para faturamento. }
  TPedidoVA = record
    NumPed: Int64;
    Posicao: string;
    NumCar: Int64;
    CondVenda: Integer;
    CodFilial: string;
    CodCli: Int64;
    CodCob: string;
    VlTotal: Currency;
    TotPeso: Double;
    TotVolume: Double;
    QtItens: Integer;
    QtItensRI: Integer;
    function SomenteRI: Boolean;
    function TemRI: Boolean;
  end;

  { Dados que o caixa informa para faturar a venda assistida. }
  TDadosFaturamentoVA = record
    NumPed: Int64;
    CodFuncOperador: Integer;
    NomeGuerraOperador: string; // PCEMPR.NOME_GUERRA, usado como pvc2emitente
    NumCheckout: Integer;       // PARAMETRO.NUMCX
    NumCaixaFiscal: Integer;    // PARAMETRO.NUMCXFISCAL
    CodCob: string;             // cobrança escolhida no pagamento
    NumCupom: Int64;            // número da NFC-e emitida pelo PDV para a parte RI
  end;

  TResultadoFaturamentoVA = record
    Sucesso: Boolean;
    NumCar: Int64;
    NumCarRI: Int64;
    NumPedTV8: Int64;
    NumTransVendaTV8: Int64;
    Mensagem: string;
  end;

const
  CONDVENDA_VENDA_ASSISTIDA = 7;
  CONDVENDA_TV8 = 8;
  DESTINO_CARGA_2030 = 'VENDA CHECK OUT 2030';
  { pnNUMPEDECF: -1 = venda do 2030 com RI e outros tipos de entrega;
                 -2 = venda do 2030 só com RI (o Oracle ajusta DUPLIC = NUMCUPOM).
    Fonte: comentários de FATURAMENTO_VA (linhas 2765 e 27495 do fonte exportado). }
  NUMPEDECF_2030_COM_OUTROS = -1;
  NUMPEDECF_2030_SO_RI = -2;
  { pnNUMSERIEECF para NFC-e (FATURAMENTO_VA, linha ~27540). }
  NUMSERIEECF_NFCE = 'NotaFiscal';

implementation

function TPedidoVA.SomenteRI: Boolean;
begin
  Result := (QtItens > 0) and (QtItensRI = QtItens);
end;

function TPedidoVA.TemRI: Boolean;
begin
  Result := QtItensRI > 0;
end;

function TParametrosPDV.Certificado535Pronto: Boolean;
begin
  { Mesmos campos obrigatórios da rotina 535: A1 + senha + IdToken + Token (CSC). }
  Result := (Length(CertificadoA1) > 0) and
    (Trim(SenhaCertificado) <> '') and
    (Trim(IdTokenCertificadoA1) <> '') and
    (Trim(TokenCertificadoA1) <> '');
end;

end.
