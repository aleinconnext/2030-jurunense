unit uPDV.UI.Fechamento;

{ Fechamento da venda (tecla S na tela de venda). O .dfm é o frm00300 (Unt00300) do 2030 convertido para
  VCL padrão pelo tools/conversor-dfm: mesmos componentes, posições, fontes, legendas e teclas; fundo
  clHotLight trocado pelo azul Jurunense e logo da Jurunense no lugar do logo do fornecedor.

  Como no 2030:
    - Vl. Pago (P) recebe o valor; a forma de pagamento é a tecla F da barra de baixo
      (F1-D dinheiro, F2-CHP, F3-CAR, F4-CHV, F5-TK, F6-BK, F7-NP, F10-CRED). Enter usa a cobrança atual
      (a da venda, que aparece em destaque na barra).
    - D desconto / F frete / E despesas: edits do rodapé; desconto pede senha de supervisor (frm00900).
      Não altera depois que há pagamento informado.
    - B dados do cliente balcão (CODCLI 1/2/3) via frmClienteBALCAO (em memória até a NFC-e).
    - O / &OBS observação (frmObservacao → NFSAID.OBS); C pesquisa de preço (frm00100), bloqueada por
      PARAMETRO.PERMITIPESQUISAPRECO = N.
    - Cada pagamento entra na grade (Cobrança, Valor, Vencimento). Quando o pago cobre o total, a venda
      é finalizada: grava no banco local e envia ao WinThor (TServicoVendaBalcao).
    - U (ou o botão Cancelar / Esc) volta para a venda sem gravar.
  Ainda não disponíveis (avisam): F8-Flexível, F9-TEF (cartão).
  PIX / carteira digital (CARTEIRADIGITAL=S + UTILIZAPAYMENTHUB): Payment Hub (rotina 535). }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Math, System.UITypes,
  Data.DB, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Buttons, Vcl.ComCtrls, FireDAC.Comp.Client, RxDBCtrl,
  uPDV.Tipos, uPDV.Venda, uPDV.Repo.Cadastros, uPDV.Repo.Produtos, uPDV.Servico.Login,
  uPDV.Servico.VendaBalcao, uPDV.Servico.PaymentHub, uPDV.UI.PagamentoHub, uPDV.UI.Tema;

