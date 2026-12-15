unit uPDV.UI.ProdutosConfirmados;

{ F7 - Produtos Confirmados. O .dfm é o frmItemPedido (ufrmItemPedido) do 2030 convertido pelo
  tools/conversor-dfm: mesmos componentes, posições e fontes. A moldura TWallpaperRotinaPC do WinThor virou
  um TPanel com a faixa de título em azul Jurunense; DBGrid1 = TRxDBGrid (TDesenhoGrade).

  Como no 2030 (Tfrm00001.ProdutosConfirmados1Click e fontes\analise\ufrmItemPedido.asm.txt): só consulta.
  Lista os itens da venda em andamento, do último para o primeiro (qrySAIDAI ... ORDER BY SEQ DESC),
  com Item, Cód. de barras, Cód. do produto, Descrição, Embalagem, Quantidade e Preço. Esc ou R fecha.
  No 2030 os itens já estavam gravados em SAIDAI durante a venda; aqui eles ficam em memória até o
  fechamento, então a lista vem da própria venda. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Data.DB,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  FireDAC.Comp.Client, RxDBCtrl, uPDV.Venda, uPDV.UI.Tema;

type
  TFrmProdutosConfirmados = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    Panel2: TPanel;
    DBGrid1: TRxDBGrid;
    pnMenuFiscal: TPanel;
    Label3: TLabel;
    Label5: TLabel;
  private
    FMem: TFDMemTable;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure btnFecharRotinaClick(Sender: TObject);
    procedure Carregar(const AItens: TArray<TItemVenda>);
  public
    class procedure Executar(const AItens: TArray<TItemVenda>);
  end;

implementation

{$R *.dfm}

class procedure TFrmProdutosConfirmados.Executar(const AItens: TArray<TItemVenda>);
var
  F: TFrmProdutosConfirmados;
begin
  F := TFrmProdutosConfirmados.Create(Application);
  try
    F.OnKeyDown := F.FormKeyDown;
    F.OnKeyPress := F.FormKeyPress;
    F.btnFecharRotina.OnClick := F.btnFecharRotinaClick;
    F.Carregar(AItens);
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmProdutosConfirmados.Carregar(const AItens: TArray<TItemVenda>);
var
  I: Integer;
begin
  FMem := TDesenhoGrade.Configurar(DBGrid1, [
    Coluna('SEQ', 'Item', 38, taRightJustify),
    Coluna('CODBARRA', 'Cod.Barra', 111, taRightJustify),
    Coluna('CODPROD', 'Cod.Prod', 84, taRightJustify),
    Coluna('DESCRICAO', 'Descrição', 244),
    Coluna('EMBALAGEM', 'Embalagem', 84),
    Coluna('QT', 'QT', 52, taRightJustify),
    Coluna('PVENDA', 'PVENDA', 77, taRightJustify)]);
  LimparGrade(DBGrid1);
  if Length(AItens) = 0 then
    Exit;
  FMem.DisableControls;
  try
    for I := High(AItens) downto 0 do // ORDER BY SEQ DESC
    begin
      FMem.Append;
      FMem.FieldByName('SEQ').AsString := IntToStr(I + 1);
      FMem.FieldByName('CODBARRA').AsString := AItens[I].Produto.CodBarra;
      FMem.FieldByName('CODPROD').AsString := IntToStr(AItens[I].Produto.CodProd);
      FMem.FieldByName('DESCRICAO').AsString := AItens[I].Produto.Descricao;
      FMem.FieldByName('EMBALAGEM').AsString := AItens[I].Produto.Embalagem;
      FMem.FieldByName('QT').AsString := FormatFloat('#0.000', AItens[I].Qtde);
      FMem.FieldByName('PVENDA').AsString := FormatFloat('#0.00', AItens[I].Produto.PVenda);
      FMem.Post;
    end;
    FMem.First;
  finally
    FMem.EnableControls;
  end;
  ActiveControl := DBGrid1;
end;

procedure TFrmProdutosConfirmados.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

procedure TFrmProdutosConfirmados.FormKeyPress(Sender: TObject; var Key: Char);
begin
  if UpCase(Key) = 'R' then
  begin
    Key := #0;
    Close;
  end;
end;

procedure TFrmProdutosConfirmados.btnFecharRotinaClick(Sender: TObject);
begin
  Close;
end;

end.
