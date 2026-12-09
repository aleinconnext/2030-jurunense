unit uPDV.UI.ReimpressaoVA;

{ Reimpressão da Venda Assistida (menu "Venda Assistida > Reimpressão da Venda Assistida" da tela de venda).
  O .dfm é o frmReimpressaoVendaAssistida do 2030 convertido pelo tools/conversor-dfm (TCurrencyEdit -> TEdit
  numérico; o Memo1 oculto de depuração foi retirado).

  Como no 2030 (fontes\untReimpressaoVendaAssistida.pas, edtNumPedKeyDown 0x2CD0E3C):
  - Enter: SELECT POSICAO, CONDVENDA, VENDAASSISTIDA, VLTOTAL FROM PCPEDC (TV7 ou TV1). Sem pedido:
    'Pedido não localizado.'; posição diferente de F (faturado) e M (montado): 'Pedido não está montado e também
    não esta faturado.'.
  - Pedido válido: o 2030 reemite o cupom da parte RI (EmitirCupomFiscalRI, PCNFSAID SERIEECF 'X' dos últimos 3
    dias), o relatório da venda TV8 (EmitirRelatoriodaVendaTV8) e, se o operador confirmar, o comprovante de
    pagamento não fiscal no ECF (RegistrarRecebimentoNaofiscal, VLTOTAL menos a parte RI). Esses três dependem da
    NFC-e e da impressora, que ainda não estão no PDV reduzido: a tela avisa e não imprime.
  - C: pesquisa de preço (frm00100), bloqueada por PARAMETRO.PERMITIPESQUISAPRECO = 'N'. Esc fecha. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  uPDV.Repo.PedidoVA, uPDV.Repo.Produtos, uPDV.UI.Tema, uPDV.UI.PesquisaPreco;

type
  TFrmReimpressaoVA = class(TForm)
    lblAviso: TLabel;
    lblNomeEmpresa: TLabel;
    BtnMinimizar: TSpeedButton;
    btnFechar: TSpeedButton;
    Label16: TLabel;
    Label12: TLabel;
    Label23: TLabel;
    Label2: TLabel;
    edtNumPed: TEdit;
  private
    FRepo: TRepoPedidoVA;
    FProdutos: TRepoProdutos;
    FCodFilial: string;
    procedure Preparar;
    procedure Reimprimir;
    procedure edtNumPedKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure BtnMinimizarClick(Sender: TObject);
    procedure btnFecharClick(Sender: TObject);
  public
    class procedure Executar(ARepo: TRepoPedidoVA; AProdutos: TRepoProdutos; const ACodFilial: string);
  end;

implementation

{$R *.dfm}

class procedure TFrmReimpressaoVA.Executar(ARepo: TRepoPedidoVA; AProdutos: TRepoProdutos;
  const ACodFilial: string);
var
  F: TFrmReimpressaoVA;
begin
  F := TFrmReimpressaoVA.Create(Application);
  try
    F.FRepo := ARepo;
    F.FProdutos := AProdutos;
    F.FCodFilial := ACodFilial;
    F.Preparar;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmReimpressaoVA.Preparar;
begin
  OnKeyPress := FormKeyPress;
  edtNumPed.OnKeyDown := edtNumPedKeyDown;
  BtnMinimizar.OnClick := BtnMinimizarClick;
  btnFechar.OnClick := btnFecharClick;
  { FormShow: legenda da reimpressão da venda assistida. }
  lblNomeEmpresa.Caption := 'Reimpressão da Venda Assistida - Pressione ESC para sair';
  ActiveControl := edtNumPed;
end;

procedure TFrmReimpressaoVA.Reimprimir;
var
  NumPed: Int64;
  Pedido: TPedidoReimpressao;
begin
  NumPed := StrToInt64Def(Trim(edtNumPed.Text), 0);
  if not FRepo.BuscarPedidoReimpressao(NumPed, Pedido) then
  begin
    MensagemInforma('Atenção'#13#13'Pedido não localizado.');
    edtNumPed.SelectAll;
    Exit;
  end;
  if (Pedido.Posicao <> 'F') and (Pedido.Posicao <> 'M') then
  begin
    MensagemInforma('Atenção'#13#13'Pedido não está montado e também não esta faturado.');
    edtNumPed.SelectAll;
    Exit;
  end;
  MessageDlg(Format('Pedido %d localizado (posição %s, R$ %s).'#13#13 +
    'A reimpressão do cupom da parte RI, do relatório da venda TV8 e do comprovante de pagamento ainda não ' +
    'está disponível nesta versão do PDV: depende da NFC-e e da impressora.',
    [NumPed, Pedido.Posicao, FormatFloat(',0.00', Pedido.VlTotal)]), mtInformation, [mbOK], 0);
  edtNumPed.SelectAll;
end;

procedure TFrmReimpressaoVA.edtNumPedKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_ESCAPE:
      begin
        Key := 0;
        Close;
      end;
    VK_RETURN:
      begin
        Key := 0;
        if Trim(edtNumPed.Text) <> '' then
          Reimprimir;
      end;
  end;
end;

procedure TFrmReimpressaoVA.FormKeyPress(Sender: TObject; var Key: Char);
begin
  if UpCase(Key) = 'C' then
  begin
    Key := #0;
    if FProdutos.ParametrosPesquisa.PermitePesquisaPreco = 'N' then
    begin
      MensagemInforma('Não é permitido pesquisar preço.');
      Exit;
    end;
    TFrmPesquisaPreco.Executar(FProdutos, FCodFilial);
  end;
end;

procedure TFrmReimpressaoVA.BtnMinimizarClick(Sender: TObject);
begin
  Application.Minimize;
end;

procedure TFrmReimpressaoVA.btnFecharClick(Sender: TObject);
begin
  Close;
end;

end.
