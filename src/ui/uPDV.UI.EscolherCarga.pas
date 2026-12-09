unit uPDV.UI.EscolherCarga;

{ Escolha do que forçar na carga do F5 no mesmo dia (extensão Jurunense; o 2030 só tem
  "Ativar carga completa"). Marca os flags ATUALIZA* no PCCAIXA; flags com data usam
  ULTIMAATU* (carga incremental desde a última atualização). }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  uPDV.UI.Tema;

type
  TFrmEscolherCarga = class(TForm)
    pnTitulo: TPanel;
    lblTitulo: TLabel;
    lblAjuda: TLabel;
    chkCliente: TCheckBox;
    chkProduto: TCheckBox;
    chkPreco: TCheckBox;
    chkEmpregado: TCheckBox;
    chkPlanoForma: TCheckBox;
    chkFiscal: TCheckBox;
    chkCompleta: TCheckBox;
    btnClientes: TButton;
    btnCliProd: TButton;
    btnTudo: TButton;
    btnLimpar: TButton;
    btnOk: TBitBtn;
    btnCancelar: TBitBtn;
  private
    procedure Preparar;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure chkCompletaClick(Sender: TObject);
    procedure btnClientesClick(Sender: TObject);
    procedure btnCliProdClick(Sender: TObject);
    procedure btnTudoClick(Sender: TObject);
    procedure btnLimparClick(Sender: TObject);
    procedure btnOkClick(Sender: TObject);
    function MontarFlags: TArray<string>;
  public
    { Devolve True se confirmou; AFlags são os nomes ATUALIZA* a marcar com 'S'. }
    class function Executar(out AFlags: TArray<string>): Boolean;
  end;

implementation

{$R *.dfm}

class function TFrmEscolherCarga.Executar(out AFlags: TArray<string>): Boolean;
var
  F: TFrmEscolherCarga;
begin
  SetLength(AFlags, 0);
  F := TFrmEscolherCarga.Create(nil);
  try
    F.Preparar;
    Result := F.ShowModal = mrOk;
    if Result then
      AFlags := F.MontarFlags;
  finally
    F.Free;
  end;
end;

procedure TFrmEscolherCarga.Preparar;
begin
  Color := JURU_AZUL;
  Font.Name := 'Arial';
  KeyPreview := True;
  OnKeyDown := FormKeyDown;
  chkCompleta.OnClick := chkCompletaClick;
  btnClientes.OnClick := btnClientesClick;
  btnCliProd.OnClick := btnCliProdClick;
  btnTudo.OnClick := btnTudoClick;
  btnLimpar.OnClick := btnLimparClick;
  btnOk.OnClick := btnOkClick;
  btnCancelar.ModalResult := mrCancel;
  chkCliente.Checked := True;
end;

procedure TFrmEscolherCarga.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_F6:
      begin
        Key := 0;
        btnOkClick(Self);
      end;
    VK_ESCAPE:
      begin
        Key := 0;
        ModalResult := mrCancel;
      end;
  end;
end;

procedure TFrmEscolherCarga.chkCompletaClick(Sender: TObject);
begin
  if chkCompleta.Checked then
  begin
    chkCliente.Checked := True;
    chkProduto.Checked := True;
    chkPreco.Checked := True;
    chkEmpregado.Checked := True;
    chkPlanoForma.Checked := True;
    chkFiscal.Checked := True;
  end;
end;

procedure TFrmEscolherCarga.btnClientesClick(Sender: TObject);
begin
  btnLimparClick(Self);
  chkCliente.Checked := True;
  chkCompleta.Checked := False;
end;

procedure TFrmEscolherCarga.btnCliProdClick(Sender: TObject);
begin
  btnLimparClick(Self);
  chkCliente.Checked := True;
  chkProduto.Checked := True;
  chkPreco.Checked := True;
  chkCompleta.Checked := False;
end;

procedure TFrmEscolherCarga.btnTudoClick(Sender: TObject);
begin
  chkCompleta.Checked := True;
  chkCompletaClick(Self);
end;

procedure TFrmEscolherCarga.btnLimparClick(Sender: TObject);
begin
  chkCliente.Checked := False;
  chkProduto.Checked := False;
  chkPreco.Checked := False;
  chkEmpregado.Checked := False;
  chkPlanoForma.Checked := False;
  chkFiscal.Checked := False;
  chkCompleta.Checked := False;
end;

procedure TFrmEscolherCarga.btnOkClick(Sender: TObject);
begin
  if Length(MontarFlags) = 0 then
  begin
    MessageDlg('Marque ao menos um grupo para atualizar.', mtWarning, [mbOK], 0);
    Exit;
  end;
  ModalResult := mrOk;
end;

function TFrmEscolherCarga.MontarFlags: TArray<string>;
var
  L: TStringList;
  I: Integer;
begin
  if chkCompleta.Checked then
  begin
    Result := [
      'ATUALIZAPCCOMISSAOUSUR', 'ATUALIZAPCCOMISSAOPLPAG', 'ATUALIZACESTABASICA', 'ATUALIZAPLANO',
      'ATUALIZAFORMAPG', 'ATUALIZAEMPREGADO', 'ATUALIZALAYOUT', 'ATUALIZASETOR', 'ATUALIZATRIBUTACAO',
      'ATUALIZACLIENTE', 'ATUALIZACFO', 'ATUALIZAPRODUTO', 'ATUALIZAPRECOEMBALAGEM', 'ATUALIZAPRECOREGIAO'];
    Exit;
  end;
  L := TStringList.Create;
  try
    L.Duplicates := dupIgnore;
    L.CaseSensitive := False;
    if chkCliente.Checked then
      L.Add('ATUALIZACLIENTE');
    if chkProduto.Checked then
      L.Add('ATUALIZAPRODUTO');
    if chkPreco.Checked then
    begin
      L.Add('ATUALIZAPRECOREGIAO');
      L.Add('ATUALIZAPRECOEMBALAGEM');
      L.Add('ATUALIZACESTABASICA');
    end;
    if chkEmpregado.Checked then
      L.Add('ATUALIZAEMPREGADO');
    if chkPlanoForma.Checked then
    begin
      L.Add('ATUALIZAPLANO');
      L.Add('ATUALIZAFORMAPG');
      L.Add('ATUALIZAPCCOMISSAOPLPAG');
      L.Add('ATUALIZAPCCOMISSAOUSUR');
    end;
    if chkFiscal.Checked then
    begin
      L.Add('ATUALIZALAYOUT');
      L.Add('ATUALIZASETOR');
      L.Add('ATUALIZATRIBUTACAO');
      L.Add('ATUALIZACFO');
    end;
    SetLength(Result, L.Count);
    for I := 0 to L.Count - 1 do
      Result[I] := L[I];
  finally
    L.Free;
  end;
end;

end.
