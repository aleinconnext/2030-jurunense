unit uPDV.UI.VendaAssistida;

{ Venda assistida. O .dfm é o fVendaAssistida do 2030 convertido para VCL padrão (mesmas posições,
  tamanhos, Anchors, fontes, legendas e teclas). Troca de componentes de terceiros (ver docs/REGRAS-UI.md):
  TDBGrid -> TRxDBGrid (TDesenhoGrade + TFDMemTable); TDBEdit/TCurrencyEdit/TFnpNumericEdit -> TEdit;
  TDateEdit -> TDateTimePicker; TcxButton -> TBitBtn; TPesquisarEditButton -> rótulo + código + "..." +
  descrição, nas mesmas posições.

  Teclas (as mesmas do 2030): L Localizar, F Finalizar venda, U Cancelar venda, I Itens do pedido
  (frmItensPedido), O Forma de pagamento do pedido (frmFormaPagtoPedido), B Dados do consumidor final
  (frmClienteBALCAO), C Pesquisa de preço (frm00100), V Validar Retirada Imediata (frmValidarRI),
  T Lotes do pedido (frmInserirLotesPedido), M Inserir/Modificar itens (rotina 4136 do WinThor, só avisa),
  R e Esc fecham; as demais letras e F1..F11 (formas de pagamento) avisam que a função ainda não está
  disponível.

  Sessão da venda (dbGridPedidoKeyPress do 2030): Enter na grade de pedidos "inicia a venda" — no 2030 isso
  abre a transação local; aqui marca a sessão, levanta os requisitos do pedido (itens de retirada imediata a
  conferir e itens com lote) e habilita os botões V e T. Enquanto o requisito não for atendido, o Finalizar
  recusa com as mesmas mensagens do 2030 (vbRI_Validos / vbLotes_Validos).
  PoC (etapa 6): o recebimento é a cobrança do próprio pedido; pagamento TEF/dinheiro e NFC-e entram
  nas etapas 4 e 5. Botões das demais funções do 2030 ficam visíveis e desabilitados. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, Data.DB, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.ComCtrls,
  Vcl.Menus, FireDAC.Comp.Client, RxDBCtrl,
  uPDV.Tipos, uPDV.Config, uPDV.Conexoes, uPDV.Repo.Operador, uPDV.Repo.Produtos, uPDV.Repo.PedidoVA,
  uPDV.Servico.Login, uPDV.Servico.VendaAssistida, uPDV.UI.Tema;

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
    FLogin: TServicoLogin;
    FMemPedidos: TFDMemTable;
    FMemPagto: TFDMemTable;
    { Sessão da venda assistida (dbGridPedidoKeyPress / cdsPCPEDCAfterScroll do 2030). }
    FVendaIniciada: Boolean;
    FNumPedIniciado: Int64;
    FTemRI: Boolean;
    FTemLote: Boolean;
    FRI_Validos: Boolean;
    FLotes_Validos: Boolean;
    function ExigirPedido(out APedido: TPedidoVAResumo): Boolean;
    procedure IniciarVenda;
    procedure EncerrarSessao;
    procedure LevantarRequisitos(const APedido: TPedidoVAResumo);
    procedure ValidarRI;
    procedure AlterarLote;
    procedure ModificarPedido;
    procedure LiberarParaModificar;
    function RequisitosAtendidos: Boolean;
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
    procedure btnVALIDAR_RIClick(Sender: TObject);
    procedure btnAlterarLoteClick(Sender: TObject);
    procedure btnMODIFICARPEDIDOClick(Sender: TObject);
    procedure LiberarParaModificar1Click(Sender: TObject);
  public
    destructor Destroy; override;
    class procedure Executar(AConfig: TPDVConfig; AConexoes: TConexoes; const AContexto: TContextoPDV);
  end;

implementation

{$R *.dfm}

uses
  uPDV.UI.ItensPedido, uPDV.UI.FormaPagtoPedido, uPDV.UI.ClienteBalcao, uPDV.UI.PesquisaPreco,
  uPDV.UI.ValidarRI, uPDV.UI.InserirLotesPedido;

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
    F.FLogin := TServicoLogin.Create(AConfig, AConexoes);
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
  FLogin.Free;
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
  btnVALIDAR_RI.OnClick := btnVALIDAR_RIClick;
  btnAlterarLote.OnClick := btnAlterarLoteClick;
  btnMODIFICARPEDIDO.OnClick := btnMODIFICARPEDIDOClick;
  ModificarPedido1.OnClick := btnMODIFICARPEDIDOClick;
  LiberarParaModificar1.OnClick := LiberarParaModificar1Click;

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

  { V e T só ficam ativos depois de iniciar a venda e conforme os itens do pedido (cdsPCPEDCAfterScroll). }
  btnVALIDAR_RI.Enabled := False;
  btnAlterarLote.Enabled := False;
  { Funções do 2030 fora do escopo da PoC: ficam no lugar, desabilitadas. }
  btnAcionarTelaTouch.Enabled := False;
  btnPesqCliente.Enabled := False;
  DesabilitarItensSemAcao(PopupMenu1);
  edtNumFicha.Visible := lblNumFicha.Visible;
  { No 2030 o edVLPAGO recebe o valor em dinheiro; até a etapa 4 o pagamento é a cobrança do pedido. }
  edVLPAGO.Visible := False;

  lblNomeEmpresa.Caption := Format('%s - %s', [FContexto.Parametros.CodFilial, FContexto.Parametros.Empresa]);
  edtDATAINI.Date := Date - FConfig.DiasPedidosVA;
  edtDATAFIM.Date := Date;
  EncerrarSessao;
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
    EncerrarSessao;
    LimparPedido;
    Exit;
  end;
  { Trocar de pedido na grade encerra a venda iniciada (no 2030 a transação é do pedido selecionado). }
  if FVendaIniciada and (P.NumPed <> FNumPedIniciado) then
    EncerrarSessao;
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

procedure TFrmVendaAssistida.EncerrarSessao;
begin
  FVendaIniciada := False;
  FNumPedIniciado := 0;
  FTemRI := False;
  FTemLote := False;
  FRI_Validos := True;
  FLotes_Validos := True;
  btnVALIDAR_RI.Enabled := False;
  btnAlterarLote.Enabled := False;
end;

procedure TFrmVendaAssistida.LevantarRequisitos(const APedido: TPedidoVAResumo);
begin
  { cdsPCPEDCAfterScroll: Locate('TIPOENTREGA', 'RI') habilita o V e Locate('TIPOENTREGA;ESTOQUEPORLOTE',
    ['RI','S']) habilita o T. vbRI_Validos / vbLotes_Validos começam atendidos quando não há o que validar. }
  Screen.Cursor := crHourGlass;
  try
    FTemRI := FRepoPedido.TemItemRI(APedido.NumPed);
    FTemLote := FRepoPedido.TemProdutoComLote(APedido.NumPed);
  finally
    Screen.Cursor := crDefault;
  end;
  FRI_Validos := not (FTemRI and FContexto.Parametros.ValidarRI);
  FLotes_Validos := not FTemLote;
  btnVALIDAR_RI.Enabled := FTemRI and FContexto.Parametros.ValidarRI;
  btnAlterarLote.Enabled := FTemLote;
end;

procedure TFrmVendaAssistida.IniciarVenda;
var
  P: TPedidoVAResumo;
begin
  { dbGridPedidoKeyPress do 2030: Enter na grade seleciona o pedido e inicia a venda. }
  if not ExigirPedido(P) then
    Exit;
  try
    LevantarRequisitos(P);
  except
    on E: Exception do
    begin
      MessageDlg(E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  FVendaIniciada := True;
  FNumPedIniciado := P.NumPed;
  sbFINALIZAR.Enabled := True;
  sbCANCELAR.Enabled := True;
  Mensagem(Format('Venda iniciada para o pedido %d.', [P.NumPed]));
end;

function TFrmVendaAssistida.RequisitosAtendidos: Boolean;
begin
  { Guardas do sbFINALIZARClick do 2030. }
  Result := False;
  if FTemRI and FContexto.Parametros.ValidarRI and not FRI_Validos then
  begin
    MensagemInforma('É necessário validar os itens de Retirada Imediata'#13#10'para Finalizar a Venda.');
    { Como no 2030, a própria mensagem leva para a tela de conferência. }
    if FVendaIniciada then
      ValidarRI;
    Exit;
  end;
  if FTemLote and not FLotes_Validos then
  begin
    MensagemInforma('É necessário validar os itens de Lote'#13#10'para Finalizar a Venda.');
    if FVendaIniciada then
      AlterarLote;
    Exit;
  end;
  Result := True;
end;

procedure TFrmVendaAssistida.ValidarRI;
var
  P: TPedidoVAResumo;
  Itens: TArray<TItemRI>;
begin
  { btnVALIDAR_RIClick do 2030. }
  if not FVendaIniciada then
  begin
    MensagemInforma('Favor selecionar um pedido e iniciar a venda.');
    Beep;
    Exit;
  end;
  if not PedidoSelecionado(P) then
    Exit;
  try
    Itens := FRepoPedido.ItensRIaConferir(P.NumPed);
  except
    on E: Exception do
    begin
      MessageDlg(E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  if Length(Itens) = 0 then
  begin
    MensagemInforma('Não existem itens de retirada imediata para serem conferidos. '#13#10 +
      'Verificar rotina 203 campo "Conferir produtos no checkout".');
    Exit;
  end;
  if TFrmValidarRI.Executar(FRepoPedido, FLogin, FProdutos, FContexto.Parametros.CodFilial,
       P.NumPed, Itens) then
  begin
    FRI_Validos := True;
    Mensagem('Itens de Retirada Imediata validados.');
  end;
end;

procedure TFrmVendaAssistida.AlterarLote;
var
  P: TPedidoVAResumo;
begin
  { btnAlterarLoteClick do 2030: frmInserirLotesPedido com pnTIPOVENDA = 2 e, na volta,
    vbLotes_Validos := pbInformouTodosLotes. }
  if not FVendaIniciada then
  begin
    MensagemInforma('Favor selecionar um pedido e iniciar a venda.');
    Beep;
    Exit;
  end;
  if not PedidoSelecionado(P) then
    Exit;
  FLotes_Validos := TFrmInserirLotesPedido.Executar(FRepoPedido, P.NumPed,
    FContexto.Parametros.CodFilial);
  if FLotes_Validos then
    Mensagem('Lotes informados para todos os itens do pedido.');
end;

procedure TFrmVendaAssistida.ModificarPedido;
var
  P: TPedidoVAResumo;
begin
  { prcModificarPedido('ALTERAR') do 2030 gera o C:\LIBPEDIDO\PCMODIFICAR e abre a rotina 4136 do
    WinThor; o PDV não chama a 4136, então ficam só as guardas e o aviso. }
  if not PedidoSelecionado(P) then
  begin
    MensagemInforma('Favor selecionar um pedido para modificar.');
    Beep;
    Exit;
  end;
  if FVendaIniciada then
  begin
    MensagemInforma('Venda foi iniciada, não é permitido modificar o pedido.');
    Beep;
    Exit;
  end;
  MensagemInforma('M - Inserir / Modificar Itens'#13#13 +
    'A alteração do pedido é feita pela rotina 4136 do WinThor,'#13 +
    'que não é acionada nesta versão do PDV.');
end;

procedure TFrmVendaAssistida.LiberarParaModificar;
var
  P: TPedidoVAResumo;
begin
  { prcLiberarParaModificar do 2030: só antes de iniciar a venda; grava o arquivo
    C:\LIBPEDIDO\PCMODIFICAR.<numped> que libera o pedido para a rotina 4136 — fora desta versão. }
  if not PedidoSelecionado(P) then
  begin
    MensagemInforma('Favor selecionar um pedido para liberar.');
    Beep;
    Exit;
  end;
  if FVendaIniciada then
  begin
    MensagemInforma('Venda foi iniciada, não é permitido modificar o pedido.');
    Beep;
    Exit;
  end;
  MensagemInforma('Liberar para modificar'#13#13 +
    'A liberação do pedido para a rotina 4136 do WinThor não é feita nesta versão do PDV.');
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
  { Sem passar pelo "iniciar a venda" os requisitos do pedido ainda não foram levantados. }
  if not FVendaIniciada or (Pedido.NumPed <> FNumPedIniciado) then
    LevantarRequisitos(Pedido);
  if not RequisitosAtendidos then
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
      end
      else if ActiveControl = dbGridPedido then
      begin
        Key := 0;
        IniciarVenda;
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
    'V': ValidarRI;
    'O': btnFormaPagtoPedidoClick(Self);
    'T': AlterarLote;
    'I': btnVisualizarItensClick(Self);
    'H': AvisarIndisponivel('H', 'Acionar painel touch');
    'M': ModificarPedido;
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

procedure TFrmVendaAssistida.btnVALIDAR_RIClick(Sender: TObject);
begin
  ValidarRI;
end;

procedure TFrmVendaAssistida.btnAlterarLoteClick(Sender: TObject);
begin
  AlterarLote;
end;

procedure TFrmVendaAssistida.btnMODIFICARPEDIDOClick(Sender: TObject);
begin
  ModificarPedido;
end;

procedure TFrmVendaAssistida.LiberarParaModificar1Click(Sender: TObject);
begin
  LiberarParaModificar;
end;

procedure TFrmVendaAssistida.sbCANCELARClick(Sender: TObject);
begin
  { Nada foi gravado até o Finalizar: cancelar encerra a venda iniciada e limpa a seleção. }
  EncerrarSessao;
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
