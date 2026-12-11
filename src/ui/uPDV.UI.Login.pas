unit uPDV.UI.Login;

{ Login do operador. O .dfm é o frm00002 (Unt00002) do 2030 convertido para VCL padrão: mesmos campos
  (Matrícula, Senha, Base), mesmas posições e os quatro botões grandes com as mesmas legendas e teclas
  (F6 Entrar, F7 Cancelar, F8 Parâmetros, F2 Conf.Senha). Marca do fornecedor trocada pelo logo Jurunense
  e o degradê do topo pelo azul Jurunense. Ver docs/REGRAS-UI.md. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  uPDV.Tipos, uPDV.Config, uPDV.Conexoes, uPDV.Servico.Login, uPDV.Repo.Parametros,
  uPDV.UI.Tema, uPDV.UI.Parametros, uPDV.UI.SenhaADM;

type
  TFrmLogin = class(TForm)
    Label3: TLabel;
    Label2: TLabel;
    Label1: TLabel;
    lblVersao: TLabel;
    Shape9: TShape;
    Shape1: TShape;
    Shape2: TShape;
    LbCaixaNotaFiscal: TLabel;
    cbBASE: TComboBox;
    fnMATRICULA: TEdit;
    edSENHA: TEdit;
    pnPaf: TPanel;
    pnMenuFiscalInativo: TPanel;
    btnEntrar: TSpeedButton;
    cxButton2: TSpeedButton;
    cxButton3: TSpeedButton;
    cxButton1: TSpeedButton;
    pnWallpaper: TPanel;
    pnLogoPC: TPanel;
    imgLogo: TImage;
    imgOriginal: TImage;
    Image1: TImage;
    Label4: TLabel;
    Label5: TLabel;
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    FContexto: TContextoPDV;
    procedure Preparar;
    procedure Entrar;
    procedure AbrirParametros;
    procedure AbrirConfSenha;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnEntrarClick(Sender: TObject);
    procedure btnCancelarClick(Sender: TObject);
    procedure btnParametrosClick(Sender: TObject);
    procedure btnConfSenhaClick(Sender: TObject);
  public
    class function Executar(AConfig: TPDVConfig; AConexoes: TConexoes;
      out AContexto: TContextoPDV): Boolean;
  end;

implementation

{$R *.dfm}

const
  VERSAO_PDV = 'PoC 0.2';

class function TFrmLogin.Executar(AConfig: TPDVConfig; AConexoes: TConexoes;
  out AContexto: TContextoPDV): Boolean;
var
  F: TFrmLogin;
begin
  F := TFrmLogin.Create(nil);
  try
    F.FConfig := AConfig;
    F.FConexoes := AConexoes;
    F.Preparar;
    Result := F.ShowModal = mrOk;
    if Result then
      AContexto := F.FContexto;
  finally
    F.Free;
  end;
end;

procedure TFrmLogin.Preparar;
begin
  OnKeyDown := FormKeyDown;
  btnEntrar.OnClick := btnEntrarClick;
  cxButton1.OnClick := btnCancelarClick;
  { F8 / F2: mesmos fluxos do Unt00002 (actParametros / actConfigurarSenha). }
  cxButton2.Enabled := True;
  cxButton3.Enabled := True;
  cxButton2.OnClick := btnParametrosClick;
  cxButton3.OnClick := btnConfSenhaClick;
  { Informações do PAF-ECF não se aplicam à NFC-e. }
  pnPaf.Visible := False;

  lblVersao.Caption := Format(lblVersao.Caption, [VERSAO_PDV]);
  LbCaixaNotaFiscal.Caption := Format(LbCaixaNotaFiscal.Caption, ['NFC-e']);
  cbBASE.Items.Text := FConfig.OraBanco;
  cbBASE.ItemIndex := 0;
  ActiveControl := fnMATRICULA;
end;

procedure TFrmLogin.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_F6:
      begin
        Key := 0;
        Entrar;
      end;
    VK_F7, VK_ESCAPE:
      begin
        Key := 0;
        ModalResult := mrCancel;
      end;
    VK_F8:
      begin
        Key := 0;
        AbrirParametros;
      end;
    VK_F2:
      begin
        Key := 0;
        AbrirConfSenha;
      end;
    VK_RETURN:
      begin
        Key := 0;
        if ActiveControl = edSENHA then
          Entrar
        else
          SelectNext(ActiveControl, True, True);
      end;
  end;
end;

procedure TFrmLogin.btnEntrarClick(Sender: TObject);
begin
  Entrar;
end;

procedure TFrmLogin.btnCancelarClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TFrmLogin.btnParametrosClick(Sender: TObject);
begin
  AbrirParametros;
end;

procedure TFrmLogin.btnConfSenhaClick(Sender: TObject);
begin
  AbrirConfSenha;
end;

procedure TFrmLogin.AbrirParametros;
var
  Login: TServicoLogin;
  Ctx: TContextoPDV;
  Repo: TRepoParametros;
begin
  { actParametrosExecute do 2030: zera matrícula/senha e chama AbrireFecharCaixaParametros
    (SolicitarPermissao('Parâmetros') + TFrmParametro). }
  fnMATRICULA.Clear;
  edSENHA.Clear;
  Ctx := Default(TContextoPDV);
  Repo := TRepoParametros.Create(FConexoes);
  try
    Ctx.Parametros := Repo.Carregar;
  finally
    Repo.Free;
  end;
  Login := TServicoLogin.Create(FConfig, FConexoes);
  try
    TFrmParametros.Executar(FConfig, Login, Ctx);
  finally
    Login.Free;
  end;
  ActiveControl := fnMATRICULA;
end;

procedure TFrmLogin.AbrirConfSenha;
begin
  { actConfigurarSenhaExecute: a senha digitada no login deve ser a ADM; senão
    'Senha do usuário ADM Inválida.'; se ok, abre TfrmsenhaADM. }
  if UpperCase(Trim(edSENHA.Text)) <> UpperCase(Trim(FConfig.SenhaADM)) then
  begin
    MessageDlg('Senha do usuário ADM Inválida.', mtWarning, [mbOK], 0);
    edSENHA.SetFocus;
    Exit;
  end;
  fnMATRICULA.Clear;
  if TFrmSenhaADM.Executar(FConfig) then
    { Como o 2030 (FinalizarAplicacao após gravar ORALOGIN.INI). }
    ModalResult := mrCancel
  else
    ActiveControl := edSENHA;
end;

procedure TFrmLogin.Entrar;
var
  Servico: TServicoLogin;
  Cod: Integer;
begin
  if not TryStrToInt(Trim(fnMATRICULA.Text), Cod) then
  begin
    MessageDlg('Informe a matrícula do operador.', mtWarning, [mbOK], 0);
    fnMATRICULA.SetFocus;
    Exit;
  end;

  Servico := TServicoLogin.Create(FConfig, FConexoes);
  try
    try
      FContexto := Servico.Autenticar(Cod, edSENHA.Text);
      ModalResult := mrOk;
    except
      on E: EPDVErro do
      begin
        MessageDlg(E.Message, mtWarning, [mbOK], 0);
        edSENHA.Clear;
        edSENHA.SetFocus;
      end;
    end;
  finally
    Servico.Free;
  end;
end;

end.
