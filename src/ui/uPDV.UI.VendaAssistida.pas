unit uPDV.UI.VendaAssistida;

{ Venda assistida (PoC, etapa 6): lista os pedidos TV7 pendentes e fatura o selecionado.
  Pagamento (TEF/dinheiro) e emissão da NFC-e entram nas etapas 4 e 5; por enquanto o
  número da NFC-e e a cobrança são informados manualmente, para testar o faturamento em homologação. }

interface

uses
  System.SysUtils, System.Classes, System.UITypes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.Grids,
  Vcl.Dialogs, Winapi.Windows,
  uPDV.Tipos, uPDV.Config, uPDV.Conexoes, uPDV.Repo.Operador, uPDV.Servico.VendaAssistida;

type
  TFrmVendaAssistida = class(TForm)
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    FContexto: TContextoPDV;
    FServico: TServicoVendaAssistida;
    FPedidos: TPedidosVAResumo;
    grdPedidos: TStringGrid;
    edtCodCob: TEdit;
    edtNumCupom: TEdit;
    btnAtualizar: TButton;
    btnFaturar: TButton;
    btnFechar: TButton;
    procedure Montar;
    procedure Carregar;
    procedure AtualizarClick(Sender: TObject);
    procedure FaturarClick(Sender: TObject);
    function PedidoSelecionado(out APedido: TPedidoVAResumo): Boolean;
  public
    destructor Destroy; override;
    class procedure Executar(AConfig: TPDVConfig; AConexoes: TConexoes; const AContexto: TContextoPDV);
  end;

implementation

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

  F := TFrmVendaAssistida.CreateNew(nil);
  try
    F.FConfig := AConfig;
    F.FConexoes := AConexoes;
    F.FContexto := AContexto;
    F.FServico := TServicoVendaAssistida.Create(AConexoes);
    F.Montar;
    F.Carregar;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

destructor TFrmVendaAssistida.Destroy;
begin
  FServico.Free;
  inherited;
end;

