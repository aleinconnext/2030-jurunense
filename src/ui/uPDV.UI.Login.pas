unit uPDV.UI.Login;

{ Tela de login do operador. Montada em código (sem .dfm) para manter a PoC simples. }

interface

uses
  System.SysUtils, System.Classes, System.UITypes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.Dialogs,
  uPDV.Tipos, uPDV.Config, uPDV.Conexoes, uPDV.Servico.Login;

type
  TFrmLogin = class(TForm)
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    FContexto: TContextoPDV;
    edtCodFunc: TEdit;
    edtSenha: TEdit;
    btnEntrar: TButton;
    btnSair: TButton;
    procedure Montar;
    procedure EntrarClick(Sender: TObject);
  public
    class function Executar(AConfig: TPDVConfig; AConexoes: TConexoes;
      out AContexto: TContextoPDV): Boolean;
  end;

implementation

class function TFrmLogin.Executar(AConfig: TPDVConfig; AConexoes: TConexoes;
  out AContexto: TContextoPDV): Boolean;
var
  F: TFrmLogin;
begin
  F := TFrmLogin.CreateNew(nil);
  try
    F.FConfig := AConfig;
    F.FConexoes := AConexoes;
    F.Montar;
    Result := F.ShowModal = mrOk;
    if Result then
      AContexto := F.FContexto;
  finally
    F.Free;
  end;
end;

procedure TFrmLogin.Montar;

  function Rotulo(const ATexto: string; ATop: Integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := Self;
    Result.Caption := ATexto;
    Result.SetBounds(24, ATop, 200, 20);
  end;

begin
  Caption := 'PDV 2030 - Login do operador';
  Position := poScreenCenter;
  BorderStyle := bsDialog;
  ClientWidth := 320;
  ClientHeight := 190;
  KeyPreview := True;

  Rotulo('Código do operador', 16);
  edtCodFunc := TEdit.Create(Self);
  edtCodFunc.Parent := Self;
  edtCodFunc.NumbersOnly := True;
  edtCodFunc.SetBounds(24, 36, 272, 24);

  Rotulo('Senha', 72);
  edtSenha := TEdit.Create(Self);
  edtSenha.Parent := Self;
  edtSenha.PasswordChar := '*';
  edtSenha.SetBounds(24, 92, 272, 24);

  btnEntrar := TButton.Create(Self);
  btnEntrar.Parent := Self;
  btnEntrar.Caption := '&Entrar';
  btnEntrar.Default := True;
  btnEntrar.SetBounds(120, 140, 85, 30);
  btnEntrar.OnClick := EntrarClick;

  btnSair := TButton.Create(Self);
  btnSair.Parent := Self;
  btnSair.Caption := '&Sair';
  btnSair.Cancel := True;
  btnSair.ModalResult := mrCancel;
  btnSair.SetBounds(211, 140, 85, 30);

  ActiveControl := edtCodFunc;
end;

procedure TFrmLogin.EntrarClick(Sender: TObject);
var
  Servico: TServicoLogin;
  Cod: Integer;
begin
  if not TryStrToInt(Trim(edtCodFunc.Text), Cod) then
  begin
    MessageDlg('Informe o código do operador.', mtWarning, [mbOK], 0);
    edtCodFunc.SetFocus;
    Exit;
  end;

  Servico := TServicoLogin.Create(FConfig, FConexoes);
  try
    try
      FContexto := Servico.Autenticar(Cod, edtSenha.Text);
      ModalResult := mrOk;
    except
      on E: EPDVErro do
      begin
        MessageDlg(E.Message, mtWarning, [mbOK], 0);
        edtSenha.Clear;
        edtSenha.SetFocus;
      end;
    end;
  finally
    Servico.Free;
  end;
end;

end.
