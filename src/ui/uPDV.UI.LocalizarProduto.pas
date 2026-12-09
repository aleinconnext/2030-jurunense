unit uPDV.UI.LocalizarProduto;

{ P - Localizar Produto. O .dfm é o frm00102 (Unt00102) do 2030 convertido pelo tools/conversor-dfm:
  mesmos componentes, posições, fontes e legendas; fundo azul Jurunense. DBGrid1 virou TStringGrid
  (TDesenhoGrade, linhas zebradas como o aoZebrarGrid).

  Como no 2030 (fontes\analise\Unt00102.asm.txt):
    - FormShow: Região (fnpRegiao) = PARAMETRO.NUMREGIAOTRIBUTACAO.
    - Enter na Descrição do Produto (edDESCRICAO) ou no Código (Edit1) pesquisa (Edit1KeyDown):
      descrição começando pelo texto digitado (LIKE 'texto%') e/ou código do produto.
    - Enter na grade devolve o código de barras do produto para o campo de código da tela de venda
      e fecha (DBGrid1KeyDown). Esc fecha sem escolher. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Grids,
  uPDV.Repo.Produtos, uPDV.UI.Tema;

type
  TFrmLocalizarProduto = class(TForm)
    Label4: TLabel;
    BtnMinimizar: TSpeedButton;
    btnFechar: TSpeedButton;
    Label7: TLabel;
    Label23: TLabel;
    lblDVA: TLabel;
    Label3: TLabel;
    Label2: TLabel;
    Label1: TLabel;
    Label5: TLabel;
    edDESCRICAO: TEdit;
    DBGrid1: TStringGrid;
    fnpRegiao: TEdit;
    Edit1: TEdit;
  private
    FRepo: TRepoProdutos;
    FFiltro: TFiltroLocalizarProduto;
    FProdutos: TProdutosPesquisa;
    FCodBarra: string;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edDESCRICAOKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure Edit1KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edDESCRICAOKeyPress(Sender: TObject; var Key: Char);
    procedure Edit1KeyPress(Sender: TObject; var Key: Char);
    procedure DBGrid1KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure BtnMinimizarClick(Sender: TObject);
    procedure btnFecharClick(Sender: TObject);
    procedure Preparar;
    procedure Pesquisar;
    procedure Escolher;
  public
    { Abre a tela. Devolve True e o código de barras escolhido (Enter na grade). }
    class function Executar(ARepo: TRepoProdutos; const AFiltro: TFiltroLocalizarProduto;
      out ACodBarra: string): Boolean;
  end;

implementation

{$R *.dfm}

class function TFrmLocalizarProduto.Executar(ARepo: TRepoProdutos; const AFiltro: TFiltroLocalizarProduto;
  out ACodBarra: string): Boolean;
var
  F: TFrmLocalizarProduto;
begin
  ACodBarra := '';
  F := TFrmLocalizarProduto.Create(Application);
  try
    F.FRepo := ARepo;
    F.FFiltro := AFiltro;
    F.Caption := '001 - Localizar Produto'; // act_PesquisarProdutoExecute
    F.Preparar;
    Result := F.ShowModal = mrOk;
    if Result then
      ACodBarra := F.FCodBarra;
  finally
    F.Free;
  end;
end;

procedure TFrmLocalizarProduto.Preparar;
begin
  OnShow := FormShow;
  OnKeyDown := FormKeyDown;
  edDESCRICAO.OnKeyDown := edDESCRICAOKeyDown;
  Edit1.OnKeyDown := Edit1KeyDown;
  edDESCRICAO.OnKeyPress := edDESCRICAOKeyPress;
  Edit1.OnKeyPress := Edit1KeyPress;
  DBGrid1.OnKeyDown := DBGrid1KeyDown;
  BtnMinimizar.OnClick := BtnMinimizarClick;
  btnFechar.OnClick := btnFecharClick;
  fnpRegiao.NumbersOnly := True;
  TDesenhoGrade.Configurar(DBGrid1, [
    Coluna('CODPROD', 'Cod.Prod.', 58, taRightJustify),
    Coluna('CODBARRA', 'Cod.Barra', 100, taRightJustify),
    Coluna('DESCRICAO', 'Descrição', 280),
    Coluna('EMBALAGEM', 'Embalagem', 76),
    Coluna('UNIDADE', 'UN', 26),
    Coluna('PVENDA', 'P.Venda', 64, taRightJustify),
    Coluna('MARCA', 'Marca', 46),
    Coluna('QTUNITCX', 'Qt.Unit.Cx.', 64, taRightJustify),
    Coluna('IAT', 'IAT', 25),
    Coluna('Aliquota', 'Aliquota', 45),
    Coluna('IPPT', 'IPPT', 30)]);
  DBGrid1.RowCount := 2;
end;

procedure TFrmLocalizarProduto.FormShow(Sender: TObject);
begin
  fnpRegiao.Text := IntToStr(FFiltro.NumRegiao);
  ActiveControl := edDESCRICAO;
end;

procedure TFrmLocalizarProduto.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

procedure TFrmLocalizarProduto.edDESCRICAOKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    Pesquisar;
  end;
end;

procedure TFrmLocalizarProduto.Edit1KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    Pesquisar;
  end;
end;

{ KeyPress #13: mesmo motivo do edCODBARRA na Principal — Enter via WM_CHAR. }
procedure TFrmLocalizarProduto.edDESCRICAOKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    Pesquisar;
  end;
end;

procedure TFrmLocalizarProduto.Edit1KeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    Pesquisar;
  end;
end;

procedure TFrmLocalizarProduto.Pesquisar;
var
  I: Integer;
  P: TProdutoPesquisa;
begin
  FFiltro.Descricao := Trim(edDESCRICAO.Text);
  FFiltro.CodProd := Trim(Edit1.Text);
  FFiltro.NumRegiao := StrToIntDef(Trim(fnpRegiao.Text), FFiltro.NumRegiao);
  Screen.Cursor := crHourGlass;
  try
    FProdutos := FRepo.Localizar(FFiltro);
  finally
    Screen.Cursor := crDefault;
  end;
  if Length(FProdutos) = 0 then
  begin
    DBGrid1.RowCount := 2;
    DBGrid1.Rows[1].Clear;
    Exit;
  end;
  DBGrid1.RowCount := Length(FProdutos) + 1;
  for I := 0 to High(FProdutos) do
  begin
    P := FProdutos[I];
    DBGrid1.Cells[0, I + 1] := IntToStr(P.CodProd);
    DBGrid1.Cells[1, I + 1] := FormatFloat('0', P.CodBarra);
    DBGrid1.Cells[2, I + 1] := P.Descricao;
    DBGrid1.Cells[3, I + 1] := P.Embalagem;
    DBGrid1.Cells[4, I + 1] := P.Unidade;
    DBGrid1.Cells[5, I + 1] := FormatFloat(',0.00', P.PVenda);
    DBGrid1.Cells[6, I + 1] := P.Marca;
    DBGrid1.Cells[7, I + 1] := FormatFloat('0.###', P.QtUnitCx);
    DBGrid1.Cells[8, I + 1] := 'A';  // qryPRODUTOIAT (campo calculado, sempre 'A')
    DBGrid1.Cells[9, I + 1] := P.Aliquota;
    DBGrid1.Cells[10, I + 1] := 'T'; // qryPRODUTOIPPT (campo calculado, sempre 'T')
  end;
  DBGrid1.Row := 1;
  if DBGrid1.CanFocus then
    DBGrid1.SetFocus;
end;

procedure TFrmLocalizarProduto.Escolher;
var
  I: Integer;
begin
  I := DBGrid1.Row - 1;
  if (I < 0) or (I > High(FProdutos)) then
    Exit;
  FCodBarra := FormatFloat('0', FProdutos[I].CodBarra);
  ModalResult := mrOk;
end;

procedure TFrmLocalizarProduto.DBGrid1KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    Escolher;
  end;
end;

procedure TFrmLocalizarProduto.BtnMinimizarClick(Sender: TObject);
begin
  Application.Minimize;
end;

procedure TFrmLocalizarProduto.btnFecharClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

end.