type
  TFrmFechamento = class(TForm)
    btnFechar: TSpeedButton;
    BtnMinimizar: TSpeedButton;
    lblNomeEmpresa: TLabel;
    spCancelar: TSpeedButton;
    sbDadosBalcao: TSpeedButton;
    Shape1: TShape;
    Shape2: TShape;
    Shape3: TShape;
    Shape4: TShape;
    Shape5: TShape;
    Shape6: TShape;
    Shape7: TShape;
    Shape8: TShape;
    Shape9: TShape;
    Label4: TLabel;
    lbltaxa: TLabel;
    Label15: TLabel;
    Label19: TLabel;
    Label17: TLabel;
    Label7: TLabel;
    Label1: TLabel;
    Label18: TLabel;
    Label20: TLabel;
    Label12: TLabel;
    Label5: TLabel;
    Label6: TLabel;
    Label11: TLabel;
    Label10: TLabel;
    Label9: TLabel;
    Label21: TLabel;
    Label2: TLabel;
    Shape10: TShape;
    Label22: TLabel;
    Label16: TLabel;
    Label14: TLabel;
    Label3: TLabel;
    Label23: TLabel;
    sbObservacao: TSpeedButton;
    Label13: TLabel;
    dbchkNFPaulista: TCheckBox;
    Panel4: TPanel;
    EdtMensagens: TEdit;
    Panel2: TPanel;
    StatusBar1: TStatusBar;
    Panel3: TPanel;
    stbCLIENTE: TStatusBar;
    edVLPAGO: TEdit;
    edVLTROCO: TEdit;
    edVLPAGAR: TEdit;
    DBGrid1: TRxDBGrid;
    CurrencyEdit1: TEdit;
    edVLOUTRAS: TEdit;
    edPERDESC: TEdit;
    edVLTOTALPAGAR: TEdit;
    DBEdit1: TEdit;
    DBEdit2: TEdit;
    edVlDespesas: TEdit;
    scbxLogoPCSistemas: TScrollBox;
    Image1: TImage;
  private
    FContexto: TContextoPDV;
    FServico: TServicoVendaBalcao;
    FCadastros: TRepoCadastros;
    FProdutos: TRepoProdutos;
    FLogin: TServicoLogin;
    FVenda: TVendaBalcao;
    FCobrancaAtual: TCobranca;
    FResultado: TResultadoVendaBalcao;
    FMemPagto: TFDMemTable;
    FFinalizando: Boolean;
    FNomeCliente: string;
    FValorObrigaCpf: Currency;
    FAplicandoRodape: Boolean;
    procedure Preparar;
    procedure AtualizarValores;
    procedure AtualizarGrade;
    procedure DestacarCobranca;
    function Restante: Currency;
    function LerValor(AEdit: TEdit): Currency;
    function TemPagamento: Boolean;
    procedure SelecionarCobrancaPorTecla(AIndice: Integer);
    procedure RegistrarPagamento;
    procedure Finalizar;
    procedure Cancelar;
    procedure Avisar(const ATecla, AFuncao: string);
    procedure Mensagem(const ATexto: string);
    procedure FocarPago;
    procedure EditarDesconto;
    procedure EditarFrete;
    procedure EditarDespesas;
    procedure DadosClienteBalcao;
    procedure EditarObservacao;
    procedure PesquisarPreco;
    function ConfirmarDesconto(AValor: Currency; APerc: Double): Boolean;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure FormShow(Sender: TObject);
    procedure edVLPAGOKeyPress(Sender: TObject; var Key: Char);
    procedure RodapeKeyPress(Sender: TObject; var Key: Char);
    procedure DBEdit1Exit(Sender: TObject);
    procedure edPERDESCExit(Sender: TObject);
    procedure DBEdit2Exit(Sender: TObject);
    procedure edVlDespesasExit(Sender: TObject);
    procedure spCancelarClick(Sender: TObject);
    procedure BtnMinimizarClick(Sender: TObject);
    procedure sbDadosBalcaoClick(Sender: TObject);
    procedure sbObservacaoClick(Sender: TObject);
  public
    { Abre o fechamento. Devolve True quando a venda foi finalizada (gravada); o resultado vem em AResultado. }
    class function Executar(AServico: TServicoVendaBalcao; ACadastros: TRepoCadastros;
      AProdutos: TRepoProdutos; ALogin: TServicoLogin; const AContexto: TContextoPDV;
      const AVenda: TVendaBalcao; const ANomeCliente: string; AValorObrigaCpf: Currency;
      out AResultado: TResultadoVendaBalcao): Boolean;
  end;

implementation

{$R *.dfm}

uses
  uPDV.UI.Autorizacao, uPDV.UI.ClienteBalcao, uPDV.UI.Observacao, uPDV.UI.PesquisaPreco;

{ Ordem das teclas F da StatusBar1 do frm00300 (F1-D ... F10-CRED). }
function CodCobDoPainel(const ATexto: string): string;
var
  P: Integer;
begin
  P := Pos('-', ATexto);
  if P > 0 then
    Result := Trim(Copy(ATexto, P + 1, MaxInt))
  else
    Result := '';
end;

class function TFrmFechamento.Executar(AServico: TServicoVendaBalcao; ACadastros: TRepoCadastros;
  AProdutos: TRepoProdutos; ALogin: TServicoLogin; const AContexto: TContextoPDV;
  const AVenda: TVendaBalcao; const ANomeCliente: string; AValorObrigaCpf: Currency;
  out AResultado: TResultadoVendaBalcao): Boolean;
var
  F: TFrmFechamento;