procedure TFrmVendaAssistida.Montar;

  function Rotulo(const ATexto: string; ALeft, ATop: Integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := Self;
    Result.Caption := ATexto;
    Result.SetBounds(ALeft, ATop, 150, 20);
  end;

  function Botao(const ACaption: string; ALeft: Integer): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Self;
    Result.Caption := ACaption;
    Result.SetBounds(ALeft, 420, 130, 32);
  end;

begin
  Caption := 'Venda assistida - pedidos aguardando o caixa';
  Position := poScreenCenter;
  ClientWidth := 760;
  ClientHeight := 470;

  grdPedidos := TStringGrid.Create(Self);
  grdPedidos.Parent := Self;
  grdPedidos.SetBounds(16, 16, 728, 320);
  grdPedidos.ColCount := 5;
  grdPedidos.FixedCols := 0;
  grdPedidos.RowCount := 2;
  grdPedidos.Options := grdPedidos.Options + [goRowSelect] - [goEditing];
  grdPedidos.Cells[0, 0] := 'Pedido';
  grdPedidos.Cells[1, 0] := 'Data';
  grdPedidos.Cells[2, 0] := 'Cliente';
  grdPedidos.Cells[3, 0] := 'RCA';
  grdPedidos.Cells[4, 0] := 'Valor';
  grdPedidos.ColWidths[0] := 120;
  grdPedidos.ColWidths[1] := 120;
  grdPedidos.ColWidths[2] := 160;
  grdPedidos.ColWidths[3] := 100;
  grdPedidos.ColWidths[4] := 150;

  Rotulo('Cobrança (CODCOB)', 16, 350);
  edtCodCob := TEdit.Create(Self);
  edtCodCob.Parent := Self;
  edtCodCob.SetBounds(16, 370, 150, 24);
  edtCodCob.CharCase := ecUpperCase;

  Rotulo('Nº da NFC-e (RI)', 184, 350);
  edtNumCupom := TEdit.Create(Self);
  edtNumCupom.Parent := Self;
  edtNumCupom.NumbersOnly := True;
  edtNumCupom.SetBounds(184, 370, 150, 24);

  btnAtualizar := Botao('&Atualizar lista', 16);
  btnAtualizar.OnClick := AtualizarClick;

  btnFaturar := Botao('&Faturar pedido', 152);
  btnFaturar.OnClick := FaturarClick;

  btnFechar := Botao('&Fechar', 614);
  btnFechar.Cancel := True;
  btnFechar.ModalResult := mrCancel;
end;

procedure TFrmVendaAssistida.Carregar;
var
  I: Integer;
begin
  FPedidos := FServico.ListarPendentes(FContexto, FConfig.DiasPedidosVA);
  if Length(FPedidos) = 0 then
  begin
    grdPedidos.RowCount := 2;
    grdPedidos.Rows[1].Clear;
    Exit;
  end;
  grdPedidos.RowCount := Length(FPedidos) + 1;
  for I := 0 to High(FPedidos) do
  begin
    grdPedidos.Cells[0, I + 1] := IntToStr(FPedidos[I].NumPed);
    grdPedidos.Cells[1, I + 1] := DateToStr(FPedidos[I].Data);
    grdPedidos.Cells[2, I + 1] := IntToStr(FPedidos[I].CodCli);
    grdPedidos.Cells[3, I + 1] := IntToStr(FPedidos[I].CodUsur);
    grdPedidos.Cells[4, I + 1] := FormatFloat('#,##0.00', FPedidos[I].VlTotal);
  end;
end;

function TFrmVendaAssistida.PedidoSelecionado(out APedido: TPedidoVAResumo): Boolean;
var
  Linha: Integer;
begin
  Linha := grdPedidos.Row - 1;
  Result := (Linha >= 0) and (Linha <= High(FPedidos));
  if Result then
    APedido := FPedidos[Linha];
end;

procedure TFrmVendaAssistida.AtualizarClick(Sender: TObject);
begin
  Carregar;
end;

procedure TFrmVendaAssistida.FaturarClick(Sender: TObject);
var
  Pedido: TPedidoVAResumo;
  Dados: TDadosFaturamentoVA;
  Res: TResultadoFaturamentoVA;
  RepoOp: TRepoOperador;
  NumCupom: Int64;
begin
  if not PedidoSelecionado(Pedido) then
  begin
    MessageDlg('Selecione um pedido.', mtWarning, [mbOK], 0);
    Exit;
  end;
  if Trim(edtCodCob.Text) = '' then
  begin
    MessageDlg('Informe a cobrança.', mtWarning, [mbOK], 0);
    edtCodCob.SetFocus;
    Exit;
  end;
  if not TryStrToInt64(Trim(edtNumCupom.Text), NumCupom) then
    NumCupom := 0;

  if MessageDlg(Format('Faturar o pedido %d (R$ %s)?',
       [Pedido.NumPed, FormatFloat('#,##0.00', Pedido.VlTotal)]),
       mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  Dados := Default(TDadosFaturamentoVA);
  Dados.NumPed := Pedido.NumPed;
  Dados.CodFuncOperador := FContexto.Operador.CodFunc;
  Dados.NumCheckout := FContexto.Parametros.NumCx;
  Dados.NumCaixaFiscal := FContexto.Parametros.NumCxFiscal;
  Dados.CodCob := Trim(edtCodCob.Text);
  Dados.NumCupom := NumCupom;

  RepoOp := TRepoOperador.Create(FConexoes);
  try
    Dados.NomeGuerraOperador := RepoOp.NomeGuerraWinThor(FContexto.Operador.CodFunc);
  finally
    RepoOp.Free;
  end;

  Screen.Cursor := crHourGlass;
  try
    try
      Res := FServico.Faturar(FContexto, Dados);
      Screen.Cursor := crDefault;
      MessageDlg(Format('Pedido faturado.'#13#10'TV8: %d   Transação: %d   Carga: %d'#13#10'%s',
        [Res.NumPedTV8, Res.NumTransVendaTV8, Res.NumCar, Res.Mensagem]),
        mtInformation, [mbOK], 0);
    except
      on E: EPDVErro do
      begin
        Screen.Cursor := crDefault;
        MessageDlg(E.Message, mtError, [mbOK], 0);
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  Carregar;
end;

end.
