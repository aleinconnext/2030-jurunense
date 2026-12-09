unit uPDV.UI.ItensPedido;

{ I - Itens do pedido da venda assistida. O .dfm é o frmItensPedido (ufrmItensPedido) do 2030 convertido pelo
  tools/conversor-dfm: a moldura TWallpaperRotinaPC virou TPanel com a faixa de título em azul Jurunense e o
  DBGrid1 virou TStringGrid com as mesmas colunas, títulos e larguras.

  Como no 2030 (FormCreate 0x2B10BD8 / fontes\untItensPedido.pas): abre o qryItensPedido do pedido selecionado
  (SELECT do .dfm original, em uPDV.Repo.PedidoVA); erro na consulta mostra 'Não foi possível localizar os itens
  do pedido.' e fecha. Esc fecha (FormKeyDown 0x2B10D7C). Só consulta. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Grids,
  uPDV.Repo.PedidoVA, uPDV.UI.Tema;

type
  TFrmItensPedido = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    DBGrid1: TStringGrid;
  private
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnFecharRotinaClick(Sender: TObject);
    procedure Carregar(const AItens: TArray<TItemPedidoVA>);
  public
    class procedure Executar(ARepo: TRepoPedidoVA; ANumPed: Int64);
  end;

implementation

{$R *.dfm}

class procedure TFrmItensPedido.Executar(ARepo: TRepoPedidoVA; ANumPed: Int64);
var
  F: TFrmItensPedido;
  Itens: TArray<TItemPedidoVA>;
begin
  try
    Itens := ARepo.ItensPedido(ANumPed);
  except
    on E: Exception do
    begin
      MessageDlg('Não foi possível localizar os itens do pedido.'#13#13'Retorno do Sistema: ' + E.Message,
        mtError, [mbOK], 0);
      Exit;
    end;
  end;
  F := TFrmItensPedido.Create(Application);
  try
    F.OnKeyDown := F.FormKeyDown;
    F.btnFecharRotina.OnClick := F.btnFecharRotinaClick;
    F.Carregar(Itens);
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmItensPedido.Carregar(const AItens: TArray<TItemPedidoVA>);
var
  I: Integer;
begin
  TDesenhoGrade.Configurar(DBGrid1, [
    Coluna('CODFILIAL', 'Cód. Filial', 49),
    Coluna('TIPOENTREGA', 'Tipo Entrega', 64),
    Coluna('CODFILIALRETIRA', 'Cód. Fil. Retira', 77),
    Coluna('CODPROD', 'Cód. Prod.', 69, taRightJustify),
    Coluna('DESCRICAO', 'Produto', 209),
    Coluna('PVENDA', 'P. Unit.', 85, taRightJustify),
    Coluna('QT', 'Quantidade', 73, taRightJustify),
    Coluna('DTENTREGA', 'Dt Entrega', 99)]);
  DBGrid1.RowCount := Length(AItens) + 1;
  if Length(AItens) = 0 then
    DBGrid1.RowCount := 2;
  for I := 0 to High(AItens) do
  begin
    DBGrid1.Cells[0, I + 1] := AItens[I].CodFilial;
    DBGrid1.Cells[1, I + 1] := AItens[I].TipoEntrega;
    DBGrid1.Cells[2, I + 1] := AItens[I].CodFilialRetira;
    DBGrid1.Cells[3, I + 1] := IntToStr(AItens[I].CodProd);
    DBGrid1.Cells[4, I + 1] := AItens[I].Descricao;
    DBGrid1.Cells[5, I + 1] := FormatFloat('#0.00', AItens[I].PVenda);           // DisplayFormat do qryItensPedidoPVENDA
    DBGrid1.Cells[6, I + 1] := FormatFloat('###,###,##0.000', AItens[I].Qt);     // DisplayFormat do qryItensPedidoQT
    if AItens[I].DtEntrega > 0 then
      DBGrid1.Cells[7, I + 1] := DateToStr(AItens[I].DtEntrega);
  end;
  ActiveControl := DBGrid1;
end;

procedure TFrmItensPedido.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

procedure TFrmItensPedido.btnFecharRotinaClick(Sender: TObject);
begin
  Close;
end;

end.
