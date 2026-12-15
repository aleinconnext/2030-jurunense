unit uPDV.UI.FormaPagtoPedido;

{ O - Forma de Pagamento definida no pedido (venda assistida). O .dfm é o frmFormaPagtoPedido
  (ufrmFormaPagtoPedido) do 2030 convertido pelo tools/conversor-dfm: moldura TWallpaperRotinaPC -> TPanel com a
  faixa de título em azul Jurunense; DBGrid1 = TRxDBGrid com as colunas do original e os títulos dos campos
  (DisplayLabel do qryFormaPagtoPedido).

  Como no 2030 (TfrmFormaPagtoPedido.Exibir / fontes\untFormaPagtoPedido.pas): PCPRESTPEDIDO + PCCOB do pedido,
  na ordem das prestações; erro na consulta mostra 'Não foi possível localizar forma de pagamento do pedido.'.
  Esc fecha. Só consulta. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Data.DB,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  FireDAC.Comp.Client, RxDBCtrl, uPDV.Repo.PedidoVA, uPDV.UI.Tema;

type
  TFrmFormaPagtoPedido = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    DBGrid1: TRxDBGrid;
  private
    FMem: TFDMemTable;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnFecharRotinaClick(Sender: TObject);
    procedure Carregar(const APrest: TArray<TPrestPedidoVA>);
  public
    class procedure Exibir(ARepo: TRepoPedidoVA; ANumPed: Int64);
  end;

implementation

{$R *.dfm}

class procedure TFrmFormaPagtoPedido.Exibir(ARepo: TRepoPedidoVA; ANumPed: Int64);
var
  F: TFrmFormaPagtoPedido;
  Prest: TArray<TPrestPedidoVA>;
begin
  try
    Prest := ARepo.FormaPagtoPedido(ANumPed);
  except
    on E: Exception do
    begin
      MessageDlg('Não foi possível localizar forma de pagamento do pedido.'#13#13 +
        'Favor verificar se existe alguma forma de pagamento definida no pedido.'#13#13 +
        'Retorno do Sistema: ' + E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  F := TFrmFormaPagtoPedido.Create(Application);
  try
    F.OnKeyDown := F.FormKeyDown;
    F.btnFecharRotina.OnClick := F.btnFecharRotinaClick;
    F.Carregar(Prest);
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmFormaPagtoPedido.Carregar(const APrest: TArray<TPrestPedidoVA>);
var
  I: Integer;
begin
  FMem := TDesenhoGrade.Configurar(DBGrid1, [
    Coluna('CODCOB', 'Cód. Cob.', 59),
    Coluna('COBRANCA', 'Cobrança', 154),
    Coluna('QTPARCELAS', 'Qtd.Parcelas', 91, taRightJustify),
    Coluna('DTVENC', 'Data Vencimento', 109),
    Coluna('VALOR', 'Valor', 116, taRightJustify)]);
  LimparGrade(DBGrid1);
  FMem.DisableControls;
  try
    for I := 0 to High(APrest) do
    begin
      FMem.Append;
      FMem.FieldByName('CODCOB').AsString := APrest[I].CodCob;
      FMem.FieldByName('COBRANCA').AsString := APrest[I].Cobranca;
      FMem.FieldByName('QTPARCELAS').AsString := FormatFloat('0', APrest[I].QtParcelas);
      if APrest[I].DtVenc > 0 then
        FMem.FieldByName('DTVENC').AsString := DateToStr(APrest[I].DtVenc);
      FMem.FieldByName('VALOR').AsString := FormatFloat('#0.00', APrest[I].Valor);
      FMem.Post;
    end;
    if not FMem.IsEmpty then
      FMem.First;
  finally
    FMem.EnableControls;
  end;
  ActiveControl := DBGrid1;
end;

procedure TFrmFormaPagtoPedido.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

procedure TFrmFormaPagtoPedido.btnFecharRotinaClick(Sender: TObject);
begin
  Close;
end;

end.