begin
  F := TFrmFechamento.Create(nil);
  try
    F.FServico := AServico;
    F.FCadastros := ACadastros;
    F.FProdutos := AProdutos;
    F.FLogin := ALogin;
    F.FContexto := AContexto;
    F.FVenda := AVenda;
    F.FVenda.Pagamentos := nil;
    F.FNomeCliente := ANomeCliente;
    F.FValorObrigaCpf := AValorObrigaCpf;
    F.Preparar;
    Result := F.ShowModal = mrOk;
    AResultado := F.FResultado;
  finally
    F.Free;
  end;
end;

procedure TFrmFechamento.Preparar;
begin
  OnKeyDown := FormKeyDown;
  OnKeyPress := FormKeyPress;
  OnShow := FormShow;
  edVLPAGO.OnKeyPress := edVLPAGOKeyPress;
  spCancelar.OnClick := spCancelarClick;
  btnFechar.OnClick := spCancelarClick;
  BtnMinimizar.OnClick := BtnMinimizarClick;
  sbDadosBalcao.OnClick := sbDadosBalcaoClick;
  sbObservacao.OnClick := sbObservacaoClick;

  { Subtotal e total: só leitura. Rodapé (D/F/E) editável nos exits. }
  edVLPAGAR.ReadOnly := True;
  edVLOUTRAS.ReadOnly := True;
  edVLTOTALPAGAR.ReadOnly := True;
  edVLTROCO.ReadOnly := True;
  edVLTROCO.TabStop := False;
  CurrencyEdit1.Visible := False;
  EdtMensagens.ReadOnly := True;
  EdtMensagens.TabStop := False;

  DBEdit1.OnExit := DBEdit1Exit;
  DBEdit1.OnKeyPress := RodapeKeyPress;
  edPERDESC.OnExit := edPERDESCExit;
  edPERDESC.OnKeyPress := RodapeKeyPress;
  DBEdit2.OnExit := DBEdit2Exit;
  DBEdit2.OnKeyPress := RodapeKeyPress;
  edVlDespesas.OnExit := edVlDespesasExit;
  edVlDespesas.OnKeyPress := RodapeKeyPress;

  FMemPagto := TDesenhoGrade.Configurar(DBGrid1, [
    Coluna('lkCOBRANCA', 'Cobrança', 300),
    Coluna('VLAUX', 'Valor', 130, taRightJustify),
    Coluna('DTVENC', 'Vencimento', 106, taCenter)]);

  stbCLIENTE.Panels[0].Text := 'Dados Cliente :';
  stbCLIENTE.Panels[2].Text := Format('%d - %s', [FVenda.CodCli, FNomeCliente]);

  if not FCadastros.BuscarCobranca(FVenda.CodCob, FCobrancaAtual) then
  begin
    FCobrancaAtual.CodCob := FVenda.CodCob;
    FCobrancaAtual.Descricao := FVenda.CodCob;
  end;
  DestacarCobranca;
  AtualizarValores;
  AtualizarGrade;
end;

procedure TFrmFechamento.FormShow(Sender: TObject);
begin
  FocarPago;
end;

procedure TFrmFechamento.FocarPago;
begin
  if edVLPAGO.CanFocus then
  begin
    edVLPAGO.SetFocus;
    edVLPAGO.SelectAll;
  end;
end;

function TFrmFechamento.Restante: Currency;
begin
  Result := FVenda.Total - FVenda.TotalPago;
  if Result < 0 then
    Result := 0;
end;

function TFrmFechamento.TemPagamento: Boolean;
begin
  Result := Length(FVenda.Pagamentos) > 0;
end;

function TFrmFechamento.LerValor(AEdit: TEdit): Currency;
var
  S: string;
begin
  S := StringReplace(Trim(AEdit.Text), FormatSettings.ThousandSeparator, '', [rfReplaceAll]);
  Result := StrToCurrDef(S, 0);
end;

