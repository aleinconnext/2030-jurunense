unit uPDV.UI.Observacao;

{ Observação da venda (botão &OBS / tecla O no fechamento). O .dfm é o frmObservacao (ufrmObservacao)
  do 2030 convertido pelo tools/conversor-dfm: Memo1 + Confirmar/Cancelar e moldura em azul Jurunense.

  Como no 2030 (sbObservacaoClick / Button1Click): devolve o texto do memo (MaxLength 75); a gravação em
  NFSAID.OBS corta em 40 caracteres. Esc ou Cancelar fecha sem alterar. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  uPDV.UI.Tema;

type
  TFrmObservacao = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    Button1: TButton;
    Memo1: TMemo;
    Button2: TButton;
  private
    FConfirmado: Boolean;
    procedure Preparar(const ATexto: string);
    procedure FormShow(Sender: TObject);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure Button1Click(Sender: TObject);
    procedure Button2Click(Sender: TObject);
  public
    { Devolve True se confirmou; ATexto sai com o conteúdo do memo. }
    class function Executar(var ATexto: string): Boolean;
  end;

implementation

{$R *.dfm}

class function TFrmObservacao.Executar(var ATexto: string): Boolean;
var
  F: TFrmObservacao;
begin
  F := TFrmObservacao.Create(nil);
  try
    F.Preparar(ATexto);
    F.ShowModal;
    Result := F.FConfirmado;
    if Result then
      ATexto := F.Memo1.Text;
  finally
    F.Free;
  end;
end;

procedure TFrmObservacao.Preparar(const ATexto: string);
begin
  KeyPreview := True;
  OnShow := FormShow;
  OnKeyPress := FormKeyPress;
  Button1.OnClick := Button1Click;
  Button2.OnClick := Button2Click;
  btnFecharRotina.OnClick := Button2Click;
  Memo1.Text := ATexto;
  FConfirmado := False;
end;

procedure TFrmObservacao.FormShow(Sender: TObject);
begin
  if Memo1.CanFocus then
    Memo1.SetFocus;
end;

procedure TFrmObservacao.FormKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #27 then
  begin
    Key := #0;
    Button2Click(nil);
  end;
end;

procedure TFrmObservacao.Button1Click(Sender: TObject);
begin
  FConfirmado := True;
  ModalResult := mrOk;
end;

procedure TFrmObservacao.Button2Click(Sender: TObject);
begin
  FConfirmado := False;
  ModalResult := mrCancel;
end;

end.
