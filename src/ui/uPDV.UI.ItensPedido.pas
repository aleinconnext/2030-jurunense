unit uPDV.UI.ItensPedido;

{ I - Itens do pedido da venda assistida. O .dfm é o frmItensPedido (ufrmItensPedido) do 2030 convertido pelo
  tools/conversor-dfm: a moldura TWallpaperRotinaPC virou TPanel com a faixa de título em azul Jurunense e o
  DBGrid1 = TRxDBGrid com as mesmas colunas, títulos e larguras.

  Como no 2030 (FormCreate 0x2B10BD8 / fontes\untItensPedido.pas): abre o qryItensPedido do pedido selecionado
  (SELECT do .dfm original, em uPDV.Repo.PedidoVA); erro na consulta mostra 'Não foi possível localizar os itens
  do pedido.' e fecha. Esc fecha (FormKeyDown 0x2B10D7C). Só consulta. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Data.DB,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  FireDAC.Comp.Client, RxDBCtrl, uPDV.Repo.PedidoVA, uPDV.UI.Tema;

type
  TFrmItensPedido = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    DBGrid1: TRxDBGrid;
  private
    FMem: TFDMemTable;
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
  FMem := TDesenhoGrade.Configurar(DBGrid1, [
    Coluna('CODFILIAL', 'Cód. Filial', 49),
    Coluna('TIPOENTREGA', 'Tipo Entrega', 64),
    Coluna('CODFILIALRETIRA', 'Cód. Fil. Retira', 77),
    Coluna('CODPROD', 'Cód. Prod.', 69, taRightJustify),
    Coluna('DESCRICAO', 'Produto', 209),
    Coluna('PVENDA', 'P. Unit.', 85, taRightJustify),
    Coluna('QT', 'Quantidade', 73, taRightJustify),
    Coluna('DTENTREGA', 'Dt Entrega', 99)]);
  LimparGrade(DBGrid1);
  FMem.DisableControls;
  try
    for I := 0 to High(AItens) do
    begin
      FMem.Append;
      FMem.FieldByName('CODFILIAL').AsString := AItens[I].CodFilial;
      FMem.FieldByName('TIPOENTREGA').AsString := AItens[I].TipoEntrega;
      FMem.FieldByName('CODFILIALRETIRA').AsString := AItens[I].CodFilialRetira;
      FMem.FieldByName('CODPROD').AsString := IntToStr(AItens[I].CodProd);
      FMem.FieldByName('DESCRICAO').AsString := AItens[I].Descricao;
      FMem.FieldByName('PVENDA').AsString := FormatFloat('#0.00', AItens[I].PVenda);
      FMem.FieldByName('QT').AsString := FormatFloat('###,###,##0.000', AItens[I].Qt);
      if AItens[I].DtEntrega > 0 then
        FMem.FieldByName('DTENTREGA').AsString := DateToStr(AItens[I].DtEntrega);
      FMem.Post;
    end;
    if not FMem.IsEmpty then
      FMem.First;
  finally
    FMem.EnableControls;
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