procedure TFrmFechamento.AtualizarValores;
var
  Troco: Currency;
  Pg: TPagamentoVenda;
begin
  FAplicandoRodape := True;
  try
    edVLPAGAR.Text := FormatFloat(',0.00', FVenda.SubtotalItens);
    edVLOUTRAS.Text := FormatFloat(',0.00', 0);
    edVlDespesas.Text := FormatFloat(',0.00', FVenda.VlDespesas);
    DBEdit2.Text := FormatFloat(',0.00', FVenda.VlFrete);
    DBEdit1.Text := FormatFloat(',0.00', FVenda.VlDesconto);
    edPERDESC.Text := FormatFloat(',0.00', FVenda.PerDesc);
    edVLTOTALPAGAR.Text := FormatFloat(',0.00', FVenda.Total);
    Troco := 0;
    for Pg in FVenda.Pagamentos do
      Troco := Troco + Pg.Troco;
    edVLTROCO.Text := FormatFloat(',0.00', Troco);
    edVLPAGO.Text := FormatFloat('0.00', Restante);
  finally
    FAplicandoRodape := False;
  end;
end;

procedure TFrmFechamento.AtualizarGrade;
var
  I: Integer;
begin
  LimparGrade(DBGrid1);
  if Length(FVenda.Pagamentos) = 0 then
    Exit;
  FMemPagto.DisableControls;
  try
    for I := 0 to High(FVenda.Pagamentos) do
    begin
      FMemPagto.Append;
      FMemPagto.FieldByName('lkCOBRANCA').AsString := FVenda.Pagamentos[I].Descricao;
      FMemPagto.FieldByName('VLAUX').AsString := FormatFloat(',0.00', FVenda.Pagamentos[I].ValorEntregue);
      FMemPagto.FieldByName('DTVENC').AsString := FormatDateTime('dd/mm/yyyy', Date);
      FMemPagto.Post;
    end;
    FMemPagto.First;
  finally
    FMemPagto.EnableControls;
  end;
end;

procedure TFrmFechamento.DestacarCobranca;
var
  I: Integer;
begin
  Label12.Caption := 'Vl. Pago';
  for I := 0 to StatusBar1.Panels.Count - 1 do
    if SameText(CodCobDoPainel(StatusBar1.Panels[I].Text), FCobrancaAtual.CodCob) then
      StatusBar1.Panels[I].Bevel := pbRaised
    else
      StatusBar1.Panels[I].Bevel := pbLowered;
  Mensagem(Format('Cobrança: %s - %s', [FCobrancaAtual.CodCob, FCobrancaAtual.Descricao]));
end;

procedure TFrmFechamento.Mensagem(const ATexto: string);
begin
  EdtMensagens.Text := ATexto;
  EdtMensagens.Update;
end;

procedure TFrmFechamento.SelecionarCobrancaPorTecla(AIndice: Integer);
var
  Cod: string;
  Cob: TCobranca;
begin
  if (AIndice < 0) or (AIndice >= StatusBar1.Panels.Count) then
    Exit;
  Cod := CodCobDoPainel(StatusBar1.Panels[AIndice].Text);
  if SameText(Cod, 'Flexível') then
  begin
    Avisar(Format('F%d', [AIndice + 1]), StatusBar1.Panels[AIndice].Text);
    Exit;
  end;
  { F9-TEF no 2030 é pinpad; com Payment Hub (535) a tecla seleciona CODCOB PIX / carteira digital. }
  if SameText(Cod, 'TEF') then
  begin
    if FContexto.Parametros.UtilizaPaymentHub and FCadastros.BuscarCobranca('PIX', Cob) and
      Cob.CarteiraDigital then
      Cod := 'PIX'
    else
    begin
      Avisar(Format('F%d', [AIndice + 1]), StatusBar1.Panels[AIndice].Text);
      Exit;
    end;
  end;
  if not FCadastros.BuscarCobranca(Cod, Cob) then
  begin
    MessageDlg(Format('Cobrança %s não cadastrada no banco local (COBRANCA).', [Cod]), mtWarning, [mbOK], 0);
    Exit;
  end;
  FCobrancaAtual := Cob;
  DestacarCobranca;
  FocarPago;
