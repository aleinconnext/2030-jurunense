unit uPDV.UI.Fechamento;

{ Fechamento da venda (tecla S na tela de venda). O .dfm é o frm00300 (Unt00300) do 2030 convertido para
  VCL padrão pelo tools/conversor-dfm: mesmos componentes, posições, fontes, legendas e teclas; fundo
  clHotLight trocado pelo azul Jurunense e logo da Jurunense no lugar do logo do fornecedor.

  Como no 2030:
    - Vl. Pago (P) recebe o valor; a forma de pagamento é a tecla F da barra de baixo
      (F1-D dinheiro, F2-CHP, F3-CAR, F4-CHV, F5-TK, F6-BK, F7-NP, F10-CRED). Enter usa a cobrança atual
      (a da venda, que aparece em destaque na barra).
    - Cada pagamento entra na grade (Cobrança, Valor, Vencimento). Quando o pago cobre o total, a venda
      é finalizada: grava no banco local e envia ao WinThor (TServicoVendaBalcao).
    - U (ou o botão Cancelar / Esc) volta para a venda sem gravar.
  Ainda não disponíveis (avisam): desconto (D), frete (F), despesas (E), F8-Flexível, F9-TEF, B, OBS, C. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.ComCtrls, Vcl.Grids,
  uPDV.Tipos, uPDV.Venda, uPDV.Repo.Cadastros, uPDV.Servico.VendaBalcao, uPDV.UI.Tema;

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
    DBGrid1: TStringGrid;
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
    FVenda: TVendaBalcao;
    FCobrancaAtual: TCobranca;
    FResultado: TResultadoVendaBalcao;
    FFinalizando: Boolean;
    FNomeCliente: string;
    procedure Preparar;
    procedure AtualizarValores;
    procedure AtualizarGrade;
    procedure DestacarCobranca;
    function Restante: Currency;
    function LerValor(AEdit: TEdit): Currency;
    procedure SelecionarCobrancaPorTecla(AIndice: Integer);
    procedure RegistrarPagamento;
    procedure Finalizar;
    procedure Cancelar;
    procedure Avisar(const ATecla, AFuncao: string);
    procedure Mensagem(const ATexto: string);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure FormShow(Sender: TObject);
    procedure edVLPAGOKeyPress(Sender: TObject; var Key: Char);
    procedure spCancelarClick(Sender: TObject);
    procedure BtnMinimizarClick(Sender: TObject);
  public
    { Abre o fechamento. Devolve True quando a venda foi finalizada (gravada); o resultado vem em AResultado. }
    class function Executar(AServico: TServicoVendaBalcao; ACadastros: TRepoCadastros;
      const AContexto: TContextoPDV; const AVenda: TVendaBalcao; const ANomeCliente: string;
      out AResultado: TResultadoVendaBalcao): Boolean;
  end;

implementation

{$R *.dfm}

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
  const AContexto: TContextoPDV; const AVenda: TVendaBalcao; const ANomeCliente: string;
  out AResultado: TResultadoVendaBalcao): Boolean;
var
  F: TFrmFechamento;
