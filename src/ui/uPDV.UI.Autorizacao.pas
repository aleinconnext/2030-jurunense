unit uPDV.UI.Autorizacao;

{ Senha de supervisor (frm00900 / Unt00900). O .dfm vem do conversor (tools/conversor-dfm) a partir de
  fontes\Unt00900.dfm: mesmos campos, posicoes e legendas; fundo clHotLight -> azul Jurunense; TFnpNumericEdit
  da matricula virou TEdit numerico.

  Como no 2030 (Tfrm00900.SolicitarPermissao / edSENHAKeyDown):
    - Caption = "<motivo> - Senha";
    - Enter na matricula vai para a senha; Enter na senha valida no EMPREGADO local (SENHA em maiusculas);
    - sucesso -> mrOk e devolve o CODFUNC do autorizador; falha -> "Usuario/Senha nao Autorizado";
    - Esc cancela.
  Usada no desconto do fechamento (D), na sangria/suprimento quando PARAMETRO.SENHASANGSUPR = S, e em
  outras liberacoes futuras (reimpressao, cancelamento). }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  uPDV.Servico.Login, uPDV.UI.Tema;

type
  TFrmAutorizacao = class(TForm)
    lblNomeEmpresa: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    Label1: TLabel;
    edSENHA: TEdit;
    fnMATRICULA: TEdit;
  private
    FLogin: TServicoLogin;
    FCodFuncAuth: Integer;
    procedure Preparar(const ATitulo: string);
    procedure Validar;
    procedure Cancelar;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure fnMATRICULAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edSENHAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    { SolicitarPermissao: devolve True se autorizou; ACodFuncAuth e a matricula do autorizador. }
    class function SolicitarPermissao(ALogin: TServicoLogin; const ATitulo: string;
      out ACodFuncAuth: Integer): Boolean; overload;
    class function SolicitarPermissao(ALogin: TServicoLogin; const ATitulo: string): Boolean; overload;
  end;

implementation

{$R *.dfm}

class function TFrmAutorizacao.SolicitarPermissao(ALogin: TServicoLogin; const ATitulo: string;
  out ACodFuncAuth: Integer): Boolean;
var
  F: TFrmAutorizacao;
begin
  ACodFuncAuth := 0;
  F := TFrmAutorizacao.Create(nil);
  try
    F.FLogin := ALogin;
    F.Preparar(ATitulo);
    Result := F.ShowModal = mrOk;
    if Result then
      ACodFuncAuth := F.FCodFuncAuth;
  finally
    F.Free;
  end;
end;

class function TFrmAutorizacao.SolicitarPermissao(ALogin: TServicoLogin; const ATitulo: string): Boolean;
var
  Cod: Integer;
begin
  Result := SolicitarPermissao(ALogin, ATitulo, Cod);
end;

procedure TFrmAutorizacao.Preparar(const ATitulo: string);
begin
  KeyPreview := True;
  OnShow := FormShow;
  OnKeyDown := FormKeyDown;
  fnMATRICULA.OnKeyDown := fnMATRICULAKeyDown;
  edSENHA.OnKeyDown := edSENHAKeyDown;
  { Literal do SolicitarPermissao do 2030. }
  Caption := Format('%s - Senha', [ATitulo]);
  if Trim(ATitulo) <> '' then
    lblNomeEmpresa.Caption := ATitulo;
  fnMATRICULA.Text := '';
  edSENHA.Text := '';
  FCodFuncAuth := 0;
end;

procedure TFrmAutorizacao.FormShow(Sender: TObject);
begin
  if fnMATRICULA.CanFocus then
    fnMATRICULA.SetFocus;
end;

procedure TFrmAutorizacao.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Key := 0;
    Cancelar;
  end;
end;

procedure TFrmAutorizacao.fnMATRICULAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key <> VK_RETURN then
    Exit;
  Key := 0;
  if edSENHA.CanFocus then
    edSENHA.SetFocus;
end;

procedure TFrmAutorizacao.edSENHAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key <> VK_RETURN then
    Exit;
  Key := 0;
  Validar;
end;

procedure TFrmAutorizacao.Validar;
var
  Mat: Integer;
begin
  Mat := StrToIntDef(Trim(fnMATRICULA.Text), 0);
  if (Mat <= 0) or (not FLogin.ConfereSenha(Mat, edSENHA.Text)) then
  begin
    MensagemInforma('Usuário/Senha não Autorizado');
    edSENHA.Clear;
    if edSENHA.CanFocus then
      edSENHA.SetFocus;
    Exit;
  end;
  FCodFuncAuth := Mat;
  ModalResult := mrOk;
end;

procedure TFrmAutorizacao.Cancelar;
begin
  ModalResult := mrCancel;
end;

end.
