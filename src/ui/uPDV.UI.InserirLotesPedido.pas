unit uPDV.UI.InserirLotesPedido;

{ T - Selecionar Lotes do Pedido (frmInserirLotesPedido / ufrmInserirLotesPedido). O .dfm vem do conversor
  (tools/conversor-dfm) a partir do DFM do v36: mesmas posições, grupos e legendas; a moldura
  TWallpaperRotinaPC virou TPanel com a faixa azul Jurunense e os três TcxGrid (DevExpress) viraram
  TRxDBGrid com as mesmas colunas, títulos e larguras (ver docs/REGRAS-UI.md).

  Como no 2030 (fontes\untInserirLotesPedido.pas, corpo stub no v36), com pnTIPOVENDA = 2 (venda assistida):
    - "Produtos com Lotes": itens 'RI' do pedido cujo produto tem PCPRODUT.ESTOQUEPORLOTE = 'S';
    - "Lotes": lotes do produto selecionado na filial de retirada (PCLOTE, quantidade livre = QT - QTRESERV);
    - duplo clique (ou Enter) na grade de lotes inclui ou cancela o lote do item: grava
      PCPEDI.NUMLOTE/CODAGREGACAO e reserva/libera PCLOTE.QTRESERV;
    - "Lotes Selecionados": o que já está vinculado ao pedido (PCPEDI.NUMLOTE preenchido);
    - "Confirmar" só fecha com todos os itens com lote informado (validarQuantidadeLoteComQtPedida);
    - "Cancelar" limpa todos os lotes informados no pedido.
  O orçamento (pnTIPOVENDA 1) e o item avulso (3) do 2030 estão fora do escopo deste PDV. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics, Vcl.Controls,
  Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Data.DB, FireDAC.Comp.Client,
  RxDBCtrl, uPDV.Repo.PedidoVA, uPDV.UI.Tema;

const
  { frmInserirLotesPedido.pnTIPOVENDA: 1 = orçamento, 2 = venda assistida, 3 = item avulso. }
  TIPOVENDA_VENDA_ASSISTIDA = 2;

type
  TFrmInserirLotesPedido = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    Label1: TLabel;
    GroupBox1: TGroupBox;
    cxGridEndereco: TRxDBGrid;
    GroupBox2: TGroupBox;
    cxGrid1: TRxDBGrid;
    btnConfirmar: TButton;
    GroupBox3: TGroupBox;
    cxGrid2: TRxDBGrid;
    btnCancelar: TButton;
  private
    FRepo: TRepoPedidoVA;
    FNumPed: Int64;
    FCodFilial: string;
    FInformouTodosLotes: Boolean;
    FProdutos: TArray<TProdutoComLote>;
    FLotes: TArray<TLoteProduto>;
    FSelecionados: TArray<TLoteSelecionado>;
    FMemProdutos: TFDMemTable;
    FMemLotes: TFDMemTable;
    FMemSelecionados: TFDMemTable;
    procedure Preparar;
    procedure CarregarProdutos;
    procedure CarregarLotesDoProduto;
    procedure CarregarSelecionados;
    function ProdutoAtual(out AProduto: TProdutoComLote): Boolean;
    function LoteAtual(out ALote: TLoteProduto): Boolean;
    function LoteSelecionado(ANumSeq: Integer; ACodProd: Int64; const ANumLote: string): Boolean;
    procedure AlternarLote;
    procedure ProdutosDataChange(Sender: TObject; Field: TField);
    procedure cxGrid1DblClick(Sender: TObject);
    procedure cxGrid1KeyPress(Sender: TObject; var Key: Char);
    procedure btnConfirmarClick(Sender: TObject);
    procedure btnCancelarClick(Sender: TObject);
    procedure btnFecharRotinaClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    { Devolve o pbInformouTodosLotes do 2030: True quando todos os itens do pedido ficaram com lote. }
    class function Executar(ARepo: TRepoPedidoVA; ANumPed: Int64; const ACodFilial: string): Boolean;
  end;

implementation

{$R *.dfm}

function Quantidade(AValor: Double): string;
begin
  Result := FormatFloat('#0.000', AValor);
end;

function Data(AValor: TDateTime): string;
begin
  if AValor > 0 then
    Result := DateToStr(AValor)
  else
    Result := '';
end;

class function TFrmInserirLotesPedido.Executar(ARepo: TRepoPedidoVA; ANumPed: Int64;
  const ACodFilial: string): Boolean;
var
  F: TFrmInserirLotesPedido;
begin
  F := TFrmInserirLotesPedido.Create(Application);
  try
    F.FRepo := ARepo;
    F.FNumPed := ANumPed;
    F.FCodFilial := ACodFilial;
    F.Preparar;
    F.ShowModal;
    Result := F.FInformouTodosLotes;
  finally
    F.Free;
  end;
end;

procedure TFrmInserirLotesPedido.Preparar;
begin
  KeyPreview := True;
  OnKeyDown := FormKeyDown;
  cxGrid1.OnDblClick := cxGrid1DblClick;
  cxGrid1.OnKeyPress := cxGrid1KeyPress;
  btnConfirmar.OnClick := btnConfirmarClick;
  btnCancelar.OnClick := btnCancelarClick;
  btnFecharRotina.OnClick := btnFecharRotinaClick;

  { Colunas das três views do 2030 (cxGridProdutosComLotesView1, cxGridDBTableView1 e
    cxGridLotesSelecionadosView1), com os mesmos títulos e larguras. }
  FMemProdutos := TDesenhoGrade.Configurar(cxGridEndereco, [
    Coluna('CODPROD', 'Cód. Produto', 118, taRightJustify),
    Coluna('QT', 'Qtde Pedida', 156, taRightJustify),
    Coluna('DESCRICAO', 'Descrição', 64),
    Coluna('EMBALAGEM', 'Embalagem', 64),
    Coluna('UNIDADE', 'Unidade', 66)]);
  FMemLotes := TDesenhoGrade.Configurar(cxGrid1, [
    Coluna('CODFILIAL', 'Cód. Filial', 55),
    Coluna('CODPROD', 'Cód. Produto', 69, taRightJustify),
    Coluna('CODBARRA', 'Cód. Barras', 94),
    Coluna('QT', 'Quantidade', 64, taRightJustify),
    Coluna('DTVALIDADE', 'Data Validade', 71, taCenter),
    Coluna('DATAFABRICACAO', 'Data Fabricação', 83, taCenter),
    Coluna('NUMLOTE', 'Nº Lote', 64),
    Coluna('NUMLOTEFAB', 'Nº Lote Fabricante', 95),
    Coluna('NUMLOTEFORNEC', 'Nº Lote Fornecedor ', 102),
    Coluna('FABRICANTE', 'Fabricante', 148)]);
  FMemSelecionados := TDesenhoGrade.Configurar(cxGrid2, [
    Coluna('CODPROD', 'Cód. Produto', 137, taRightJustify),
    Coluna('QT', 'Quantidade', 106, taRightJustify),
    Coluna('DTVALIDADE', 'Data Validade', 123, taCenter),
    Coluna('NUMLOTE', 'Nº Lote', 64)]);
  cxGridEndereco.DataSource.OnDataChange := ProdutosDataChange;

  CarregarProdutos;
  CarregarSelecionados;
end;

procedure TFrmInserirLotesPedido.CarregarProdutos;
var
  I: Integer;
begin
  Screen.Cursor := crHourGlass;
  try
    FProdutos := FRepo.ProdutosComLote(FNumPed, FCodFilial);
  finally
    Screen.Cursor := crDefault;
  end;
  LimparGrade(cxGridEndereco);
  FMemProdutos.DisableControls;
  try
    for I := 0 to High(FProdutos) do
    begin
      FMemProdutos.Append;
      FMemProdutos.FieldByName('CODPROD').AsString := IntToStr(FProdutos[I].CodProd);
      FMemProdutos.FieldByName('QT').AsString := Quantidade(FProdutos[I].Qt);
      FMemProdutos.FieldByName('DESCRICAO').AsString := FProdutos[I].Descricao;
      FMemProdutos.FieldByName('EMBALAGEM').AsString := FProdutos[I].Embalagem;
      FMemProdutos.FieldByName('UNIDADE').AsString := FProdutos[I].Unidade;
      FMemProdutos.Post;
    end;
    if not FMemProdutos.IsEmpty then
      FMemProdutos.First;
  finally
    FMemProdutos.EnableControls;
  end;
  CarregarLotesDoProduto;
end;

function TFrmInserirLotesPedido.ProdutoAtual(out AProduto: TProdutoComLote): Boolean;
var
  Linha: Integer;
begin
  Linha := IndiceLinhaGrade(cxGridEndereco);
  Result := (Linha >= 0) and (Linha <= High(FProdutos));
  if Result then
    AProduto := FProdutos[Linha];
end;

function TFrmInserirLotesPedido.LoteAtual(out ALote: TLoteProduto): Boolean;
var
  Linha: Integer;
begin
  Linha := IndiceLinhaGrade(cxGrid1);
  Result := (Linha >= 0) and (Linha <= High(FLotes));
  if Result then
    ALote := FLotes[Linha];
end;

procedure TFrmInserirLotesPedido.CarregarLotesDoProduto;
var
  Prod: TProdutoComLote;
  I: Integer;
begin
  SetLength(FLotes, 0);
  LimparGrade(cxGrid1);
  if not ProdutoAtual(Prod) then
    Exit;

  Screen.Cursor := crHourGlass;
  try
    FLotes := FRepo.LotesDoProduto(Prod.CodFilialRetira, Prod.CodProd);
  finally
    Screen.Cursor := crDefault;
  end;

  FMemLotes.DisableControls;
  try
    for I := 0 to High(FLotes) do
    begin
      FMemLotes.Append;
      FMemLotes.FieldByName('CODFILIAL').AsString := FLotes[I].CodFilial;
      FMemLotes.FieldByName('CODPROD').AsString := IntToStr(FLotes[I].CodProd);
      FMemLotes.FieldByName('CODBARRA').AsString := FLotes[I].CodBarra;
      FMemLotes.FieldByName('QT').AsString := Quantidade(FLotes[I].Qt);
      FMemLotes.FieldByName('DTVALIDADE').AsString := Data(FLotes[I].DtValidade);
      FMemLotes.FieldByName('DATAFABRICACAO').AsString := Data(FLotes[I].DataFabricacao);
      FMemLotes.FieldByName('NUMLOTE').AsString := FLotes[I].NumLote;
      FMemLotes.FieldByName('NUMLOTEFAB').AsString := FLotes[I].NumLoteFab;
      FMemLotes.FieldByName('NUMLOTEFORNEC').AsString := FLotes[I].NumLoteFornec;
      FMemLotes.FieldByName('FABRICANTE').AsString := FLotes[I].Fabricante;
      FMemLotes.Post;
    end;
    if not FMemLotes.IsEmpty then
      FMemLotes.First;
  finally
    FMemLotes.EnableControls;
  end;
end;

procedure TFrmInserirLotesPedido.CarregarSelecionados;
var
  I: Integer;
begin
  FSelecionados := FRepo.LotesInformados(FNumPed);
  LimparGrade(cxGrid2);
  FMemSelecionados.DisableControls;
  try
    for I := 0 to High(FSelecionados) do
    begin
      FMemSelecionados.Append;
      FMemSelecionados.FieldByName('CODPROD').AsString := IntToStr(FSelecionados[I].CodProd);
      FMemSelecionados.FieldByName('QT').AsString := Quantidade(FSelecionados[I].QtPedido);
      FMemSelecionados.FieldByName('DTVALIDADE').AsString := Data(FSelecionados[I].DtValidade);
      FMemSelecionados.FieldByName('NUMLOTE').AsString := FSelecionados[I].NumLote;
      FMemSelecionados.Post;
    end;
    if not FMemSelecionados.IsEmpty then
      FMemSelecionados.First;
  finally
    FMemSelecionados.EnableControls;
  end;
end;

function TFrmInserirLotesPedido.LoteSelecionado(ANumSeq: Integer; ACodProd: Int64;
  const ANumLote: string): Boolean;
var
  I: Integer;
begin
  { Locate('NUMSEQ;CODPROD;NUMLOTE') do cdsItemLotesInseridos. }
  for I := 0 to High(FSelecionados) do
    if (FSelecionados[I].NumSeq = ANumSeq) and (FSelecionados[I].CodProd = ACodProd) and
       (FSelecionados[I].NumLote = ANumLote) then
      Exit(True);
  Result := False;
end;

procedure TFrmInserirLotesPedido.AlternarLote;
var
  Prod: TProdutoComLote;
  Lote: TLoteProduto;
begin
  if not ProdutoAtual(Prod) or not LoteAtual(Lote) then
    Exit;

  if LoteSelecionado(Prod.NumSeq, Prod.CodProd, Lote.NumLote) then
  begin
    if MessageDlg('Deseja excluir o lote neste item do pedido?', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    FRepo.DesvincularLote(FNumPed, Prod.NumSeq, Prod.CodProd, Lote.NumLote, Lote.CodBarra, Prod.Qt);
  end
  else
  begin
    if MessageDlg('Deseja incluir lote neste item do pedido?', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    if Prod.Qt > Lote.Qt then
    begin
      MensagemInforma('Quantidade do item pedido é maior que a quantidade existente no lote do produto.');
      Exit;
    end;
    FRepo.VincularLote(FNumPed, Prod.NumSeq, Prod.CodProd, Lote.NumLote, Lote.CodAgregacao,
      Lote.CodBarra, Prod.Qt);
  end;

  CarregarSelecionados;
  CarregarLotesDoProduto;
end;

procedure TFrmInserirLotesPedido.ProdutosDataChange(Sender: TObject; Field: TField);
begin
  if Field = nil then
    CarregarLotesDoProduto;
end;

procedure TFrmInserirLotesPedido.cxGrid1DblClick(Sender: TObject);
begin
  try
    AlternarLote;
  except
    on E: Exception do
      MessageDlg(E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TFrmInserirLotesPedido.cxGrid1KeyPress(Sender: TObject; var Key: Char);
begin
  { cxGridDBTableView1KeyPress do 2030 repassa para o duplo clique. }
  if Key <> #13 then
    Exit;
  Key := #0;
  cxGrid1DblClick(Sender);
end;

procedure TFrmInserirLotesPedido.btnConfirmarClick(Sender: TObject);
var
  SemLote: TArray<string>;
begin
  { validarQuantidadeLoteComQtPedida: lista os produtos 'RI' com lote obrigatório ainda sem lote. }
  SemLote := FRepo.ProdutosSemLote(FNumPed);
  if Length(SemLote) > 0 then
  begin
    MensagemInforma('Não permitido confirmar!'#13#10 +
      ' * Existe(m) item(ns) do pedido que a quantidade do item difere da quantidade informada no ' +
      'lote para o produto.'#13#10' * Produtos sem lote informado.'#13#10#13#10'Produtos:'#13#10 +
      string.Join(#13#10, SemLote));
    Exit;
  end;
  FInformouTodosLotes := True;
  ModalResult := mrOk;
end;

procedure TFrmInserirLotesPedido.btnCancelarClick(Sender: TObject);
begin
  if MessageDlg('Confirma cancelamento lotes?'#13#10#13#10 +
       'Processo limpa todos os lotes informados no pedido!', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  try
    FRepo.CancelarLotesPedido(FNumPed);
  except
    on E: Exception do
    begin
      MessageDlg(E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  FInformouTodosLotes := False;
  ModalResult := mrCancel;
end;

procedure TFrmInserirLotesPedido.btnFecharRotinaClick(Sender: TObject);
begin
  Close;
end;

procedure TFrmInserirLotesPedido.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Key := 0;
    Close;
  end;
end;

end.
