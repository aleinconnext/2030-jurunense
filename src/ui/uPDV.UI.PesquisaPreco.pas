unit uPDV.UI.PesquisaPreco;

{ C - pesquisa de preço. O .dfm é o frm00100 (Unt00100) do 2030, convertido pelo tools/conversor-dfm a
  partir de 2030-eng-reversa\fontes\Unt00100.dfm: mesmos componentes, posições e fontes; fundo azul Jurunense.

  Como no 2030 (fontes\analise\Unt00100.asm.txt):
    - Enter no código (edCODBARRA) busca o produto pelo código de barras ou pelo código
      (Tfrm00001.prc_BuscaPrecoEncontrado) e mostra descrição, embalagem, unidade, quantidade por caixa
      e preço, com a foto do produto (PRODUTO.DIRFOTOPROD) ou, sem foto, o logo da loja (ExibirFotoProduto).
    - Não achou: 'Produto não Localizado'. O código é limpo depois de cada busca.
    - Esc fecha. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  uPDV.Repo.Produtos, uPDV.UI.Tema;

type
  TFrmPesquisaPreco = class(TForm)
    lblNomeEmpresa: TLabel;
    Label1: TLabel;
    Label23: TLabel;
    Label2: TLabel;
    BtnMinimizar: TSpeedButton;
    btnFechar: TSpeedButton;
    imgFOTO: TImage;
    edCODBARRA: TEdit;
    Panel2: TPanel;
    DBEdit5: TEdit;
    Panel3: TPanel;
    DBEdit4: TEdit;
    DBEdit3: TEdit;
    DBEdit2: TEdit;
    Panel9: TPanel;
    DBEdit1: TEdit;
  private
    FRepo: TRepoProdutos;
    FCodFilial: string;
    FLogo: TPicture;
    procedure Preparar;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edCODBARRAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure BtnMinimizarClick(Sender: TObject);
    procedure btnFecharClick(Sender: TObject);
    procedure ExibirFotoProduto(const ADirFotoProd: string);
    procedure Limpar;
  public
    destructor Destroy; override;
    class procedure Executar(ARepo: TRepoProdutos; const ACodFilial: string);
  end;

implementation

{$R *.dfm}

class procedure TFrmPesquisaPreco.Executar(ARepo: TRepoProdutos; const ACodFilial: string);
var
  F: TFrmPesquisaPreco;
begin
  F := TFrmPesquisaPreco.Create(Application);
  try
    F.FRepo := ARepo;
    F.FCodFilial := ACodFilial;
    F.Preparar;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

destructor TFrmPesquisaPreco.Destroy;
begin
  FLogo.Free;
  inherited;
end;

procedure TFrmPesquisaPreco.Preparar;
begin
  OnKeyDown := FormKeyDown;
  edCODBARRA.OnKeyDown := edCODBARRAKeyDown;
  edCODBARRA.NumbersOnly := True;
  BtnMinimizar.OnClick := BtnMinimizarClick;
  btnFechar.OnClick := btnFecharClick;
  { Logo da loja (Logo.png/jpg/bmp na pasta do exe) ou o logo Jurunense do .dfm, para quando não há foto. }
  CarregarLogoLoja(imgFOTO);
  FLogo := TPicture.Create;
  FLogo.Assign(imgFOTO.Picture);
  ActiveControl := edCODBARRA;
end;

procedure TFrmPesquisaPreco.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

procedure TFrmPesquisaPreco.Limpar;
begin
  DBEdit1.Text := '';
  DBEdit2.Text := '';
  DBEdit3.Text := '';
  DBEdit4.Text := '';
  DBEdit5.Text := '';
end;

procedure TFrmPesquisaPreco.ExibirFotoProduto(const ADirFotoProd: string);
begin
  if (ADirFotoProd <> '') and FileExists(ADirFotoProd) then
  begin
    try
      imgFOTO.Picture.LoadFromFile(ADirFotoProd);
      Exit;
    except
      { formato de imagem não suportado: mostra o logo }
    end;
  end;
  imgFOTO.Picture.Assign(FLogo);
end;

procedure TFrmPesquisaPreco.edCODBARRAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  P: TPrecoProduto;
begin
  if Key <> VK_RETURN then
    Exit;
  Key := 0;
  if FRepo.BuscarPreco(edCODBARRA.Text, FCodFilial, P) then
  begin
    DBEdit1.Text := P.Descricao;
    DBEdit2.Text := P.Embalagem;
    DBEdit3.Text := P.Unidade;
    DBEdit4.Text := FormatFloat('0.###', P.QtUnitCx);
    DBEdit5.Text := FormatFloat(',0.00;-,0.00', P.PVenda);
    ExibirFotoProduto(P.DirFotoProd);
  end
  else
  begin
    Limpar;
    ExibirFotoProduto('');
    MessageDlg('Produto não Localizado', mtInformation, [mbOK], 0);
  end;
  edCODBARRA.Text := '';
end;

procedure TFrmPesquisaPreco.BtnMinimizarClick(Sender: TObject);
begin
  Application.Minimize;
end;

procedure TFrmPesquisaPreco.btnFecharClick(Sender: TObject);
begin
  Close;
end;

end.
