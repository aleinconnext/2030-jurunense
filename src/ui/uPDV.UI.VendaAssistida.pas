unit uPDV.UI.VendaAssistida;

{ Venda assistida. O .dfm é o fVendaAssistida do 2030 convertido para VCL padrão (mesmas posições,
  tamanhos, Anchors, fontes, legendas e teclas). Troca de componentes de terceiros (ver docs/REGRAS-UI.md):
  TDBGrid -> TRxDBGrid (TDesenhoGrade + TFDMemTable); TDBEdit/TCurrencyEdit/TFnpNumericEdit -> TEdit;
  TDateEdit -> TDateTimePicker; TcxButton -> TBitBtn; TPesquisarEditButton -> rótulo + código + "..." +
  descrição, nas mesmas posições.

  Teclas (as mesmas do 2030): L Localizar, F Finalizar venda, U Cancelar venda, I Itens do pedido
  (frmItensPedido), O Forma de pagamento do pedido (frmFormaPagtoPedido), B Dados do consumidor final
  (frmClienteBALCAO), C Pesquisa de preço (frm00100), R e Esc fecham; as demais letras e F1..F11 (formas de
  pagamento) avisam que a função ainda não está disponível.
  PoC (etapa 6): o recebimento é a cobrança do próprio pedido; pagamento TEF/dinheiro e NFC-e entram
  nas etapas 4 e 5. Botões das demais funções do 2030 ficam visíveis e desabilitados. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, Data.DB, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.ComCtrls,
  Vcl.Menus, FireDAC.Comp.Client, RxDBCtrl,
  uPDV.Tipos, uPDV.Config, uPDV.Conexoes, uPDV.Repo.Operador, uPDV.Repo.Produtos, uPDV.Repo.PedidoVA,
  uPDV.Servico.VendaAssistida, uPDV.UI.Tema;

type
  TFrmVendaAssistida = class(TForm)
    lblNomeEmpresa: TLabel;
    BtnMinimizar: TSpeedButton;
    btnFechar: TSpeedButton;
    sbCANCELAR: TSpeedButton;
    sbDadosClienteBalcao: TSpeedButton;
    sbFINALIZAR: TSpeedButton;
    Label17: TLabel;
    Label5: TLabel;
    Label6: TLabel;
    Label12: TLabel;
    Label23: TLabel;
    Label22: TLabel;
    Label16: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    Label1: TLabel;
    Label7: TLabel;
    Label8: TLabel;
    lblAviso: TLabel;
    Label2: TLabel;
    Label15: TLabel;
    btnMaximizar: TSpeedButton;
    lblMYSHOP: TLabel;
    lblNumFicha: TLabel;
    Panel4: TPanel;
    EdtMensagens: TEdit;
    edVLPAGO: TEdit;
    edVLTROCO: TEdit;
    CurrencyEdit1: TEdit;
    Panel2: TPanel;
    StatusBar1: TStatusBar;
    edtDATAINI: TDateTimePicker;
    edtDATAFIM: TDateTimePicker;
    BtnLocalizar: TBitBtn;
    fnpNUMPED: TEdit;
    dbGridPedido: TRxDBGrid;
    DBEdit2: TEdit;
    DBEdit4: TEdit;
    DBEdit1: TEdit;
    DBEdit3: TEdit;
    DBEdit6: TEdit;
    DBEdit5: TEdit;
    btnVALIDAR_RI: TBitBtn;
    btnMODIFICARPEDIDO: TBitBtn;
    btnFormaPagtoPedido: TBitBtn;
    DBGrid1: TRxDBGrid;
    btnAlterarLote: TBitBtn;
    btnVisualizarItens: TBitBtn;
    btnAcionarTelaTouch: TBitBtn;
    lblCliente: TLabel;
    edtCliente: TEdit;
    btnPesqCliente: TSpeedButton;
    edtClienteNome: TEdit;
    edtNumFicha: TEdit;
    PopupMenu1: TPopupMenu;
    ModificarPedido1: TMenuItem;
    LiberarParaModificar1: TMenuItem;
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    FContexto: TContextoPDV;
    FServico: TServicoVendaAssistida;
    FPedidos: TPedidosVAResumo;
    FRepoPedido: TRepoPedidoVA;
    FProdutos: TRepoProdutos;
    FMemPedidos: TFDMemTable;
    FMemPagto: TFDMemTable;
    function ExigirPedido(out APedido: TPedidoVAResumo): Boolean;
    procedure btnVisualizarItensClick(Sender: TObject);
    procedure btnFormaPagtoPedidoClick(Sender: TObject);
    procedure sbDadosClienteBalcaoClick(Sender: TObject);
    procedure PesquisarPreco;
    procedure Preparar;
    procedure Localizar;
    procedure MostrarPedido;
    procedure LimparPedido;
    procedure Finalizar;
    procedure Mensagem(const ATexto: string);
    function PedidoSelecionado(out APedido: TPedidoVAResumo): Boolean;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure AvisarIndisponivel(const ATecla, AFuncao: string);
    procedure BtnLocalizarClick(Sender: TObject);
    procedure sbFINALIZARClick(Sender: TObject);
    procedure sbCANCELARClick(Sender: TObject);
    procedure btnFecharClick(Sender: TObject);
    procedure BtnMinimizarClick(Sender: TObject);
    procedure btnMaximizarClick(Sender: TObject);
    procedure PedidosDataChange(Sender: TObject; Field: TField);
    procedure edtClienteExit(Sender: TObject);
  public
    destructor Destroy; override;
    class procedure Executar(AConfig: TPDVConfig; AConexoes: TConexoes; const AContexto: TContextoPDV);
  end;

implementation

{$R *.dfm}

uses
  uPDV.UI.ItensPedido, uPDV.UI.FormaPagtoPedido, uPDV.UI.ClienteBalcao, uPDV.UI.PesquisaPreco;

function FormatarValor(AValor: Currency): string;
begin
  Result := FormatFloat(',0.00', AValor);
end;

class procedure TFrmVendaAssistida.Executar(AConfig: TPDVConfig; AConexoes: TConexoes;
  const AContexto: TContextoPDV);
var
  F: TFrmVendaAssistida;
begin
  if not AConexoes.WinThorDisponivel then
  begin
    MessageDlg('Sem conexão com o servidor WinThor. A venda assistida exige conexão.',
      mtWarning, [mbOK], 0);
    Exit;
  end;

  F := TFrmVendaAssistida.Create(nil);
  try
    F.FConfig := AConfig;
    F.FConexoes := AConexoes;
    F.FContexto := AContexto;
    F.FServico := TServicoVendaAssistida.Create(AConexoes);
    F.FRepoPedido := TRepoPedidoVA.Create(AConexoes);
    F.FProdutos := TRepoProdutos.Create(AConexoes);
    F.Preparar;
    F.Localizar;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

destructor TFrmVendaAssistida.Destroy;
begin
  FServico.Free;
  FRepoPedido.Free;
  FProdutos.Free;
  inherited;
end;

procedure TFrmVendaAssistida.Preparar;
begin
  OnKeyDown := FormKeyDown;
  OnKeyPress := FormKeyPress;
  BtnLocalizar.OnClick := BtnLocalizarClick;
  sbFINALIZAR.OnClick := sbFINALIZARClick;
  sbCANCELAR.OnClick := sbCANCELARClick;
  btnFechar.OnClick := btnFecharClick;
  BtnMinimizar.OnClick := BtnMinimizarClick;
  btnMaximizar.OnClick := btnMaximizarClick;
  edtCliente.OnExit := edtClienteExit;
  btnVisualizarItens.OnClick := btnVisualizarItensClick;
  btnFormaPagtoPedido.OnClick := btnFormaPagtoPedidoClick;
  sbDadosClienteBalcao.OnClick := sbDadosClienteBalcaoClick;

  { Colunas visíveis do dbGridPedido e do DBGrid1 (recebimentos) do 2030, com os títulos dos campos. }
  FMemPedidos := TDesenhoGrade.Configurar(dbGridPedido, [
    Coluna('DATA', 'Dt.Pedido', 64),
    Coluna('CLIENTE', 'Cliente', 200),
    Coluna('NUMPED', 'NºPedido', 97, taRightJustify),
    Coluna('NUMPEDCLI', 'Núm.Ped e-com', 110),
    Coluna('VLATEND', 'Vlr.Venda', 105, taRightJustify),
    Coluna('VLFRETE', 'Vlr. Frete', 65, taRightJustify),
    Coluna('VLOUTRASDESP', 'Vlr. Desp.', 69, taRightJustify),
    Coluna('POSICAO', 'Posição', 55),
    Coluna('CONDVENDA', 'TV', 34, taRightJustify),
    Coluna('ENDERENT', 'Endereço Entrega', 280),
    Coluna('NUMEROENT', 'Número', 55),
    Coluna('BAIRROENT', 'Bairro', 240),
    Coluna('MUNICENT', 'Município', 158),
    Coluna('CEPENT', 'CEP', 75),
    Coluna('COMPLEMENTOENT', 'Complemento', 200),
    Coluna('TIPOFJ', 'Tipo Cli.', 53)]);
  FMemPagto := TDesenhoGrade.Configurar(DBGrid1, [
    Coluna('lkCOBRANCA', 'Moeda', 160),
    Coluna('VLTXBOLETO', 'tx Boleto', 75, taRightJustify),
    Coluna('VLAUX', 'Valor', 107, taRightJustify),
    Coluna('DTVENC', 'Vencto', 110, taCenter)]);
  dbGridPedido.DataSource.OnDataChange := PedidosDataChange;

  { Funções do 2030 fora do escopo da PoC: ficam no lugar, desabilitadas. }
  btnVALIDAR_RI.Enabled := False;
  btnAlterarLote.Enabled := False;
  btnAcionarTelaTouch.Enabled := False;
  btnMODIFICARPEDIDO.Enabled := False;
  btnPesqCliente.Enabled := False;
  DesabilitarItensSemAcao(PopupMenu1);
  edtNumFicha.Visible := lblNumFicha.Visible;
  { No 2030 o edVLPAGO recebe o valor em dinheiro; até a etapa 4 o pagamento é a cobrança do pedido. }
  edVLPAGO.Visible := False;

  lblNomeEmpresa.Caption := Format('%s - %s', [FContexto.Parametros.CodFilial, FContexto.Parametros.Empresa]);
  edtDATAINI.Date := Date - FConfig.DiasPedidosVA;
  edtDATAFIM.Date := Date;
  LimparPedido;
  ActiveControl := fnpNUMPED;
end;

procedure TFrmVendaAssistida.Mensagem(const ATexto: string);
begin
  EdtMensagens.Text := ATexto;
end;

procedure TFrmVendaAssistida.Localizar;
var
  Filtro: TFiltroPedidosVA;
  I: Integer;
  P: TPedidoVAResumo;
begin
  Filtro := Default(TFiltroPedidosVA);
  Filtro.NumPed := StrToInt64Def(Trim(fnpNUMPED.Text), 0);
  Filtro.CodCli := StrToInt64Def(Trim(edtCliente.Text), 0);
  Filtro.DataIni := Trunc(edtDATAINI.Date);
  Filtro.DataFim := Trunc(edtDATAFIM.Date);

  Screen.Cursor := crHourGlass;
  try
    FPedidos := FServico.ListarPendentes(FContexto, Filtro);
  finally
    Screen.Cursor := crDefault;
  end;

  LimparGrade(dbGridPedido);
  FMemPedidos.DisableControls;
  try
    for I := 0 to High(FPedidos) do
    begin
      P := FPedidos[I];
      FMemPedidos.Append;
      FMemPedidos.FieldByName('DATA').AsString := DateToStr(P.Data);
      FMemPedidos.FieldByName('CLIENTE').AsString := P.Cliente;
      FMemPedidos.FieldByName('NUMPED').AsString := IntToStr(P.NumPed);
      FMemPedidos.FieldByName('NUMPEDCLI').AsString := P.NumPedCli;
      FMemPedidos.FieldByName('VLATEND').AsString := FormatarValor(P.VlAtend);
      FMemPedidos.FieldByName('VLFRETE').AsString := FormatarValor(P.VlFrete);
      FMemPedidos.FieldByName('VLOUTRASDESP').AsString := FormatarValor(P.VlOutrasDesp);
      FMemPedidos.FieldByName('POSICAO').AsString := P.Posicao;
      FMemPedidos.FieldByName('CONDVENDA').AsString := IntToStr(P.CondVenda);
      FMemPedidos.FieldByName('ENDERENT').AsString := P.EnderEnt;
      FMemPedidos.FieldByName('NUMEROENT').AsString := P.NumeroEnt;
      FMemPedidos.FieldByName('BAIRROENT').AsString := P.BairroEnt;
      FMemPedidos.FieldByName('MUNICENT').AsString := P.MunicEnt;
      FMemPedidos.FieldByName('CEPENT').AsString := P.CepEnt;
      FMemPedidos.FieldByName('COMPLEMENTOENT').AsString := P.ComplementoEnt;
      FMemPedidos.FieldByName('TIPOFJ').AsString := P.TipoFJ;
      FMemPedidos.Post;
    end;
    if not FMemPedidos.IsEmpty then
      FMemPedidos.First;
  finally
    FMemPedidos.EnableControls;
  end;

  if Length(FPedidos) = 0 then
    Mensagem('Nenhum pedido de venda assistida aguardando o caixa no período.')
  else
    Mensagem(Format('%d pedido(s) aguardando o caixa.', [Length(FPedidos)]));
  MostrarPedido;
end;

function TFrmVendaAssistida.PedidoSelecionado(out APedido: TPedidoVAResumo): Boolean;
var
  Linha: Integer;
begin
  Linha := IndiceLinhaGrade(dbGridPedido);
  Result := (Linha >= 0) and (Linha <= High(FPedidos));
  if Result then
    APedido := FPedidos[Linha];
end;

procedure TFrmVendaAssistida.LimparPedido;
begin
  DBEdit2.Text := '';
  DBEdit4.Text := '';
  DBEdit1.Text := '';
  DBEdit3.Text := '';
  DBEdit6.Text := '';
  DBEdit5.Text := '';
  LimparGrade(DBGrid1);
  CurrencyEdit1.Text := FormatarValor(0);
  edVLTROCO.Text := FormatarValor(0);
  Label2.Caption := '';
  lblAviso.Caption := '';
  sbFINALIZAR.Enabled := False;
  sbCANCELAR.Enabled := False;
end;

procedure TFrmVendaAssistida.MostrarPedido;
var
  P: TPedidoVAResumo;
begin
  if not PedidoSelecionado(P) then
  begin
    LimparPedido;
    Exit;
  end;
  DBEdit2.Text := IntToStr(P.CodUsur);
  DBEdit4.Text := P.Vendedor;
  DBEdit1.Text := IntToStr(P.CodPlPag);
  DBEdit3.Text := P.PlPag;
  DBEdit6.Text := P.CodCob;
  DBEdit5.Text := P.Cobranca;

  LimparGrade(DBGrid1);
  FMemPagto.Append;
  FMemPagto.FieldByName('lkCOBRANCA').AsString := Trim(P.CodCob + ' - ' + P.Cobranca);
  FMemPagto.FieldByName('VLTXBOLETO').AsString := FormatarValor(0);
  FMemPagto.FieldByName('VLAUX').AsString := FormatarValor(P.VlAtend);
  FMemPagto.FieldByName('DTVENC').AsString := DateToStr(Date);
  FMemPagto.Post;
  CurrencyEdit1.Text := FormatarValor(P.VlAtend);
  edVLTROCO.Text := FormatarValor(0);

  Label2.Caption := Format('Pedido %d - %d %s', [P.NumPed, P.CodCli, P.Cliente]);
  sbFINALIZAR.Enabled := True;
  sbCANCELAR.Enabled := True;
end;

procedure TFrmVendaAssistida.Finalizar;
var
  Pedido: TPedidoVAResumo;
  Dados: TDadosFaturamentoVA;
  Res: TResultadoFaturamentoVA;
  RepoOp: TRepoOperador;
begin
  if not PedidoSelecionado(Pedido) then
    Exit;
  if Trim(Pedido.CodCob) = '' then
  begin
    MessageDlg('O pedido não tem cobrança informada.', mtWarning, [mbOK], 0);
    Exit;
  end;
  if MessageDlg(Format('Finalizar a venda do pedido %d (R$ %s)?',
       [Pedido.NumPed, FormatarValor(Pedido.VlAtend)]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  Dados := Default(TDadosFaturamentoVA);
  Dados.NumPed := Pedido.NumPed;
  Dados.CodFuncOperador := FContexto.Operador.CodFunc;
  Dados.NumCheckout := FContexto.Parametros.NumCx;
  Dados.NumCaixaFiscal := FContexto.Parametros.NumCxFiscal;
  Dados.CodCob := Trim(Pedido.CodCob);
  Dados.NumCupom := 0; // NFC-e da parte RI: etapa 5

  RepoOp := TRepoOperador.Create(FConexoes);
  try
    Dados.NomeGuerraOperador := RepoOp.NomeGuerraWinThor(FContexto.Operador.CodFunc);
  finally
    RepoOp.Free;
  end;

  Mensagem('Faturando o pedido, aguarde...');
  Screen.Cursor := crHourGlass;
  try
    try
      Res := FServico.Faturar(FContexto, Dados);
      Screen.Cursor := crDefault;
      Mensagem(Format('Pedido %d faturado. TV8 %d, transação %d, carga %d.',
        [Pedido.NumPed, Res.NumPedTV8, Res.NumTransVendaTV8, Res.NumCar]));
      MessageDlg(Format('Pedido faturado.'#13#10'TV8: %d   Transação: %d   Carga: %d'#13#10'%s',
        [Res.NumPedTV8, Res.NumTransVendaTV8, Res.NumCar, Res.Mensagem]), mtInformation, [mbOK], 0);
    except
      on E: EPDVErro do
      begin
        Screen.Cursor := crDefault;
        Mensagem(E.Message);
        lblAviso.Caption := E.Message;
        MessageDlg(E.Message, mtError, [mbOK], 0);
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  Localizar;
end;

procedure TFrmVendaAssistida.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
const
  FORMAS: array[VK_F1..VK_F11] of string = ('F1-D (dinheiro)', 'F2-CHP (cheque pré)', 'F3-CAR (cartão)',
    'F4-CHV (cheque à vista)', 'F5-TK (ticket)', 'F6-BK', 'F7-NP (nota promissória)', 'F8-Flexível',
    'F9-TEF', 'F10-CRED (crédito)', 'F11-Forma pagto pedido');
begin
  if (Key = VK_F5) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    AvisarIndisponivel('Ctrl+F5', 'Atualizar cobranças');
    Exit;
  end;
  if Shift <> [] then
    Exit;
  case Key of
    VK_ESCAPE:
      begin
        Key := 0;
        Close;
      end;
    VK_RETURN:
      if (ActiveControl = fnpNUMPED) or (ActiveControl = edtCliente) then
      begin
        Key := 0;
        Localizar;
      end;
    VK_F1..VK_F11:
      begin
        { Formas de pagamento da barra de status do 2030: entram na etapa de pagamento (TEF/dinheiro). }
        AvisarIndisponivel(FORMAS[Key], 'Recebimento');
        Key := 0;
      end;
  end;
end;

procedure TFrmVendaAssistida.AvisarIndisponivel(const ATecla, AFuncao: string);
begin
  MessageDlg(Format('%s - %s'#13#10'Função do 2030 ainda não disponível nesta versão do PDV.',
    [ATecla, AFuncao]), mtInformation, [mbOK], 0);
end;

procedure TFrmVendaAssistida.FormKeyPress(Sender: TObject; var Key: Char);
begin
  { Atalhos por letra do 2030 (legendas dos botões: "L-Localizar", "F- Finalizar Venda", "U- Cancelar Venda",
    "V- Validar Retirada Imediata" etc.). Os campos da tela são numéricos, então toda letra é atalho. }
  case UpCase(Key) of
    'L': Localizar;
    'F':
      if sbFINALIZAR.Enabled then
        Finalizar;
    'U':
      if sbCANCELAR.Enabled then
        sbCANCELARClick(Self);
    'V': AvisarIndisponivel('V', 'Validar retirada imediata');
    'O': btnFormaPagtoPedidoClick(Self);
    'T': AvisarIndisponivel('T', 'Alterar informações do lote');
    'I': btnVisualizarItensClick(Self);
    'H': AvisarIndisponivel('H', 'Acionar painel touch');
    'M': AvisarIndisponivel('M', 'Inserir / modificar itens');
    'Y': AvisarIndisponivel('Y', 'Finalizar pedido MyShop');
    'C': PesquisarPreco;
    'B': sbDadosClienteBalcaoClick(Self);
    'R': Close;
  else
    Exit;
  end;
  Key := #0;
end;

function TFrmVendaAssistida.ExigirPedido(out APedido: TPedidoVAResumo): Boolean;
begin
  Result := PedidoSelecionado(APedido);
  if not Result then
  begin
    MensagemInforma('Nenhum pedido selecionado.');
    Beep;
  end;
end;

procedure TFrmVendaAssistida.btnVisualizarItensClick(Sender: TObject);
var
  P: TPedidoVAResumo;
begin
  { I - btnVisualizarItensClick (0x2B9380C): abre o frmItensPedido do pedido selecionado. }
  if ExigirPedido(P) then
    TFrmItensPedido.Executar(FRepoPedido, P.NumPed);
end;

procedure TFrmVendaAssistida.btnFormaPagtoPedidoClick(Sender: TObject);
var
  P: TPedidoVAResumo;
begin
  { O - btnFormaPagtoPedidoClick (0x2B83444): TfrmFormaPagtoPedido.Exibir com o pedido selecionado. }
  if ExigirPedido(P) then
    TFrmFormaPagtoPedido.Exibir(FRepoPedido, P.NumPed);
end;

procedure TFrmVendaAssistida.sbDadosClienteBalcaoClick(Sender: TObject);
var
  P: TPedidoVAResumo;
begin
  { B - sbDadosClienteBalcaoClick (0x2B52610): frmClienteBALCAO.InformarCPF_VA do pedido selecionado. }
  if not ExigirPedido(P) then
    Exit;
  try
    if TFrmClienteBalcao.InformarCPF_VA(FRepoPedido, P.NumPed, P.CodCli, P.VlAtend) then
      Mensagem(Format('Dados do consumidor gravados no pedido %d.', [P.NumPed]));
  except
    on E: Exception do
      MessageDlg(E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TFrmVendaAssistida.PesquisarPreco;
begin
  { C - FormKeyPress do 2030: PARAMETRO.PERMITIPESQUISAPRECO = 'N' bloqueia; senão abre o frm00100. }
  if FProdutos.ParametrosPesquisa.PermitePesquisaPreco = 'N' then
  begin
    MensagemInforma('Não é permitido pesquisar preço.');
    Exit;
  end;
  TFrmPesquisaPreco.Executar(FProdutos, FContexto.Parametros.CodFilial);
end;

procedure TFrmVendaAssistida.BtnLocalizarClick(Sender: TObject);
begin
  Localizar;
end;

procedure TFrmVendaAssistida.sbFINALIZARClick(Sender: TObject);
begin
  Finalizar;
end;

procedure TFrmVendaAssistida.sbCANCELARClick(Sender: TObject);
begin
  { Nada foi gravado até o Finalizar: cancelar só limpa a seleção. }
  LimparPedido;
  Mensagem('Venda cancelada.');
  dbGridPedido.SetFocus;
end;

procedure TFrmVendaAssistida.btnFecharClick(Sender: TObject);
begin
  Close;
end;

procedure TFrmVendaAssistida.BtnMinimizarClick(Sender: TObject);
begin
  WindowState := wsMinimized;
end;

procedure TFrmVendaAssistida.btnMaximizarClick(Sender: TObject);
begin
  if WindowState = wsMaximized then
    WindowState := wsNormal
  else
    WindowState := wsMaximized;
end;

procedure TFrmVendaAssistida.PedidosDataChange(Sender: TObject; Field: TField);
begin
  if Field = nil then
    MostrarPedido;
end;

procedure TFrmVendaAssistida.edtClienteExit(Sender: TObject);
var
  Cod: Int64;
begin
  if TryStrToInt64(Trim(edtCliente.Text), Cod) and (Cod > 0) then
    edtClienteNome.Text := FServico.NomeCliente(Cod)
  else
    edtClienteNome.Text := '';
end;

end.