end;

procedure TFrmFechamento.RegistrarPagamento;
var
  Valor, Falta: Currency;
  Pg: TPagamentoVenda;
  HubRes: TResultadoPagHub;
  ValorHub: Currency;
begin
  if FFinalizando then
    Exit;
  Valor := LerValor(edVLPAGO);
  Falta := Restante;
  if Valor <= 0 then
    Exit;
  if (Valor > Falta) and (FCobrancaAtual.CodCob <> 'D') then
  begin
    MessageDlg('Só o pagamento em dinheiro pode ser maior que o valor a pagar (troco).', mtWarning, [mbOK], 0);
    edVLPAGO.SelectAll;
    Exit;
  end;

  { PIX / carteira digital via Payment Hub (535). }
  if FCobrancaAtual.CarteiraDigital then
  begin
    if not FContexto.Parametros.UtilizaPaymentHub then
    begin
      MessageDlg(TServicoPaymentHub.MensagemHubDesligado, mtWarning, [mbOK], 0);
      Exit;
    end;
    if not TServicoPaymentHub.HubPronto(FContexto.Parametros) then
    begin
      MessageDlg(
        'Filial não está com "Utiliza Payment Hub=Sim" e credenciais válidas na rotina 535.',
        mtWarning, [mbOK], 0);
      Exit;
    end;
    if Valor > Falta then
      ValorHub := Falta
    else
      ValorHub := Valor;
    if not TFrmPagamentoHub.Executar(FContexto.Parametros, ValorHub,
      FCobrancaAtual.NomeCarteiraDigital, HubRes) then
      Exit;
    Pg := Default(TPagamentoVenda);
    Pg.CodCob := FCobrancaAtual.CodCob;
    Pg.Descricao := FCobrancaAtual.Descricao;
    Pg.CodCobSefaz := FCobrancaAtual.CodCobSefaz;
    if Pg.CodCobSefaz = '' then
      Pg.CodCobSefaz := '17';
    Pg.Valor := ValorHub;
    Pg.ValorEntregue := ValorHub;
    Pg.CarteiraDigital := True;
    Pg.NsuPagDigital := HubRes.Nsu;
    Pg.NumTransPagDigital := HubRes.ProcessorTransactionId;
    if Pg.NumTransPagDigital = '' then
      Pg.NumTransPagDigital := HubRes.TransactionId;
    Pg.ProcessadorTransPagDigital := HubRes.Processador;
    Pg.NomeCarteiraDigital := HubRes.NomeCarteira;
    if Pg.NomeCarteiraDigital = '' then
      Pg.NomeCarteiraDigital := FCobrancaAtual.NomeCarteiraDigital;
    FVenda.Pagamentos := FVenda.Pagamentos + [Pg];
    AtualizarGrade;
    AtualizarValores;
    if Restante <= 0 then
      Finalizar
    else
      edVLPAGO.SelectAll;
    Exit;
  end;

  Pg := Default(TPagamentoVenda);
  Pg.CodCob := FCobrancaAtual.CodCob;
  Pg.Descricao := FCobrancaAtual.Descricao;
  Pg.CodCobSefaz := FCobrancaAtual.CodCobSefaz;
  Pg.ValorEntregue := Valor;
  if Valor > Falta then
  begin
    Pg.Valor := Falta;
    Pg.Troco := Valor - Falta;
  end
  else
    Pg.Valor := Valor;
  FVenda.Pagamentos := FVenda.Pagamentos + [Pg];
  AtualizarGrade;
  AtualizarValores;
  if Restante <= 0 then
    Finalizar
  else
    edVLPAGO.SelectAll;
end;

