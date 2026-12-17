unit uPDV.UI.Principal;

{ Tela principal do caixa. O .dfm é o frm00001 (Unt00001) do 2030 convertido para VCL padrão:
  mesmos componentes, posições, tamanhos, Anchors, fontes, legendas e o menu do botão direito
  (poupMainMenu). Fundo clHotLight trocado pelo azul Jurunense e logo da Jurunense no lugar do logo
  do fornecedor. Ver docs/REGRAS-UI.md.

  Dados da venda vêm do banco local (Firebird), como no 2030: produto por código de barras (ou código),
  plano de pagamento, cliente, vendedor e cobrança. Funciona sem o WinThor.
  Venda de balcão: os itens ficam em memória até o fechamento (S / botão Salvar), que abre a tela de
  fechamento (frm00300). Lá a venda é gravada no Firebird (NFSAID, SAIDAI, NFBASE, CRECEBER) e, com o
  WinThor no ar, enviada ao Oracle como o prc_GRAVAONLINE do 2030. W valida (reenvia) as notas do dia
  que ficaram sem envio, como o ValidaNFnoOracle. NFC-e ainda não é emitida. Ver docs/VENDA-BALCAO.md.
  P abre o Localizar Produto (frm00102), C a pesquisa de preço (frm00100) e F7 os Produtos Confirmados
  (frmItemPedido). J abre a Sangria (frmSangria), O o Suprimento (frmSuprimento) e T suspende o caixa
  (frm00800); ver docs/OPERACAO-CAIXA.md.
  Menu: "Consultar Pedido de Venda Assistida" (Ctrl+E), "Localizar > Produto", "Fechar Venda", "Cancelar Venda", "Cancelar
  Último Item", "Atualizar Dados" (F5), "Valida Notas no Oracle", "Reconectar" e "Utilitário > NFC-e > Ativar
  carga completa". Os demais ficam desabilitados até a etapa correspondente.
  F5 (AtualizarDados1Click -> TempoArquivosTimer do 2030): com o WinThor no ar, exporta o caixa (sangria/
  suprimento, PCDETALHECUPOM, PCMEIOSPAGTO) e, sem venda aberta, abre a Importação de Dados (frm20001) se
  houver carga pendente no PCCAIXA. Ver docs/IMPORTACAO-F5.md. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.ComCtrls, Vcl.Menus,
  System.Generics.Collections,
  uPDV.Tipos, uPDV.Venda, uPDV.Config, uPDV.Conexoes, uPDV.Repo.Cadastros, uPDV.Repo.Caixa, uPDV.Servico.VendaBalcao,
  uPDV.Repo.Produtos, uPDV.UI.Tema, uPDV.UI.VendaAssistida, uPDV.UI.Fechamento, uPDV.UI.LocalizarProduto,
  uPDV.UI.PesquisaPreco, uPDV.UI.ProdutosConfirmados, uPDV.UI.ValorCaixa, uPDV.UI.Sangria, uPDV.UI.Suprimento,
  uPDV.UI.CaixaSuspenso, uPDV.Servico.Login, uPDV.Repo.Importacao, uPDV.Repo.Exportacao, uPDV.UI.Importacao,
  uPDV.Repo.PedidoVA, uPDV.UI.ReimpressaoVA, uPDV.UI.Autorizacao, uPDV.UI.EscolherCarga,
  uPDV.UI.ConfigNFCe, uPDV.UI.ControleNFCe, uPDV.UI.Parametros, uPDV.UI.RelatorioVendas,
  Vcl.Imaging.pngimage;

type
  TFrmPrincipal = class(TForm)
    Label3: TLabel;
    SpeedButton19: TSpeedButton;
    SpeedButton20: TSpeedButton;
    Label2: TLabel;
    spbOrca: TSpeedButton;
    lblValida2: TLabel;
    lblValidaNF: TLabel;
    sbAbrirVenda: TSpeedButton;
    Shape4: TShape;
    Shape1: TShape;
    Shape2: TShape;
    lblQTDE: TLabel;
    Shape3: TShape;
    dbtRCA: TLabel;
    Shape5: TShape;
    DBEdit2: TLabel;
    Shape6: TShape;
    Shape7: TShape;
    Shape8: TShape;
    DBText1: TLabel;
    Shape10: TShape;
    lblTaxa: TLabel;
    Label4: TLabel;
    Label7: TLabel;
    Shape13: TShape;
    lblproduto: TLabel;
    lblembalagem: TLabel;
    lblpreco: TLabel;
    lblRca: TLabel;
    Label13: TLabel;
    Label37: TLabel;
    Label1: TLabel;
    lblcodcob: TLabel;
    Label14: TLabel;
    lblNomeEmpresa: TLabel;
    BtnMinimizar: TSpeedButton;
    btnFechar: TSpeedButton;
    Label38: TLabel;
    Label6: TLabel;
    lblProfissional: TLabel;
    shpProfissional: TShape;
    dbtProfissional: TLabel;
    btnMaximizar: TSpeedButton;
    Shape9: TShape;
    imgFOTO: TImage;
    Image1: TImage;
    Panel2: TPanel;
    fcStatusBar1: TStatusBar;
    Panel3: TPanel;
    sbSTATUS_CONNECT: TImage;
    Panel6: TPanel;
    RxRichEdit1: TRichEdit;
    edCODBARRA: TEdit;
    cmbSelecionaTipoImp: TComboBox;
    pgbValidaNotaOracle: TProgressBar;
    dbDescProduto: TEdit;
    dbpvenda: TEdit;
    edVLDISP: TEdit;
    dbRca: TEdit;
    DBEdit5: TEdit;
    DBLookupComboBox1: TComboBox;
    btnPlanoPagtoVariavel: TButton;
    DBEdit3: TEdit;
    DBEdit1: TEdit;
    DBEdit4: TEdit;
    dbprofissional: TEdit;
    DBCODUSUR2: TEdit;
    dbembalagem: TEdit;
    pnCarregar: TPanel;
    Shape11: TShape;
    Label20: TLabel;
    Label39: TLabel;
    Animate1: TAnimate;
    PopupMenuFiscal: TPopupMenu;
    menu1: TMenuItem;
    LX1: TMenuItem;
    LMF2: TMenuItem;
    LMFC2: TMenuItem;
    ImpressoporData1: TMenuItem;
    ImpressoporReduo1: TMenuItem;
    N23: TMenuItem;
    ArqEspelhoporData1: TMenuItem;
    ArqEspelhoporReduo1: TMenuItem;
    N24: TMenuItem;
    LMFS2: TMenuItem;
    ImpressoporData2: TMenuItem;
    ImpressoporReduo2: TMenuItem;
    N25: TMenuItem;
    ArqEspelhoporData2: TMenuItem;
    ArqEspelhoporReduo2: TMenuItem;
    ArqMFD2: TMenuItem;
    PorData1: TMenuItem;
    PorCOO2: TMenuItem;
    ArqMF2: TMenuItem;
    MovimentoporECF2: TMenuItem;
    IdentificaodoPAFECF2: TMenuItem;
    VendasdoPerodo2: TMenuItem;
    Convenio57952: TMenuItem;
    N26: TMenuItem;
    AtoCotepeICMS09081: TMenuItem;
    abIndiceTcnicoProduo2: TMenuItem;
    ParmetrosdeConfigurao2: TMenuItem;
    ArqAC17041: TMenuItem;
    ArqPorDataAtoCotepe17041: TMenuItem;
    ArqPorCOOAtoCotepe17041: TMenuItem;
    poupMainMenu: TPopupMenu;
    ransaes2: TMenuItem;
    AbrirCupom2: TMenuItem;
    AtualizarDados2: TMenuItem;
    Localizar1: TMenuItem;
    Cliente1: TMenuItem;
    Produto1: TMenuItem;
    CancelarCupom2: TMenuItem;
    CancelarltimoItem2: TMenuItem;
    FecharVenda2: TMenuItem;
    ProdutosConfirmados2: TMenuItem;
    ReabrirNota2: TMenuItem;
    CancelarCNFemAberto2: TMenuItem;
    RegistrarNotaSrieD2: TMenuItem;
    N18: TMenuItem;
    ControleNFCe2: TMenuItem;
    N28: TMenuItem;
    ConsultarOramento2: TMenuItem;
    ConsultaPedidos2: TMenuItem;
    ConsultarPedidoTV1: TMenuItem;
    N29: TMenuItem;
    VendaAssistida2: TMenuItem;
    ReimpressodaVendaAssistida2: TMenuItem;
    N30: TMenuItem;
    QuitarTtulosdeCliente2: TMenuItem;
    N31: TMenuItem;
    ReconectarnoOracle2: TMenuItem;
    N32: TMenuItem;
    Aliquotas2: TMenuItem;
    ConsultaCheque2: TMenuItem;
    N33: TMenuItem;
    AbrirGaveta2: TMenuItem;
    Suspender2: TMenuItem;
    Rotinas2: TMenuItem;
    AbrireFecharCaixaParametros2: TMenuItem;
    N34: TMenuItem;
    InciodoDia2: TMenuItem;
    N35: TMenuItem;
    CadastrodeMoedadoECF2: TMenuItem;
    CadastrarndiceparaFormasdePagtodoECF2: TMenuItem;
    N36: TMenuItem;
    GerarArquivodeVendas2: TMenuItem;
    N37: TMenuItem;
    ransferirarquivoparasintegra2: TMenuItem;
    GerarRelatorioTipoMestre: TMenuItem;
    GerarporArquivoMFD1: TMenuItem;
    RetransferirReduoZ2: TMenuItem;
    N38: TMenuItem;
    Sangria2: TMenuItem;
    Suprimento2: TMenuItem;
    N39: TMenuItem;
    OperacoesDedicado2: TMenuItem;
    AdministrativoADM2: TMenuItem;
    CancelarCupomTefCNC2: TMenuItem;
    ConsultaSerasaSitef2: TMenuItem;
    ConsultaChequeCHQ2: TMenuItem;
    N40: TMenuItem;
    Fininvest2: TMenuItem;
    OperaesTEFDiscado2: TMenuItem;
    N41: TMenuItem;
    EmitirCheque2: TMenuItem;
    N42: TMenuItem;
    ValidaNotasnoOracle2: TMenuItem;
    N43: TMenuItem;
    AcionarRotinaPCSIS1452NotaFiscalEletrnica2: TMenuItem;
    AcionarRotinaPCSIS1: TMenuItem;
    Relatorio2: TMenuItem;
    FechamentodeCaixa2: TMenuItem;
    N44: TMenuItem;
    FimdoDia1: TMenuItem;
    N45: TMenuItem;
    GerarNotaFiscalPaulista2: TMenuItem;
    EspelhoMFD2: TMenuItem;
    PorData2: TMenuItem;
    PorCOO3: TMenuItem;
    DAVEMITIDOS2: TMenuItem;
    Relatrio2: TMenuItem;
    Arquivo2: TMenuItem;
    MeiosdePagto2: TMenuItem;
    Estoque2: TMenuItem;
    EstoqueTotal2: TMenuItem;
    EstoqueParcial2: TMenuItem;
    ArquivoMagnticoProdutosServios2: TMenuItem;
    Vendas1: TMenuItem;
    MenuFiscal2: TMenuItem;
    LeituraX2: TMenuItem;
    LMF3: TMenuItem;
    LMFS3: TMenuItem;
    PorData7: TMenuItem;
    PorReduo3: TMenuItem;
    N46: TMenuItem;
    GeraodeArquivo3: TMenuItem;
    EspelhoporReduo3: TMenuItem;
    LMFC3: TMenuItem;
    PorData8: TMenuItem;
    PorRedues2: TMenuItem;
    N47: TMenuItem;
    GeraodeArquivo4: TMenuItem;
    EspelhoporReduo4: TMenuItem;
    ArqMFD3: TMenuItem;
    PorData9: TMenuItem;
    PorReduo4: TMenuItem;
    ArqMF3: TMenuItem;
    MovimentoporECF3: TMenuItem;
    IdentificaodoPAFECF3: TMenuItem;
    VendasdoPerodo3: TMenuItem;
    Convenio1: TMenuItem;
    N48: TMenuItem;
    AtoCotepeICMS2: TMenuItem;
    abIndiceTcnicoProduo3: TMenuItem;
    Parmetrosdeconfigurao3: TMenuItem;
    ArqAtoCotepe1: TMenuItem;
    PorDataAtoCotepe1: TMenuItem;
    PorCOOAtoCotepe1: TMenuItem;
    VendasIdentificadaspeloCPFCNPJ1: TMenuItem;
    ArquivocomInformaesdaReduoZdoPAFECF1: TMenuItem;
    ArquivocomInformaesdaReduoZdoPAFECF2: TMenuItem;
    mmItem_Utilitario: TMenuItem;
    mmItem_Utilitario_NFCe: TMenuItem;
    ConfiguraesNFCe1: TMenuItem;
    Ativarcontingncia1: TMenuItem;
    Ativarcargacompleta1: TMenuItem;
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    FContexto: TContextoPDV;
    FAbrindoVA: Boolean;
    FAvisouOracleOffline: Boolean;
    FCadastros: TRepoCadastros;
    FProdutos: TRepoProdutos;
    FPlanos: TPlanosPagto;
    FItens: TList<TItemVenda>;
    FQtde: Double;
    FNumRegiao: Integer;
    FCliente: TClienteVenda;
    FCodVend: Integer;
    FHoraInicio: TDateTime;
    FServicoVenda: TServicoVendaBalcao;
    FModoCancelarItem: Boolean;
    FLarguraCodBarraOrig: Integer;
    FMaxLengthCodBarraOrig: Integer;
    procedure CarregarDados;
    procedure FecharVenda1Click(Sender: TObject);
    procedure InciodoDia1Click(Sender: TObject);
    procedure FimdoDia1Click(Sender: TObject);
    procedure ValidaNotasnoOracle1Click(Sender: TObject);
    function MontarVenda: TVendaBalcao;
    procedure CarregarCliente(ACodCli: Integer);
    procedure CarregarVendedor(ACodVend: Integer);
    procedure SelecionarPlano(ACodPlPag: Integer);
    procedure NovaVenda;
    procedure LancarProduto(const ACodigo: string);
    procedure AtualizarCupom;
    procedure edCODBARRAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edCODBARRAKeyPress(Sender: TObject; var Key: Char);
    procedure DBEdit5Exit(Sender: TObject);
    procedure dbRcaExit(Sender: TObject);
    procedure CancelarCupom1Click(Sender: TObject);
    procedure CancelarltimoItem1Click(Sender: TObject);
    procedure EntrarModoCancelarItem;
    procedure SairModoCancelarItem;
    procedure ExecutarCancelarItemPorSeq(const ATexto: string);
    procedure AtualizarDados1Click(Sender: TObject);
    procedure Ativarcargacompleta1Click(Sender: TObject);
    procedure ReimpressodaVendaAssistida1Click(Sender: TObject);
    procedure ExportarCaixa;
    procedure VerificarExistenciaCarga;
    procedure act_PesquisarProdutoExecute(Sender: TObject);
    procedure PesquisarPreco;
    procedure ProdutosConfirmados1Click(Sender: TObject);
    procedure Preparar(AConfig: TPDVConfig; AConexoes: TConexoes; const AContexto: TContextoPDV);
    procedure AtualizarStatus;
    procedure AvisarOracleOfflineSePreciso;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure AvisarIndisponivel(const ATecla, AFuncao: string);
    procedure Suspender1Click(Sender: TObject);
    procedure Sangria1Click(Sender: TObject);
    procedure Suprimento1Click(Sender: TObject);
    procedure MovimentarValorCaixa(AClasse: TFrmValorCaixaClass; const ANome: string);
    procedure MostrarAtalhos;
    procedure FocarCampo(ACampo: TWinControl);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure BtnMinimizarClick(Sender: TObject);
    procedure btnMaximizarClick(Sender: TObject);
    procedure btnFecharClick(Sender: TObject);
    procedure sbSTATUS_CONNECTClick(Sender: TObject);
    procedure VendaAssistida1Click(Sender: TObject);
    procedure ReconectarnoOracle1Click(Sender: TObject);
    procedure ControleNFCe1Click(Sender: TObject);
    procedure ConfiguracoesNFCe1Click(Sender: TObject);
    procedure Parametros1Click(Sender: TObject);
    procedure Vendas1Click(Sender: TObject);
  public
    destructor Destroy; override;
    { Cria a tela como formulário principal da aplicação (Application.Run fica no .dpr). }
    class procedure Criar(AConfig: TPDVConfig; AConexoes: TConexoes; const AContexto: TContextoPDV);
  end;

var
  FrmPrincipal: TFrmPrincipal;

implementation

{$R *.dfm}

const
  VERSAO_PDV = 'PoC 0.2';

class procedure TFrmPrincipal.Criar(AConfig: TPDVConfig; AConexoes: TConexoes; const AContexto: TContextoPDV);
begin
  Application.CreateForm(TFrmPrincipal, FrmPrincipal);
  FrmPrincipal.Preparar(AConfig, AConexoes, AContexto);
end;

procedure TFrmPrincipal.Preparar(AConfig: TPDVConfig; AConexoes: TConexoes; const AContexto: TContextoPDV);
begin
  FConfig := AConfig;
  FConexoes := AConexoes;
  FContexto := AContexto;

  OnKeyDown := FormKeyDown;
  OnKeyPress := FormKeyPress;
  OnCloseQuery := FormCloseQuery;
  BtnMinimizar.OnClick := BtnMinimizarClick;
  btnMaximizar.OnClick := btnMaximizarClick;
  btnFechar.OnClick := btnFecharClick;
  Panel3.OnClick := sbSTATUS_CONNECTClick;
  sbSTATUS_CONNECT.OnClick := sbSTATUS_CONNECTClick;
  VendaAssistida2.OnClick := VendaAssistida1Click;
  ReconectarnoOracle2.OnClick := ReconectarnoOracle1Click;
  CancelarCupom2.OnClick := CancelarCupom1Click;
  CancelarltimoItem2.OnClick := CancelarltimoItem1Click;
  AtualizarDados2.OnClick := AtualizarDados1Click;
  Ativarcargacompleta1.OnClick := Ativarcargacompleta1Click;
  ControleNFCe2.OnClick := ControleNFCe1Click;
  ConfiguraesNFCe1.OnClick := ConfiguracoesNFCe1Click;
  AbrireFecharCaixaParametros2.OnClick := Parametros1Click;
  Ativarcargacompleta1.Caption := 'Forçar carga (escolher grupos)...';
  ReimpressodaVendaAssistida2.OnClick := ReimpressodaVendaAssistida1Click;
  Produto1.OnClick := act_PesquisarProdutoExecute;
  ProdutosConfirmados2.OnClick := ProdutosConfirmados1Click;
  Suspender2.OnClick := Suspender1Click;
  Sangria2.OnClick := Sangria1Click;
  Suprimento2.OnClick := Suprimento1Click;
  FecharVenda2.OnClick := FecharVenda1Click;
  SpeedButton19.OnClick := FecharVenda1Click;
  SpeedButton20.OnClick := CancelarCupom1Click;
  FModoCancelarItem := False;
  FLarguraCodBarraOrig := edCODBARRA.Width;
  FMaxLengthCodBarraOrig := edCODBARRA.MaxLength;
  ValidaNotasnoOracle2.OnClick := ValidaNotasnoOracle1Click;
  InciodoDia2.OnClick := InciodoDia1Click;
  FimdoDia1.OnClick := FimdoDia1Click;
  Vendas1.OnClick := Vendas1Click;
  edCODBARRA.OnKeyDown := edCODBARRAKeyDown;
  edCODBARRA.OnKeyPress := edCODBARRAKeyPress;
  DBEdit5.OnExit := DBEdit5Exit;
  dbRca.OnExit := dbRcaExit;
  DBEdit5.NumbersOnly := True;
  dbRca.NumbersOnly := True;
  DBLookupComboBox1.Style := csDropDownList;
  DBCODUSUR2.Visible := False; // no 2030 divide o lugar com o Profissional, conforme parâmetro
  DesabilitarItensSemAcao(poupMainMenu);
  DesabilitarItensSemAcao(PopupMenuFiscal);

  CarregarLogoLoja(imgFOTO);
  lblNomeEmpresa.Caption := Format('%s - %s', [FContexto.Parametros.CodFilial, FContexto.Parametros.Empresa]);
  Caption := 'PDV 2030 - ' + FContexto.Parametros.Empresa;
  FCadastros := TRepoCadastros.Create(FConexoes);
  FProdutos := TRepoProdutos.Create(FConexoes);
  FItens := TList<TItemVenda>.Create;
  FServicoVenda := TServicoVendaBalcao.Create(FConfig, FConexoes);
  CarregarDados;
  NovaVenda;
  AtualizarStatus;
  AvisarOracleOfflineSePreciso;
end;

destructor TFrmPrincipal.Destroy;
begin
  FItens.Free;
  FServicoVenda.Free;
  FProdutos.Free;
  FCadastros.Free;
  inherited;
end;

procedure TFrmPrincipal.CarregarDados;
var
  I: Integer;
begin
  FNumRegiao := FCadastros.RegiaoPadrao;
  FPlanos := FCadastros.ListarPlanos;
  DBLookupComboBox1.Items.BeginUpdate;
  try
    DBLookupComboBox1.Items.Clear;
    for I := 0 to High(FPlanos) do
      DBLookupComboBox1.Items.Add(Format('%d-%s', [FPlanos[I].CodPlPag, FPlanos[I].Descricao]));
  finally
    DBLookupComboBox1.Items.EndUpdate;
  end;
end;

procedure TFrmPrincipal.SelecionarPlano(ACodPlPag: Integer);
var
  I: Integer;
begin
  for I := 0 to High(FPlanos) do
    if FPlanos[I].CodPlPag = ACodPlPag then
    begin
      DBLookupComboBox1.ItemIndex := I;
      Exit;
    end;
  if DBLookupComboBox1.Items.Count > 0 then
    DBLookupComboBox1.ItemIndex := 0;
end;

procedure TFrmPrincipal.CarregarCliente(ACodCli: Integer);
begin
  if not FCadastros.BuscarCliente(ACodCli, FCliente) then
  begin
    FCliente := Default(TClienteVenda);
    DBEdit5.Text := IntToStr(ACodCli);
    DBEdit2.Caption := 'Cliente não encontrado no banco local';
    edVLDISP.Text := FormatFloat(',0.00', 0);
    DBText1.Caption := '';
    Exit;
  end;
  DBEdit5.Text := IntToStr(FCliente.CodCli);
  DBEdit2.Caption := FCliente.Cliente;
  edVLDISP.Text := FormatFloat(',0.00', FCliente.VlDisp);
  DBText1.Caption := FCliente.CodCob;
  SelecionarPlano(FCliente.CodPlPag);
  if FCliente.NumRegiao > 0 then
    FNumRegiao := FCliente.NumRegiao;
end;

procedure TFrmPrincipal.CarregarVendedor(ACodVend: Integer);
begin
  FCodVend := ACodVend;
  dbRca.Text := IntToStr(ACodVend);
  dbtRCA.Caption := FCadastros.NomeVendedor(ACodVend);
end;

procedure TFrmPrincipal.NovaVenda;
var
  Vend: Integer;
begin
  if FModoCancelarItem then
    SairModoCancelarItem;
  FItens.Clear;
  FQtde := 1;
  FHoraInicio := 0;
  CarregarCliente(FContexto.Parametros.ConsumidorFinal);
  Vend := FContexto.Parametros.CodVendedor;
  if Vend <= 0 then
    Vend := FContexto.Operador.CodVend;
  CarregarVendedor(Vend);
  dbDescProduto.Text := '';
  dbembalagem.Text := '';
  dbpvenda.Text := '';
  edCODBARRA.Text := '';
  AtualizarCupom;
  { NovaVenda roda também em Preparar, antes de a tela aparecer: SetFocus numa janela ainda
    invisível gera EInvalidOperation. Nesse caso só marca o controle ativo para quando ela abrir. }
  if Showing and edCODBARRA.CanFocus then
    edCODBARRA.SetFocus
  else
    ActiveControl := edCODBARRA;
end;

procedure TFrmPrincipal.AtualizarCupom;
const
  { PlainText + Courier New. Referência: descrição; depois
    seq+EAN | qtd x unitário (à direita na faixa) | R$ total (à direita). }
  W_COD = 17;  { "001 7897547272129" }
  W_QTD = 22;  { "    1 un x R$ 1.364,90" }
  W_TOT = 12;  { "R$ 12.345,67" }
  W_LINHA = W_COD + 1 + W_QTD + 1 + W_TOT; { 53 }
var
  Item: TItemVenda;
  N, I: Integer;
  Total: Currency;
  Desc, Cod, Unid, Marca, QtdTxt, TotTxt: string;

  function Cortar(const S: string; AMax: Integer): string;
  begin
    Result := Trim(S);
    if Length(Result) > AMax then
      Result := Copy(Result, 1, AMax - 1) + '...';
  end;

  function Esq(const S: string; ALarg: Integer): string;
  begin
    Result := Copy(S, 1, ALarg);
    while Length(Result) < ALarg do
      Result := Result + ' ';
  end;

  function Dir(const S: string; ALarg: Integer): string;
  begin
    Result := Copy(S, 1, ALarg);
    while Length(Result) < ALarg do
      Result := ' ' + Result;
  end;

  { "R$ " + número com largura fixa → vírgula decimal alinhada na coluna. }
  function Dinheiro(const V: Currency; ALargNum: Integer): string;
  begin
    Result := 'R$ ' + Dir(FormatFloat(',0.00', V), ALargNum);
  end;

  function Colunas(const ACod, AQtd, ATot: string): string;
  begin
    Result := Esq(ACod, W_COD) + ' ' + Dir(AQtd, W_QTD) + ' ' + Dir(ATot, W_TOT);
  end;

begin
  lblQTDE.Caption := FormatFloat('000000', FQtde);
  Total := 0;
  RxRichEdit1.Lines.BeginUpdate;
  try
    RxRichEdit1.PlainText := True;
    RxRichEdit1.Font.Name := 'Courier New';
    RxRichEdit1.Font.Charset := ANSI_CHARSET;
    RxRichEdit1.Font.Size := 8;
    RxRichEdit1.Font.Style := [];
    RxRichEdit1.Font.Color := clWindowText;
    RxRichEdit1.Lines.Clear;

    if FItens.Count = 0 then
    begin
      RxRichEdit1.Lines.Add('');
      RxRichEdit1.Lines.Add('');
      RxRichEdit1.Lines.Add(Esq('', (W_LINHA - 11) div 2) + 'CAIXA LIVRE');
    end
    else
    begin
      RxRichEdit1.Lines.Add(
        Esq('ITENS DO CUPOM', W_COD) + ' ' +
        Dir('Qtd.', W_QTD) + ' ' +
        Dir('R$ Total', W_TOT));
      RxRichEdit1.Lines.Add(StringOfChar('-', W_LINHA));

      N := 0;
      for I := 0 to FItens.Count - 1 do
      begin
        Item := FItens[I];
        Inc(N);
        Desc := Cortar(UpperCase(Item.Produto.Descricao), W_LINHA - 2);
        Cod := Trim(Item.Produto.CodBarra);
        if Length(Cod) > 13 then
          Cod := Copy(Cod, Length(Cod) - 12, 13);
        Unid := LowerCase(Trim(Item.Produto.Unidade));
        if Unid = '' then
          Unid := 'un';
        if Length(Unid) > 3 then
          Unid := Copy(Unid, 1, 3);
        Total := Total + Item.Total;

        if I = FItens.Count - 1 then
          Marca := '> '
        else
          Marca := '  ';

        RxRichEdit1.Lines.Add(Marca + Desc);

        { Largura fixa 22: "    1 un x R$    82,90" — "x" e vírgulas na mesma coluna. }
        QtdTxt := Dir(FormatFloat('0.###', Item.Qtde), 5) + ' ' +
          Esq(Unid, 3) + 'x ' + Dinheiro(Item.Produto.PVenda, 8);
        TotTxt := Dinheiro(Item.Total, 9);
        RxRichEdit1.Lines.Add(Colunas(
          Format('%.3d %-13s', [N, Cod]),
          QtdTxt,
          TotTxt));
      end;

      RxRichEdit1.Lines.Add(StringOfChar('-', W_LINHA));
      RxRichEdit1.Lines.Add(Colunas(
        'Total itens: ' + IntToStr(FItens.Count),
        '',
        Dinheiro(Total, 9)));
    end;

    RxRichEdit1.SelStart := Length(RxRichEdit1.Text);
    RxRichEdit1.Perform(EM_SCROLLCARET, 0, 0);
  finally
    RxRichEdit1.Lines.EndUpdate;
  end;
  DBEdit1.Text := IntToStr(FItens.Count);
  DBEdit4.Text := FormatFloat(',0.00', 0);
  DBEdit3.Text := FormatFloat(',0.00', Total);
end;

procedure TFrmPrincipal.LancarProduto(const ACodigo: string);
var
  Item: TItemVenda;
begin
  if Trim(ACodigo) = '' then
    Exit;
  if not FCadastros.BuscarProduto(ACodigo, FContexto.Parametros.CodFilial, FNumRegiao, Item.Produto) then
  begin
    MessageDlg(Format('Produto %s não encontrado (filial %s, região %d).'#13#10'%s',
      [Trim(ACodigo), FContexto.Parametros.CodFilial, FNumRegiao,
       FCadastros.MotivoProdutoNaoEncontrado(ACodigo, FContexto.Parametros.CodFilial, FNumRegiao)]),
      mtWarning, [mbOK], 0);
    edCODBARRA.SelectAll;
    Exit;
  end;
  if Item.Produto.ProibidaVenda then
  begin
    MessageDlg('Venda proibida para este produto.', mtWarning, [mbOK], 0);
    Exit;
  end;
  if (Frac(FQtde) <> 0) and not Item.Produto.AceitaFracao then
  begin
    MessageDlg('Este produto não aceita venda fracionada.', mtWarning, [mbOK], 0);
    Exit;
  end;
  Item.Qtde := FQtde;
  Item.Total := ArredondaValor(Item.Produto.PVenda * FQtde);
  if FItens.Count = 0 then
    FHoraInicio := Now; // NFSAID.HORAINICIO: hora do primeiro item, como no 2030
  FItens.Add(Item);

  dbDescProduto.Text := Item.Produto.Descricao;
  dbembalagem.Text := Item.Produto.Embalagem;
  dbpvenda.Text := FormatFloat(',0.00', Item.Produto.PVenda);
  FQtde := 1;
  edCODBARRA.Text := '';
  AtualizarCupom;
end;

procedure TFrmPrincipal.edCODBARRAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  { Enter: só no KeyPress (#13). KeyDown+KeyPress juntos duplicavam o lançamento / o aviso. }
  if Key = VK_RETURN then
    Key := 0;
end;

procedure TFrmPrincipal.edCODBARRAKeyPress(Sender: TObject; var Key: Char);
var
  Q: Double;
begin
  { Enter no KeyPress: teclado e leitores (WM_CHAR #13) passam por aqui. }
  if Key = #13 then
  begin
    Key := #0;
    if FModoCancelarItem then
      ExecutarCancelarItemPorSeq(edCODBARRA.Text)
    else
      LancarProduto(edCODBARRA.Text);
    Exit;
  end;
  { Em "Cancelar ITEM" só dígitos (SEQ 001..999); sem * de quantidade. }
  if FModoCancelarItem then
  begin
    if not CharInSet(Key, ['0'..'9', #8]) then
      Key := #0;
    Exit;
  end;
  { "quantidade*" antes do código, como no 2030: digita 3* e depois o código de barras. }
  if Key = '*' then
  begin
    Key := #0;
    if TryStrToFloat(Trim(edCODBARRA.Text), Q) and (Q > 0) then
      FQtde := Q;
    edCODBARRA.Text := '';
    AtualizarCupom;
  end
  else if not (CharInSet(Key, ['0'..'9', #8]) or (Key = FormatSettings.DecimalSeparator)) then
    Key := #0;
end;

procedure TFrmPrincipal.DBEdit5Exit(Sender: TObject);
var
  Cod: Integer;
begin
  if TryStrToInt(Trim(DBEdit5.Text), Cod) and (Cod <> FCliente.CodCli) then
    CarregarCliente(Cod);
end;

procedure TFrmPrincipal.dbRcaExit(Sender: TObject);
var
  Cod: Integer;
begin
  if TryStrToInt(Trim(dbRca.Text), Cod) then
    CarregarVendedor(Cod);
end;

procedure TFrmPrincipal.CancelarCupom1Click(Sender: TObject);
var
  Login: TServicoLogin;
begin
  { SpeedButton20Click / CancelarCupom1Click do 2030:
    - Sem venda aberta (equivalente a sem transação) e TipoDocFiscal < 5 → Controle NFC-e
      (ainda indisponível nesta versão).
    - ULTIMOCUPOMTV8 = 'S' → bloqueia com a mensagem de devolução do TV8.
    - CANCELARVENDA <> 'S' → Tfrm00900.SolicitarPermissao('Cancelar venda').
    - prc_LIMPATELA = NovaVenda. Sem MessageDlg de confirmação. }
  if FModoCancelarItem then
    SairModoCancelarItem;

  if FItens.Count = 0 then
  begin
    { SpeedButton20 sem venda aberta: no 2030 abre Controle NFC-e (TipoDocFiscal < 5). }
    ControleNFCe1Click(Self);
    Exit;
  end;

  if FContexto.Parametros.UltimoCupomTV8 = 'S' then
  begin
    MensagemInforma('Favor fazer a devolução deste cupom fiscal.' + #13#10 +
      'Motivo: o último cupom emitido é de um pedido de entrega futura (TV8).');
    Exit;
  end;

  if FContexto.Parametros.CancelarVenda <> 'S' then
  begin
    Login := TServicoLogin.Create(FConfig, FConexoes);
    try
      if not TFrmAutorizacao.SolicitarPermissao(Login, 'Cancelar venda') then
        Exit;
    finally
      Login.Free;
    end;
  end;

  NovaVenda;
end;

procedure TFrmPrincipal.EntrarModoCancelarItem;
begin
  { SpeedButton1Click do 2030: MaxLength 3 (SEQ), Width 50, Label3 e TabStop no cupom. }
  FModoCancelarItem := True;
  edCODBARRA.Text := '';
  edCODBARRA.MaxLength := 3;
  edCODBARRA.Width := 50;
  Label3.Caption := 'Cancelar ITEM';
  RxRichEdit1.TabStop := True;
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.SairModoCancelarItem;
begin
  { Esc no FormKeyDown do 2030: restaura Localização do Produto e o campo de bipagem. }
  FModoCancelarItem := False;
  edCODBARRA.Text := '';
  edCODBARRA.MaxLength := FMaxLengthCodBarraOrig;
  edCODBARRA.Width := FLarguraCodBarraOrig;
  Label3.Caption := 'Localização do Produto ( P )';
  RxRichEdit1.TabStop := False;
  FQtde := 1;
  AtualizarCupom;
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.ExecutarCancelarItemPorSeq(const ATexto: string);
var
  Seq: Integer;
begin
  { prc_LOCALIZAPRODUTO com vbCANCEL: busca SAIDAI por SEQ; aqui o SEQ é a posição em FItens. }
  if not TryStrToInt(Trim(ATexto), Seq) or (Seq < 1) or (Seq > FItens.Count) then
  begin
    MessageDlg('Item não Localizado para Exclusão', mtWarning, [mbOK], 0);
    SairModoCancelarItem;
    Exit;
  end;
  FItens.Delete(Seq - 1);
  SairModoCancelarItem;
end;

procedure TFrmPrincipal.CancelarltimoItem1Click(Sender: TObject);
var
  Login: TServicoLogin;
begin
  { SpeedButton1Click / tecla I do 2030:
    - CANCELARITEM = 'N' → Tfrm00900.SolicitarPermissao('Cancelar item');
    - depois entra no modo: campo vira SEQ (001..) e Label3 = 'Cancelar ITEM'. }
  if FItens.Count = 0 then
    Exit;
  if FModoCancelarItem then
  begin
    SairModoCancelarItem;
    Exit;
  end;
  if FContexto.Parametros.CancelarItem <> 'S' then
  begin
    Login := TServicoLogin.Create(FConfig, FConexoes);
    try
      if not TFrmAutorizacao.SolicitarPermissao(Login, 'Cancelar item') then
        Exit;
    finally
      Login.Free;
    end;
  end;
  EntrarModoCancelarItem;
end;

procedure TFrmPrincipal.AtualizarDados1Click(Sender: TObject);
var
  Repo: TRepoImportacao;
  Pendente: Boolean;
  Flags: TArray<string>;
begin
  { AtualizarDados1Click / TempoArquivosTimer do 2030: on-line, exporta o caixa e, sem venda aberta,
    ExisteCargaPendente (ativa a carga do início do dia se DATAHORAULTIMACARGA < hoje) e abre o frm20001.
    Extensão Jurunense: no mesmo dia, se não houver flag 'S', oferece forçar carga escolhendo os grupos. }
  if FConexoes.WinThorDisponivel then
  begin
    ExportarCaixa;
    if FItens.Count = 0 then
    begin
      Repo := TRepoImportacao.Create(FConexoes, FContexto.Parametros);
      try
        Pendente := Repo.ExisteCargaPendente;
        if not Pendente then
        begin
          if MessageDlg(
            'Não há carga pendente para hoje.'#13#10#13#10 +
            'Deseja forçar uma nova carga do WinThor agora?',
            mtConfirmation, [mbYes, mbNo], 0) = mrYes then
          begin
            if TFrmEscolherCarga.Executar(Flags) then
            begin
              Repo.AtivarCargaSelecionada(Flags);
              Pendente := True;
            end;
          end;
        end;
      finally
        Repo.Free;
      end;
      if Pendente then
        VerificarExistenciaCarga;
    end;
  end;
  CarregarDados;
  CarregarCliente(StrToIntDef(Trim(DBEdit5.Text), FContexto.Parametros.ConsumidorFinal));
  AtualizarStatus;
end;

procedure TFrmPrincipal.Ativarcargacompleta1Click(Sender: TObject);
var
  Repo: TRepoImportacao;
  Flags: TArray<string>;
begin
  { No 2030 era só carga completa. Aqui abre a escolha (completa, só cliente, cliente+produto...). }
  if FItens.Count > 0 then
  begin
    MensagemInforma('Não é possivel realizar carga com a venda aberta, cancele ou finalize a venda para realizar !');
    Exit;
  end;
  if not FConexoes.WinThorDisponivel then
  begin
    MensagemInforma('Rotina está trabalhando offline!');
    Exit;
  end;
  if not TFrmEscolherCarga.Executar(Flags) then
    Exit;
  Repo := TRepoImportacao.Create(FConexoes, FContexto.Parametros);
  try
    Repo.AtivarCargaSelecionada(Flags);
  finally
    Repo.Free;
  end;
  VerificarExistenciaCarga;
  CarregarDados;
  CarregarCliente(StrToIntDef(Trim(DBEdit5.Text), FContexto.Parametros.ConsumidorFinal));
  AtualizarStatus;
end;

procedure TFrmPrincipal.ReimpressodaVendaAssistida1Click(Sender: TObject);
var
  Repo: TRepoPedidoVA;
  Login: TServicoLogin;
begin
  { Tfrm00001.ReimpressodaVendaAssistida1Click: WinThor no ar, sem venda aberta, senha supervisor
    (frm00900) e frmReimpressaoVendaAssistida. }
  if not FConexoes.WinThorDisponivel then
  begin
    MensagemInforma('Rotina está off-line. Favor reconectar ao banco de dados principal.');
    Exit;
  end;
  if FItens.Count > 0 then
  begin
    MensagemInforma('Operação não permitida com uma venda aberta.');
    Exit;
  end;
  Login := TServicoLogin.Create(FConfig, FConexoes);
  try
    if not TFrmAutorizacao.SolicitarPermissao(Login, 'Reimpressão venda assistida') then
      Exit;
  finally
    Login.Free;
  end;
  Repo := TRepoPedidoVA.Create(FConexoes);
  try
    TFrmReimpressaoVA.Executar(FConexoes, Repo, FProdutos, FContexto.Parametros.CodFilial);
  finally
    Repo.Free;
  end;
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.ExportarCaixa;
var
  Repo: TRepoExportacao;
  Erros: string;
begin
  Repo := TRepoExportacao.Create(FConexoes, FContexto.Parametros);
  try
    try
      Erros := Repo.ExportarCaixa;
    except
      on E: Exception do
        Erros := E.Message;
    end;
  finally
    Repo.Free;
  end;
  if Trim(Erros) <> '' then
    MessageDlg('Não foi possível exportar o caixa para o WinThor:'#13#10 + Trim(Erros), mtWarning, [mbOK], 0);
end;

procedure TFrmPrincipal.VerificarExistenciaCarga;
var
  Erros: string;
begin
  { Tfrm00001.VerificarExistenciaCarga -> Tfrm20001.AtualizarDados('Importação de Dados - 2001'). }
  Erros := TFrmImportacao.Executar(FConexoes, FContexto.Parametros);
  if Trim(Erros) <> '' then
    MessageDlg('A importação de dados terminou com erro (a carga com erro continua pendente no PCCAIXA e ' +
      'roda de novo no próximo F5):'#13#10#13#10 + Trim(Erros), mtError, [mbOK], 0);
end;

procedure TFrmPrincipal.act_PesquisarProdutoExecute(Sender: TObject);
var
  Par: TParametrosPesquisa;
  Filtro: TFiltroLocalizarProduto;
  CodBarra: string;
begin
  { P - act_PesquisarProdutoExecute do 2030: PARAMETRO.PESQUISAPRODUTO = 'N' bloqueia; senão abre o frm00102.
    Enter na grade devolve o código de barras para o campo de código (edCODBARRA), sem lançar o item. }
  Par := FProdutos.ParametrosPesquisa;
  if Par.PesquisaProduto = 'N' then
  begin
    MessageDlg('Não é permitido pesquisar produto.', mtInformation, [mbOK], 0);
    Exit;
  end;
  Filtro := Default(TFiltroLocalizarProduto);
  Filtro.CodFilial := FContexto.Parametros.CodFilial;
  Filtro.UsaTributacaoPorUF := Par.UsaTributacaoPorUF;
  Filtro.UFDestino := FContexto.Parametros.Estado; // caixa NFC-e: UF do PARAMETRO
  Filtro.NumRegiao := Par.NumRegiaoTributacao;
  if Filtro.NumRegiao <= 0 then
    Filtro.NumRegiao := FNumRegiao;
  if TFrmLocalizarProduto.Executar(FProdutos, Filtro, CodBarra) then
    edCODBARRA.Text := CodBarra;
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.ProdutosConfirmados1Click(Sender: TObject);
begin
  { F7 - Tfrm00001.ProdutosConfirmados1Click: abre o frmItemPedido com os itens da venda atual. }
  TFrmProdutosConfirmados.Executar(FItens.ToArray);
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.PesquisarPreco;
begin
  { C - FormKeyPress do 2030: PARAMETRO.PERMITIPESQUISAPRECO = 'N' bloqueia; senão abre o frm00100. }
  if FProdutos.ParametrosPesquisa.PermitePesquisaPreco = 'N' then
  begin
    MessageDlg('Não é permitido pesquisar preço.', mtInformation, [mbOK], 0);
    Exit;
  end;
  TFrmPesquisaPreco.Executar(FProdutos, FContexto.Parametros.CodFilial);
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.AtualizarStatus;
var
  Online: Boolean;
begin
  Online := FConexoes.WinThorDisponivel;
  fcStatusBar1.Panels[0].Text := Format('Filial %s - %s', [FContexto.Parametros.CodFilial,
    FContexto.Parametros.Empresa]);
  fcStatusBar1.Panels[1].Text := Format('Caixa %d', [FContexto.Parametros.NumCx]);
  if Online then
    fcStatusBar1.Panels[2].Text := 'ON-LINE'
  else
    fcStatusBar1.Panels[2].Text := 'OFF-LINE';
  fcStatusBar1.Panels[3].Text := 'Usuário';
  fcStatusBar1.Panels[4].Text := Format('%d - %s', [FContexto.Operador.CodFunc, FContexto.Operador.Nome]);
  fcStatusBar1.Panels[5].Text := FContexto.Parametros.Estado;
  fcStatusBar1.Panels[6].Text := FormatDateTime('dd/mm/yyyy', Date);
  fcStatusBar1.Panels[7].Text := VERSAO_PDV;
  if Online then
    Panel3.Color := clLime
  else
    Panel3.Color := JURU_VERMELHO;
end;

procedure TFrmPrincipal.AvisarOracleOfflineSePreciso;
begin
  if FAvisouOracleOffline then
    Exit;
  if FConexoes.WinThorDisponivel then
    Exit;
  FAvisouOracleOffline := True;
  MessageDlg(
    'O caixa está OFF-LINE (sem conexão com o WinThor/Oracle).'#13#13 +
    FConexoes.DiagnosticoOracle + #13#13 +
    'O PDV é Win32: cliente Oracle 64-bit (ex. Oracle Client for Microsoft Tools) não serve.'#13 +
    'Use Instant Client 32-bit e [Oracle] VendorLib=...\oci.dll, ou coloque em bin\instantclient\.'#13#13 +
    'Clique no indicador OFF-LINE ou use "Reconectar no Oracle" para tentar de novo.',
    mtWarning, [mbOK], 0);
end;

procedure TFrmPrincipal.AvisarIndisponivel(const ATecla, AFuncao: string);
begin
  MessageDlg(Format('%s - %s'#13#10'Função do 2030 ainda não disponível nesta versão do PDV.',
    [ATecla, AFuncao]), mtInformation, [mbOK], 0);
end;

procedure TFrmPrincipal.MostrarAtalhos;
begin
  MessageDlg(
    'Teclas de atalho (as mesmas do 2030)'#13#10#13#10 +
    'Venda'#13#10 +
    '  Enter  lança o produto do código de barras / código'#13#10 +
    '  N*     quantidade (ex.: 3* e depois o código)'#13#10 +
    '  A      abrir venda (vai para o código de barras)'#13#10 +
    '  E      cliente        R  vendedor'#13#10 +
    '  U      cancelar venda'#13#10 +
    '  I      cancelar item (informa o nº SEQ e Enter; Esc cancela o modo)'#13#10 +
    '  Esc    limpar o campo / sair do cancelar item'#13#10 +
    '  S      fechar a venda (pagamento)'#13#10 +
    '  F10    início do dia     F11  fim do dia'#13#10 +
    '  W      validar/enviar ao WinThor as notas do dia'#13#10 +
    '  F5     atualizar dados (no mesmo dia pergunta se força carga e o que atualizar)'#13#10 +
    '  P      localizar produto   C  pesquisar preço'#13#10 +
    '  F7     produtos confirmados'#13#10 +
    '  J      sangria       O  suprimento'#13#10 +
    '  T      suspender o caixa (libera com a senha do operador)'#13#10 +
    '  Ctrl+E consultar pedido de venda assistida'#13#10#13#10 +
    'Ainda não disponíveis nesta versão'#13#10 +
    '  F profissional, D desconto,'#13#10 +
    '  G gaveta, Q/H cheque,'#13#10 +
    '  M parâmetros, F4 controle NFC-e,'#13#10 +
    '  Ctrl+O orçamento, Ctrl+F12 consultar pedidos, Ctrl+X leitura X'#13#10#13#10 +
    'Botão direito do mouse: menu principal.',
    mtInformation, [mbOK], 0);
end;

procedure TFrmPrincipal.FocarCampo(ACampo: TWinControl);
begin
  if ACampo.CanFocus then
    ACampo.SetFocus;
end;

procedure TFrmPrincipal.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  { Atalhos de OnKeyDown do frm00001 do 2030 (Ctrl+letra e F-keys). }
  if Shift = [ssCtrl] then
  begin
    case Key of
      Ord('E'):
        begin
          Key := 0;
          VendaAssistida1Click(Self);
        end;
      Ord('O'):
        begin
          Key := 0;
          AvisarIndisponivel('Ctrl+O', 'Consultar orçamento');
        end;
      Ord('X'):
        begin
          Key := 0;
          AvisarIndisponivel('Ctrl+X', 'Leitura X');
        end;
      VK_F12:
        begin
          Key := 0;
          AvisarIndisponivel('Ctrl+F12', 'Consultar pedido de venda normal');
        end;
    end;
    Exit;
  end;
  if Shift <> [] then
    Exit;
  case Key of
    VK_F5:
      begin
        Key := 0;
        AtualizarDados1Click(Self);
      end;
    VK_F4:
      begin
        Key := 0;
        ControleNFCe1Click(Self);
      end;
    VK_F7:
      begin
        Key := 0;
        ProdutosConfirmados1Click(Self);
      end;
    VK_F10:
      begin
        Key := 0;
        InciodoDia1Click(Self);
      end;
    VK_F11:
      begin
        Key := 0;
        FimdoDia1Click(Self);
      end;
    VK_ESCAPE:
      begin
        { Esc: no modo Cancelar ITEM restaura o campo (2030); senão limpa bipagem. }
        Key := 0;
        if FModoCancelarItem then
          SairModoCancelarItem
        else
        begin
          edCODBARRA.Text := '';
          FQtde := 1;
          AtualizarCupom;
          FocarCampo(edCODBARRA);
        end;
      end;
  end;
end;

procedure TFrmPrincipal.FormKeyPress(Sender: TObject; var Key: Char);
begin
  { Atalhos por letra do frm00001 do 2030. Os campos da tela são numéricos, então toda letra é atalho,
    em qualquer campo (o 2030 também tratava no OnKeyPress do form, com KeyPreview). }
  case UpCase(Key) of
    'V': MostrarAtalhos;
    'A': FocarCampo(edCODBARRA);
    'E': FocarCampo(DBEdit5);
    'R': FocarCampo(dbRca);
    'U': CancelarCupom1Click(Self);
    'I': CancelarltimoItem1Click(Self);
    'P': act_PesquisarProdutoExecute(Self);
    'C': PesquisarPreco;
    'F': AvisarIndisponivel('F', 'Localizar profissional');
    'D': AvisarIndisponivel('D', 'Desconto');
    'T': Suspender1Click(Self);
    'G': AvisarIndisponivel('G', 'Abrir gaveta');
    'J': Sangria1Click(Self);
    'O': Suprimento1Click(Self);
    'Q': AvisarIndisponivel('Q', 'Emitir cheque');
    'H': AvisarIndisponivel('H', 'Consulta cheque');
    'M': Parametros1Click(Self);
    'S': FecharVenda1Click(Self);
    'W': ValidaNotasnoOracle1Click(Self);
    'L', 'B', 'N': AvisarIndisponivel(UpCase(Key), 'Atalho do 2030');
  else
    Exit;
  end;
  Key := #0;
end;

function TFrmPrincipal.MontarVenda: TVendaBalcao;
var
  I: Integer;
begin
  Result := Default(TVendaBalcao);
  Result.CodCli := FCliente.CodCli;
  Result.CodVend := FCodVend;
  Result.CodSup := FCadastros.SupervisorDoVendedor(FCodVend);
  I := DBLookupComboBox1.ItemIndex;
  if (I >= 0) and (I <= High(FPlanos)) then
    Result.CodPlPag := FPlanos[I].CodPlPag
  else
    Result.CodPlPag := FCliente.CodPlPag;
  Result.CodCob := FCliente.CodCob;
  if Result.CodCob = '' then
    Result.CodCob := 'D';
  Result.NumRegiao := FNumRegiao;
  Result.Itens := FItens.ToArray;
  Result.HoraInicio := FHoraInicio;
  if Result.HoraInicio = 0 then
    Result.HoraInicio := Now;
end;

procedure TFrmPrincipal.FecharVenda1Click(Sender: TObject);
var
  Venda: TVendaBalcao;
  Res: TResultadoVendaBalcao;
  Msg: string;
  Login: TServicoLogin;
  RepoPed: TRepoPedidoVA;
  ValorObriga: Currency;
begin
  { S / Salvar: SpeedButton19Click do 2030 -> abre o frm00300 (fechamento). }
  if FItens.Count = 0 then
  begin
    MessageDlg('Nenhum item lançado na venda.', mtInformation, [mbOK], 0);
    Exit;
  end;
  if FCliente.CodCli <= 0 then
  begin
    MessageDlg('Informe um cliente cadastrado no banco local (E).', mtWarning, [mbOK], 0);
    FocarCampo(DBEdit5);
    Exit;
  end;
  if FCodVend <= 0 then
  begin
    MessageDlg('Informe o vendedor (R).', mtWarning, [mbOK], 0);
    FocarCampo(dbRca);
    Exit;
  end;
  Venda := MontarVenda;
  RepoPed := TRepoPedidoVA.Create(FConexoes);
  try
    ValorObriga := RepoPed.ValorObrigaCpfCnpj;
  finally
    RepoPed.Free;
  end;
  Login := TServicoLogin.Create(FConfig, FConexoes);
  try
    if not TFrmFechamento.Executar(FServicoVenda, FCadastros, FProdutos, Login, FContexto, Venda,
      FCliente.Cliente, ValorObriga, Res) then
    begin
      FocarCampo(edCODBARRA);
      Exit;
    end;
  finally
    Login.Free;
  end;
  Msg := Format('Venda gravada. Cupom/Nota: %d', [Res.NumNota]);
  if Res.Troco > 0 then
    Msg := Msg + #13#10#13#10 + 'TROCO: R$ ' + FormatFloat(',0.00', Res.Troco);
  if Res.EnviadaWinThor then
    MessageDlg(Msg, mtInformation, [mbOK], 0)
  else
    MessageDlg(Msg + #13#10#13#10 + Res.MensagemEnvio, mtWarning, [mbOK], 0);
  NovaVenda;
  AtualizarStatus;
end;

procedure TFrmPrincipal.InciodoDia1Click(Sender: TObject);
var
  R: TResultadoInicioDia;
  Msg: string;
begin
  { F10 - Início do Dia (Tfrm00001.InciodoDia1Click). Caixa com NFC-e: sem leitura X nem abertura de ECF;
    registra a hora do primeiro documento do dia no PARAMETRO e na PCFILIAL. Ver uPDV.Repo.Caixa. }
  if FItens.Count > 0 then
  begin
    MessageDlg('Não permitido com uma venda aberta.', mtWarning, [mbOK], 0);
    Exit;
  end;
  if FContexto.Operador.CodFunc = 0 then
  begin
    MessageDlg('Não é permitido registrar o início do dia com este usuário.'#13#13 +
      'Código do Usuário igual a 0.', mtWarning, [mbOK], 0);
    Exit;
  end;
  if MessageDlg('Início do dia', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    with TRepoCaixa.Create(FConexoes) do
    try
      R := RegistrarInicioDia(FContexto);
    finally
      Free;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  if R.GravouLocal then
    Msg := Format('Início do dia registrado: %s.', [FormatDateTime('dd/mm/yyyy hh:nn:ss', R.DataHoraLocal)])
  else
    Msg := Format('O início do dia já estava registrado hoje (%s).',
      [FormatDateTime('dd/mm/yyyy hh:nn:ss', R.DataHoraLocal)]);
  if R.WinThorAtualizado then
    MessageDlg(Msg, mtInformation, [mbOK], 0)
  else
    MessageDlg(Msg + #13#10#13#10 + R.MensagemWinThor, mtWarning, [mbOK], 0);
  AtualizarStatus;
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.MovimentarValorCaixa(AClasse: TFrmValorCaixaClass; const ANome: string);
var
  Repo: TRepoCaixa;
  P: TParametrosSangria;
  Login: TServicoLogin;
begin
  { J - Sangria / O - Suprimento (Tfrm00001.Sangria1Click / Suprimento1Click). }
  if FContexto.Operador.CodFunc = 0 then
  begin
    MensagemInforma('Não é permitido fazer ' + ANome + ' com este usuário.' + #13#13 +
      'Código do Usuário igual a 0.');
    Exit;
  end;
  Repo := TRepoCaixa.Create(FConexoes);
  try
    P := Repo.ParametrosSangria;
    if P.SenhaSangSupr then
    begin
      { Tfrm00900.SolicitarPermissao('Sangria'|'Suprimento') quando SENHASANGSUPR = S. }
      Login := TServicoLogin.Create(FConfig, FConexoes);
      try
        if not TFrmAutorizacao.SolicitarPermissao(Login, ANome) then
          Exit;
      finally
        Login.Free;
      end;
    end;
    AClasse.Executar(Repo, FContexto, P);
  finally
    Repo.Free;
  end;
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.Suspender1Click(Sender: TObject);
var
  Login: TServicoLogin;
  CodFunc: Integer;
begin
  { T - Suspender (Tfrm00001.Suspender1Click): bloqueia o caixa no frm00800 até a senha do operador. }
  Login := TServicoLogin.Create(FConfig, FConexoes);
  try
    CodFunc := FContexto.Operador.CodFunc;
    TFrmCaixaSuspenso.Executar(
      function(const ASenha: string): Boolean
      begin
        Result := Login.ConfereSenha(CodFunc, ASenha);
      end);
  finally
    Login.Free;
  end;
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.Sangria1Click(Sender: TObject);
begin
  MovimentarValorCaixa(TFrmSangria, 'Sangria');
end;

procedure TFrmPrincipal.Suprimento1Click(Sender: TObject);
begin
  MovimentarValorCaixa(TFrmSuprimento, 'Suprimento');
end;

procedure TFrmPrincipal.FimdoDia1Click(Sender: TObject);
var
  Tipo: string;
begin
  { F11 - Fim do Dia (Tfrm00001.FimdoDia2Click -> prc_FimDoDia(True)). No caixa NFC-e a Redução Z, a leitura
    da memória fiscal e os relatórios do PAF-ECF não se aplicam; ficam só as mensagens que o operador vê no
    2030, sem gravar nada (decisão do projeto: igual ao 2030 atual). Ver docs/OPERACAO-CAIXA.md. }
  if FItens.Count > 0 then
  begin
    MensagemInforma('Não permitido com uma venda aberta.');
    Exit;
  end;
  with TRepoCaixa.Create(FConexoes) do
  try
    Tipo := TipoCaixa;
  finally
    Free;
  end;
  if SameText(Tipo, 'OFF') then
    Exit;
  if MessageDlg('Atenção: a emissão da Redução Z impossibilitará a execução de vendas através da ' +
    'impressora fiscal no dia de hoje.', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  MensagemInforma('Redução Z do movimento do dia anterior emitida.' + #13 +
    'Após a emissão da redução Z no ECF clique no botão "OK" para continuar.');
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.ValidaNotasnoOracle1Click(Sender: TObject);
var
  R: TResumoValidaNotas;
  Msg: string;
begin
  { W: ValidaNFnoOracle do 2030. Por segurança só as notas do dia (a base local pode ter vendas antigas). }
  if not FConexoes.WinThorDisponivel then
  begin
    MessageDlg('WinThor fora do ar. Reconecte (botão direito > Reconectar) e tente de novo.',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  Screen.Cursor := crHourGlass;
  try
    R := FServicoVenda.ValidarNotas(FContexto, Date, Date);
  finally
    Screen.Cursor := crDefault;
  end;
  Msg := Format('Validação de notas do dia %s'#13#10#13#10 +
    'Verificadas: %d'#13#10'Enviadas ao WinThor: %d'#13#10'Já estavam no WinThor: %d'#13#10'Com erro: %d',
    [FormatDateTime('dd/mm/yyyy', Date), R.Verificadas, R.Enviadas, R.JaExistiam, R.Erros]);
  if R.Mensagens <> '' then
    Msg := Msg + #13#10#13#10 + R.Mensagens;
  if R.Erros > 0 then
    MessageDlg(Msg, mtWarning, [mbOK], 0)
  else
    MessageDlg(Msg, mtInformation, [mbOK], 0);
  AtualizarStatus;
end;

procedure TFrmPrincipal.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  { Tfrm00001.FormClose do 2030: não deixa sair com venda iniciada, confirma e fecha a sessão do caixa
    (PCCAIXA.CODFUNCCX = NULL e, com controle de abertura, PARAMETRO.POSICAO = 'F'). }
  if FItens.Count > 0 then
  begin
    MessageDlg('Não permitido fechar rotina com venda já iniciada!', mtWarning, [mbOK], 0);
    CanClose := False;
    Exit;
  end;
  CanClose := MessageDlg('Deseja Sair do Sistema?', mtConfirmation, [mbYes, mbNo], 0) = mrYes;
  if not CanClose then
    Exit;
  with TRepoCaixa.Create(FConexoes) do
  try
    try
      FecharSessao(FContexto);
    except
      on E: Exception do
        MessageDlg('Problema fechamento de Caixa: ' + E.Message, mtWarning, [mbOK], 0);
    end;
  finally
    Free;
  end;
end;

procedure TFrmPrincipal.BtnMinimizarClick(Sender: TObject);
begin
  Application.Minimize;
end;

procedure TFrmPrincipal.btnMaximizarClick(Sender: TObject);
begin
  if WindowState = wsMaximized then
    WindowState := wsNormal
  else
    WindowState := wsMaximized;
end;

procedure TFrmPrincipal.btnFecharClick(Sender: TObject);
begin
  Close;
end;

procedure TFrmPrincipal.sbSTATUS_CONNECTClick(Sender: TObject);
begin
  ReconectarnoOracle1Click(Sender);
end;

procedure TFrmPrincipal.ReconectarnoOracle1Click(Sender: TObject);
begin
  Screen.Cursor := crHourGlass;
  try
    try
      FConexoes.ConectarWinThor;
      MessageDlg('Conexão com o Oracle restabelecida (ON-LINE).', mtInformation, [mbOK], 0);
    except
      on E: Exception do
      begin
        Screen.Cursor := crDefault;
        MessageDlg(
          'Não foi possível conectar no banco de dados principal:'#13#13 +
          E.Message + #13#13 + FConexoes.DiagnosticoOracle,
          mtWarning, [mbOK], 0);
      end;
    end;
  finally
    Screen.Cursor := crDefault;
    AtualizarStatus;
  end;
end;

procedure TFrmPrincipal.VendaAssistida1Click(Sender: TObject);
begin
  if FAbrindoVA then
    Exit;
  if not FContexto.Parametros.UsaVendaAssistida then
  begin
    MessageDlg('A venda assistida está desligada no parâmetro do caixa (PARAMETRO.USAVENDAASSISTIDA).',
      mtInformation, [mbOK], 0);
    Exit;
  end;
  { Como no 2030, a venda assistida não entra com uma venda de balcão aberta no caixa. }
  if FItens.Count > 0 then
  begin
    MensagemInforma('Operação não permitida com uma venda aberta.');
    Exit;
  end;
  FAbrindoVA := True;
  try
    TFrmVendaAssistida.Executar(FConfig, FConexoes, FContexto);
  finally
    FAbrindoVA := False;
    AtualizarStatus;
  end;
end;

procedure TFrmPrincipal.ControleNFCe1Click(Sender: TObject);
begin
  { F4 / SpeedButton20 sem venda / menu Controle NFC-e. }
  TFrmControleNFCe.Executar(FConfig, FConexoes, FContexto);
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.ConfiguracoesNFCe1Click(Sender: TObject);
begin
  { Utilitários → NFC-e → Configurações (uFrmConfiguracaoNFCe / artigo TOTVS). }
  TFrmConfigNFCe.Executar(FConfig, FContexto);
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.Parametros1Click(Sender: TObject);
var
  Login: TServicoLogin;
begin
  { M / AbrireFecharCaixaParametros: senha 'Parâmetros' e consulta do PARAMETRO. }
  Login := TServicoLogin.Create(FConfig, FConexoes);
  try
    TFrmParametros.Executar(FConfig, Login, FContexto);
  finally
    Login.Free;
  end;
  FocarCampo(edCODBARRA);
end;

procedure TFrmPrincipal.Vendas1Click(Sender: TObject);
var
  Login: TServicoLogin;
begin
  { Menu "Vendas do caixa" (ufrmRelatorioVendas): exige WinThor on-line. }
  Login := TServicoLogin.Create(FConfig, FConexoes);
  try
    TFrmRelatorioVendas.Executar(FConexoes, Login, FContexto);
  finally
    Login.Free;
  end;
  FocarCampo(edCODBARRA);
end;

end.
