unit uPDV.UI.Principal;

{ Tela principal do caixa. O .dfm é o frm00001 (Unt00001) do 2030 convertido para VCL padrão:
  mesmos componentes, posições, tamanhos, Anchors, fontes, legendas e o menu do botão direito
  (poupMainMenu). Fundo clHotLight trocado pelo azul Jurunense e logo da Jurunense no lugar do logo
  do fornecedor. Ver docs/REGRAS-UI.md.

  PoC: a venda de balcão (etapa 3) ainda não está ligada; dos itens do menu, funcionam
  "Consultar Pedido de Venda Assistida" (Ctrl+E, como no 2030) e "Reconectar no Banco de Dados Principal".
  Os demais ficam desabilitados até a etapa correspondente. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.ComCtrls, Vcl.Menus,
  uPDV.Tipos, uPDV.Config, uPDV.Conexoes, uPDV.UI.Tema, uPDV.UI.VendaAssistida;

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
    procedure Preparar(AConfig: TPDVConfig; AConexoes: TConexoes; const AContexto: TContextoPDV);
    procedure AtualizarStatus;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure BtnMinimizarClick(Sender: TObject);
    procedure btnMaximizarClick(Sender: TObject);
    procedure btnFecharClick(Sender: TObject);
    procedure sbSTATUS_CONNECTClick(Sender: TObject);
    procedure VendaAssistida1Click(Sender: TObject);
    procedure ReconectarnoOracle1Click(Sender: TObject);
  public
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
  VendaAssistida2.Visible := FContexto.Parametros.UsaVendaAssistida;
  ReconectarnoOracle2.OnClick := ReconectarnoOracle1Click;
  DesabilitarItensSemAcao(poupMainMenu);
  DesabilitarItensSemAcao(PopupMenuFiscal);

  CarregarLogoLoja(imgFOTO);
  lblNomeEmpresa.Caption := Format('%s - %s', [FContexto.Parametros.CodFilial, FContexto.Parametros.Empresa]);
  Caption := 'PDV 2030 - ' + FContexto.Parametros.Empresa;
  AtualizarStatus;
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

procedure TFrmPrincipal.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  { Ctrl+E é o atalho do item "Consultar Pedido de Venda Assistida" no 2030. O menu já trata o atalho;
    isto cobre o caso de o foco estar num controle que não repassa o atalho ao menu. }
  if (Key = Ord('E')) and (Shift = [ssCtrl]) and VendaAssistida2.Visible then
  begin
    Key := 0;
    VendaAssistida1Click(Self);
  end
  else if Key = VK_F5 then
  begin
    Key := 0;
    AtualizarStatus;
  end;
end;

procedure TFrmPrincipal.FormKeyPress(Sender: TObject; var Key: Char);
var
  P: TPoint;
begin
  { "Pressione V para visualizar as teclas de atalho": abre o menu principal, como no 2030. }
  if CharInSet(Key, ['v', 'V']) and not (ActiveControl is TCustomEdit) then
  begin
    Key := #0;
    P := ClientToScreen(Point(Label6.Left, Label6.Top + Label6.Height));
    poupMainMenu.Popup(P.X, P.Y);
  end;
end;

procedure TFrmPrincipal.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := MessageDlg('Deseja sair do PDV?', mtConfirmation, [mbYes, mbNo], 0) = mrYes;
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
    except
      on E: Exception do
      begin
        Screen.Cursor := crDefault;
        MessageDlg('Não foi possível conectar no banco de dados principal:'#13#10 + E.Message,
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
  FAbrindoVA := True;
  try
    TFrmVendaAssistida.Executar(FConfig, FConexoes, FContexto);
  finally
    FAbrindoVA := False;
    AtualizarStatus;
  end;
end;

end.