procedure TFrmFechamento.Finalizar;
begin
  FFinalizando := True;
  Screen.Cursor := crHourGlass;
  try
    Mensagem('Finalizando Venda.');
    try
      FResultado := FServico.Finalizar(FContexto, FVenda);
    except
      on E: Exception do
      begin
        Screen.Cursor := crDefault;
        FFinalizando := False;
        FVenda.Pagamentos := nil;
        AtualizarGrade;
        AtualizarValores;
        Mensagem('A venda não foi gravada.');
        MessageDlg('Não foi possível gravar a venda no banco local:'#13#10 + E.Message, mtError, [mbOK], 0);
        Exit;
      end;
    end;
    if FResultado.EnviadaWinThor then
      Mensagem(Format('Venda gravada. Cupom %d enviado ao WinThor (transação %d).',
        [FResultado.NumNota, FResultado.NumTransVenda]))
    else
      Mensagem(Format('Venda gravada no caixa. Cupom %d (off-line).', [FResultado.NumNota]));
    if FResultado.NFCe.Autorizada then
      Mensagem(Format('NFC-e autorizada. Chave %s', [FResultado.NFCe.Chave]))
    else if FResultado.NFCe.TentouEmitir or (Trim(FResultado.NFCe.Mensagem) <> '') then
      Mensagem('NFC-e: ' + FResultado.NFCe.Mensagem);
  finally
    Screen.Cursor := crDefault;
  end;
  ModalResult := mrOk;
end;

procedure TFrmFechamento.Cancelar;
var
  Hub: TServicoPaymentHub;
  Pg: TPagamentoVenda;
begin
  if FFinalizando then
    Exit;
  { Estorna PIX já aprovados nesta tela antes de descartar o fechamento. }
  Hub := nil;
  for Pg in FVenda.Pagamentos do
    if Pg.CarteiraDigital and (Trim(Pg.NumTransPagDigital) <> '') then
    begin
      if Hub = nil then
        Hub := TServicoPaymentHub.Create;
      try
        Hub.Estornar(FContexto.Parametros, Pg.NumTransPagDigital, Pg.NsuPagDigital,
          Pg.ProcessadorTransPagDigital);
      except
        { Melhor esforço. }
      end;
    end;
  Hub.Free;
  ModalResult := mrCancel;
end;

procedure TFrmFechamento.Avisar(const ATecla, AFuncao: string);
begin
  MessageDlg(Format('%s - %s'#13#10'Função do 2030 ainda não disponível nesta versão do PDV.',
    [ATecla, AFuncao]), mtInformation, [mbOK], 0);
end;

function TFrmFechamento.ConfirmarDesconto(AValor: Currency; APerc: Double): Boolean;
var
  CodAuth: Integer;
begin
  Result := False;
  if AValor < 0 then
  begin
    MensagemInforma('Desconto Inválido');
    Exit;
  end;
  if AValor > FVenda.SubtotalItens then
  begin
    MensagemInforma('Desconto Inválido');
    Exit;
  end;
  if (AValor = 0) and (APerc = 0) then
  begin
    FVenda.VlDesconto := 0;
    FVenda.PerDesc := 0;
    FVenda.CodFuncLibDesc := 0;
    Result := True;
    Exit;
  end;
  { Tfrm00900 no DBEdit1Exit / edPERDESCExit do 2030. }
  if not TFrmAutorizacao.SolicitarPermissao(FLogin, 'Desconto', CodAuth) then
    Exit;
  FVenda.VlDesconto := AValor;
  FVenda.PerDesc := APerc;
  FVenda.CodFuncLibDesc := CodAuth;
  Result := True;
end;

procedure TFrmFechamento.EditarDesconto;
begin
  if TemPagamento then
  begin
    MensagemInforma('Não é possível alterar o valor do desconto. A forma de pagto foi informada.');
    Exit;
  end;
  if DBEdit1.CanFocus then
  begin
    DBEdit1.SetFocus;
    DBEdit1.SelectAll;
  end;
end;

procedure TFrmFechamento.EditarFrete;
begin
  if TemPagamento then
  begin
    MensagemInforma('Não é possível alterar o valor do frete. A forma de pagto foi informada.');
    Exit;
  end;
  if DBEdit2.CanFocus then
  begin
    DBEdit2.SetFocus;
    DBEdit2.SelectAll;
  end;
end;

procedure TFrmFechamento.EditarDespesas;
begin
  if TemPagamento then
  begin
    MensagemInforma('Não é possível alterar o valor de Outras Desp. A forma de pagto foi informada.');
    Exit;
  end;
  if edVlDespesas.CanFocus then
  begin
    edVlDespesas.SetFocus;
    edVlDespesas.SelectAll;
  end;
end;

procedure TFrmFechamento.DadosClienteBalcao;
begin
  if TFrmClienteBalcao.InformarCPF_Balcao(FVenda.CodCli, FVenda.Total, FValorObrigaCpf,
    FVenda.Consumidor) then
  begin
    if FVenda.Consumidor.Informado then
      stbCLIENTE.Panels[2].Text := Format('%d - %s', [FVenda.CodCli, FVenda.Consumidor.Cliente]);
  end;
end;

procedure TFrmFechamento.EditarObservacao;
var
  Texto: string;
begin
  Texto := FVenda.Obs;
  if TFrmObservacao.Executar(Texto) then
    FVenda.Obs := Texto;
end;

procedure TFrmFechamento.PesquisarPreco;
begin
  if FProdutos.ParametrosPesquisa.PermitePesquisaPreco = 'N' then
  begin
    MensagemInforma('Não é permitido pesquisar preço.');
    Exit;
  end;
  TFrmPesquisaPreco.Executar(FProdutos, FContexto.Parametros.CodFilial);
end;

procedure TFrmFechamento.DBEdit1Exit(Sender: TObject);
var
  Valor, Perc: Currency;
  Sub: Currency;
begin
  if FAplicandoRodape or FFinalizando then
    Exit;
  Valor := LerValor(DBEdit1);
  Sub := FVenda.SubtotalItens;
  if Sub > 0 then
    Perc := SimpleRoundTo(Valor * 100 / Sub, -2)
  else
    Perc := 0;
  if not ConfirmarDesconto(Valor, Perc) then
  begin
    FAplicandoRodape := True;
    try
      DBEdit1.Text := FormatFloat(',0.00', FVenda.VlDesconto);
    finally
      FAplicandoRodape := False;
    end;
    if DBEdit1.CanFocus then
      DBEdit1.SetFocus;
    Exit;
  end;
  AtualizarValores;
  FocarPago;
end;

procedure TFrmFechamento.edPERDESCExit(Sender: TObject);
var
  Perc, Valor: Currency;
begin
  if FAplicandoRodape or FFinalizando then
    Exit;
  Perc := LerValor(edPERDESC);
  if Perc < 0 then
  begin
    MensagemInforma('Desconto Inválido');
    edPERDESC.Text := FormatFloat(',0.00', FVenda.PerDesc);
    if edPERDESC.CanFocus then
      edPERDESC.SetFocus;
    Exit;
  end;
  Valor := ArredondaValor(FVenda.SubtotalItens * Perc / 100);
  if not ConfirmarDesconto(Valor, Perc) then
  begin
    FAplicandoRodape := True;
    try
      edPERDESC.Text := FormatFloat(',0.00', FVenda.PerDesc);
    finally
      FAplicandoRodape := False;
    end;
    if edPERDESC.CanFocus then
      edPERDESC.SetFocus;
    Exit;
  end;
  AtualizarValores;
  FocarPago;
end;

procedure TFrmFechamento.DBEdit2Exit(Sender: TObject);
var
  Valor: Currency;
begin
  if FAplicandoRodape or FFinalizando then
    Exit;
  Valor := LerValor(DBEdit2);
  if Valor < 0 then
  begin
    MensagemInforma('Frete Inválido');
    DBEdit2.Text := FormatFloat(',0.00', FVenda.VlFrete);
    if DBEdit2.CanFocus then
      DBEdit2.SetFocus;
    Exit;
  end;
  FVenda.VlFrete := Valor;
  AtualizarValores;
  FocarPago;
end;

procedure TFrmFechamento.edVlDespesasExit(Sender: TObject);
var
  Valor: Currency;
begin
  if FAplicandoRodape or FFinalizando then
    Exit;
  Valor := LerValor(edVlDespesas);
  if Valor < 0 then
  begin
    MensagemInforma('Despesa Inválida');
    edVlDespesas.Text := FormatFloat(',0.00', FVenda.VlDespesas);
    if edVlDespesas.CanFocus then
      edVlDespesas.SetFocus;
    Exit;
  end;
  FVenda.VlDespesas := Valor;
  AtualizarValores;
  FocarPago;
end;

procedure TFrmFechamento.RodapeKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    PostMessage(Handle, WM_NEXTDLGCTL, 0, 0);
  end
  else if not (CharInSet(Key, ['0'..'9', #8]) or (Key = FormatSettings.DecimalSeparator)) then
    Key := #0;
end;

procedure TFrmFechamento.edVLPAGOKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    RegistrarPagamento;
  end
  else if not (CharInSet(Key, ['0'..'9', #8]) or (Key = FormatSettings.DecimalSeparator)) then
    Key := #0;
end;

procedure TFrmFechamento.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Shift = [ssCtrl]) and (Key = VK_F5) then
  begin
    Key := 0;
    if FCadastros.BuscarCobranca(FVenda.CodCob, FCobrancaAtual) then
      DestacarCobranca;
    Exit;
  end;
  if Shift <> [] then
    Exit;
  case Key of
    VK_F1..VK_F10:
      begin
        SelecionarCobrancaPorTecla(Key - VK_F1);
        Key := 0;
      end;
    VK_ESCAPE:
      begin
        Key := 0;
        Cancelar;
      end;
  end;
end;

procedure TFrmFechamento.FormKeyPress(Sender: TObject; var Key: Char);
begin
  case UpCase(Key) of
    'U': Cancelar;
    'P': FocarPago;
    'V':
      MessageDlg('Teclas de atalho do fechamento (as mesmas do 2030)'#13#10#13#10 +
        '  P        valor pago (Enter confirma)'#13#10 +
        '  F1..F10  forma de pagamento (F1-D dinheiro, F3-CAR cartão...)'#13#10 +
        '  D        desconto (pede senha de supervisor)'#13#10 +
        '  F        frete'#13#10 +
        '  E        despesas adicionais'#13#10 +
        '  B        dados do cliente balcão (CODCLI 1/2/3)'#13#10 +
        '  O        observação da nota'#13#10 +
        '  C        pesquisar preço'#13#10 +
        '  Ctrl+F5  voltar para a cobrança da venda'#13#10 +
        '  U / Esc  cancelar o fechamento e voltar para a venda'#13#10#13#10 +
        'Ainda não disponíveis: F8-Flexível, F9-TEF.',
        mtInformation, [mbOK], 0);
    'D': EditarDesconto;
    'F': EditarFrete;
    'E': EditarDespesas;
    'B': DadosClienteBalcao;
    'O': EditarObservacao;
    'C': PesquisarPreco;
  else
    Exit;
  end;
  Key := #0;
end;

procedure TFrmFechamento.spCancelarClick(Sender: TObject);
begin
  Cancelar;
end;

procedure TFrmFechamento.BtnMinimizarClick(Sender: TObject);
begin
  Application.Minimize;
end;

procedure TFrmFechamento.sbDadosBalcaoClick(Sender: TObject);
begin
  DadosClienteBalcao;
end;

procedure TFrmFechamento.sbObservacaoClick(Sender: TObject);
begin
  EditarObservacao;
end;

end.