begin
  F := TFrmFechamento.Create(nil);
  try
    F.FServico := AServico;
    F.FCadastros := ACadastros;
    F.FContexto := AContexto;
    F.FVenda := AVenda;
    F.FVenda.Pagamentos := nil;
    F.FNomeCliente := ANomeCliente;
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

  { Campos de valor: só leitura, menos o Vl. Pago. }
  edVLPAGAR.ReadOnly := True;
  edVLOUTRAS.ReadOnly := True;
  edVlDespesas.ReadOnly := True;
  DBEdit1.ReadOnly := True;
  DBEdit2.ReadOnly := True;
  edPERDESC.ReadOnly := True;
  edVLTOTALPAGAR.ReadOnly := True;
  edVLTROCO.ReadOnly := True;
  edVLTROCO.TabStop := False;
  CurrencyEdit1.Visible := False; // no 2030 divide o lugar com o Vl. Pago, conforme o tipo de pagamento
  EdtMensagens.ReadOnly := True;
  EdtMensagens.TabStop := False;

  TDesenhoGrade.Configurar(DBGrid1, [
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
  edVLPAGAR.Text := FormatFloat(',0.00', FVenda.Total);
  edVLOUTRAS.Text := FormatFloat(',0.00', 0);
  edVlDespesas.Text := FormatFloat(',0.00', 0);
  DBEdit2.Text := FormatFloat(',0.00', 0);
  DBEdit1.Text := FormatFloat(',0.00', 0);
  edPERDESC.Text := FormatFloat(',0.00', 0);
  edVLTOTALPAGAR.Text := FormatFloat(',0.00', FVenda.Total);
  Troco := 0;
  for Pg in FVenda.Pagamentos do
    Troco := Troco + Pg.Troco;
  edVLTROCO.Text := FormatFloat(',0.00', Troco);
  edVLPAGO.Text := FormatFloat('0.00', Restante);
end;

procedure TFrmFechamento.AtualizarGrade;
var
  I: Integer;
begin
  if Length(FVenda.Pagamentos) = 0 then
  begin
    DBGrid1.RowCount := 2;
    DBGrid1.Rows[1].Clear;
  end
  else
    DBGrid1.RowCount := Length(FVenda.Pagamentos) + 1;
  for I := 0 to High(FVenda.Pagamentos) do
  begin
    DBGrid1.Cells[0, I + 1] := FVenda.Pagamentos[I].Descricao;
    DBGrid1.Cells[1, I + 1] := FormatFloat(',0.00', FVenda.Pagamentos[I].ValorEntregue);
    DBGrid1.Cells[2, I + 1] := FormatDateTime('dd/mm/yyyy', Date);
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
  if SameText(Cod, 'TEF') or SameText(Cod, 'Flexível') then
  begin
    Avisar(Format('F%d', [AIndice + 1]), StatusBar1.Panels[AIndice].Text);
    Exit;
  end;
  if not FCadastros.BuscarCobranca(Cod, Cob) then
  begin
    MessageDlg(Format('Cobrança %s não cadastrada no banco local (COBRANCA).', [Cod]), mtWarning, [mbOK], 0);
    Exit;
  end;
  FCobrancaAtual := Cob;
  DestacarCobranca;
  if edVLPAGO.CanFocus then
  begin
    edVLPAGO.SetFocus;
    edVLPAGO.SelectAll;
  end;
end;

procedure TFrmFechamento.RegistrarPagamento;
var
  Valor, Falta: Currency;
  Pg: TPagamentoVenda;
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
  finally
    Screen.Cursor := crDefault;
  end;
  ModalResult := mrOk;
end;

procedure TFrmFechamento.Cancelar;
begin
  if FFinalizando then
    Exit;
  ModalResult := mrCancel;
end;

procedure TFrmFechamento.Avisar(const ATecla, AFuncao: string);
begin
  MessageDlg(Format('%s - %s'#13#10'Função do 2030 ainda não disponível nesta versão do PDV.',
    [ATecla, AFuncao]), mtInformation, [mbOK], 0);
end;

procedure TFrmFechamento.edVLPAGOKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    RegistrarPagamento;
  end
  else if not (CharInSet(Key, ['0'..'9', #8]) or (Key = FormatSettings.DecimalSeparator)) then
    Key := #0; // letras ficam para os atalhos do form (KeyPreview)
end;

procedure TFrmFechamento.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Shift = [ssCtrl]) and (Key = VK_F5) then
  begin
    Key := 0;
    { Ctrl+F5 - Atualizar cobranças: volta para a cobrança da venda. }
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
    'P':
      if edVLPAGO.CanFocus then
      begin
        edVLPAGO.SetFocus;
        edVLPAGO.SelectAll;
      end;
    'V':
      MessageDlg('Teclas de atalho do fechamento (as mesmas do 2030)'#13#10#13#10 +
        '  P        valor pago (Enter confirma)'#13#10 +
        '  F1..F10  forma de pagamento (F1-D dinheiro, F3-CAR cartão...)'#13#10 +
        '  Ctrl+F5  voltar para a cobrança da venda'#13#10 +
        '  U / Esc  cancelar o fechamento e voltar para a venda'#13#10#13#10 +
        'Ainda não disponíveis: D desconto, F frete, E despesas, B dados do cliente,'#13#10 +
        '  O observação, C pesquisar preço, F8-Flexível, F9-TEF.',
        mtInformation, [mbOK], 0);
    'D': Avisar('D', 'Desconto');
    'F': Avisar('F', 'Frete');
    'E': Avisar('E', 'Despesas adicionais');
    'B': Avisar('B', 'Dados do cliente balcão');
    'O': Avisar('O', 'Observação');
    'C': Avisar('C', 'Pesquisar preço');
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

end.
