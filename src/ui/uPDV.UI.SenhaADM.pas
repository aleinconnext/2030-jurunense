unit uPDV.UI.SenhaADM;

{ F2 Conf.Senha do login (frm00002 → TfrmsenhaADM do 2030).
  No original: valida a senha ADM digitada no login (padrão PCINF1979 / BuscaSenhaADM)
  e abre a tela "Configuração banco de dados" (Oracle + troca da senha ADM).
  Aqui grava [Oracle] e SenhaADM no PDV2030.ini (equivalente ao ORALOGIN.INI).
  "Alterar tnsnames.ora" permanece no lugar, desabilitado. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.Buttons,
  FireDAC.Stan.Def, FireDAC.Phys, FireDAC.Phys.Oracle, FireDAC.Comp.Client,
  uPDV.Config, uPDV.Infra.VendorLib, uPDV.UI.Tema;

type
  TFrmSenhaADM = class(TForm)
    Label1: TLabel;
    Label2: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    Label5: TLabel;
    Label6: TLabel;
    Label7: TLabel;
    Label8: TLabel;
    Label9: TLabel;
    Label10: TLabel;
    edtStringBD: TEdit;
    edtUsuario: TEdit;
    edtsenhaBD: TEdit;
    edtSenhaAtual: TEdit;
    edSENHAADM: TEdit;
    edtsenhaADM2: TEdit;
    edtDiretorioBIN: TEdit;
    btnTesteConexao: TButton;
    Button1: TButton;
    BitBtn1: TBitBtn;
    BitBtn2: TBitBtn;
  private
    FConfig: TPDVConfig;
    procedure Preparar;
    procedure CarregarCampos;
    procedure Confirmar;
    procedure TestarConexao;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure BitBtn1Click(Sender: TObject);
    procedure BitBtn2Click(Sender: TObject);
    procedure btnTesteConexaoClick(Sender: TObject);
    procedure Button1Click(Sender: TObject);
  public
    { True se gravou o .ini (o login deve encerrar para reler a conexão). }
    class function Executar(AConfig: TPDVConfig): Boolean;
  end;

implementation

{$R *.dfm}

class function TFrmSenhaADM.Executar(AConfig: TPDVConfig): Boolean;
var
  F: TFrmSenhaADM;
begin
  F := TFrmSenhaADM.Create(nil);
  try
    F.FConfig := AConfig;
    F.Preparar;
    F.CarregarCampos;
    Result := F.ShowModal = mrOk;
  finally
    F.Free;
  end;
end;

procedure TFrmSenhaADM.Preparar;
begin
  Color := JURU_AZUL;
  KeyPreview := True;
  OnKeyDown := FormKeyDown;
  BitBtn1.OnClick := BitBtn1Click;
  BitBtn2.OnClick := BitBtn2Click;
  btnTesteConexao.OnClick := btnTesteConexaoClick;
  Button1.OnClick := Button1Click;
  Button1.Enabled := False;
end;

procedure TFrmSenhaADM.CarregarCampos;
begin
  edtStringBD.Text := FConfig.OraBanco;
  edtUsuario.Text := FConfig.OraUsuario;
  edtsenhaBD.Text := FConfig.OraSenha;
  edtDiretorioBIN.Text := FConfig.DirAtualizacao;
  edtSenhaAtual.Clear;
  edSENHAADM.Clear;
  edtsenhaADM2.Clear;
end;

procedure TFrmSenhaADM.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift <> [] then
    Exit;
  case Key of
    VK_ESCAPE:
      begin
        Key := 0;
        ModalResult := mrCancel;
      end;
    VK_RETURN:
      begin
        Key := 0;
        Confirmar;
      end;
  end;
end;

procedure TFrmSenhaADM.BitBtn1Click(Sender: TObject);
begin
  Confirmar;
end;

procedure TFrmSenhaADM.BitBtn2Click(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TFrmSenhaADM.Button1Click(Sender: TObject);
begin
  MessageDlg('Função do 2030 ainda não disponível nesta versão do PDV.', mtInformation, [mbOK], 0);
end;

procedure TFrmSenhaADM.btnTesteConexaoClick(Sender: TObject);
begin
  TestarConexao;
end;

procedure TFrmSenhaADM.TestarConexao;
var
  Conn: TFDConnection;
  Link: TFDPhysOracleDriverLink;
  Banco, Usuario, Senha, VendorLib, Aviso: string;
begin
  Banco := Trim(edtStringBD.Text);
  Usuario := Trim(edtUsuario.Text);
  Senha := Trim(edtsenhaBD.Text);
  if Banco = '' then
  begin
    MessageDlg('Informe a string de conexão Oracle.', mtWarning, [mbOK], 0);
    edtStringBD.SetFocus;
    Exit;
  end;
  VendorLib := ResolverOracleVendorLib(FConfig.OraVendorLib, Aviso);
  if (Trim(VendorLib) = '') or (not FileExists(VendorLib)) or (not EhDllWin32(VendorLib)) then
  begin
    MessageDlg(
      'Não há oci.dll 32-bit na pasta do executável.'#13#13 + Aviso + #13#13 +
      'Copie o Instant Client Oracle 32-bit para a mesma pasta do PDV2030.exe.',
      mtError, [mbOK], 0);
    Exit;
  end;
  Link := TFDPhysOracleDriverLink.Create(nil);
  Conn := TFDConnection.Create(nil);
  try
    try
      Link.VendorLib := VendorLib;
      GarantirPastaNoPath(ExtractFilePath(VendorLib));
      Conn.LoginPrompt := False;
      Conn.Params.Clear;
      Conn.Params.DriverID := 'Ora';
      Conn.Params.Database := Banco;
      Conn.Params.UserName := Usuario;
      Conn.Params.Password := Senha;
      Conn.Params.Add('CharacterSet=UTF8');
      Conn.Connected := True;
      FConfig.OraVendorLib := VendorLib;
      MessageDlg('Conexão realizada com sucesso!'#13#13 + 'VendorLib: ' + VendorLib,
        mtInformation, [mbOK], 0);
    except
      on E: Exception do
        MessageDlg(
          'Falha ao realizar conexão!'#13#13'Erro original:'#13 + E.Message + #13#13 +
          'VendorLib: ' + VendorLib + #13 + Aviso,
          mtError, [mbOK], 0);
    end;
  finally
    if Conn.Connected then
      Conn.Connected := False;
    Conn.Free;
    Link.Free;
  end;
end;

procedure TFrmSenhaADM.Confirmar;
var
  NovaSenha: string;
begin
  { BitBtn1Click do 2030: confere senha ADM atual e nova/confirmação. }
  if UpperCase(Trim(edtSenhaAtual.Text)) <> UpperCase(Trim(FConfig.SenhaADM)) then
  begin
    MessageDlg('Senha atual incorreta.', mtWarning, [mbOK], 0);
    edtSenhaAtual.SetFocus;
    Exit;
  end;

  NovaSenha := Trim(edSENHAADM.Text);
  if NovaSenha <> '' then
  begin
    if UpperCase(NovaSenha) <> UpperCase(Trim(edtsenhaADM2.Text)) then
    begin
      MessageDlg('Nova senha diferente de confirmar nova senha.', mtWarning, [mbOK], 0);
      edtsenhaADM2.SetFocus;
      Exit;
    end;
  end
  else
    NovaSenha := FConfig.SenhaADM;

  FConfig.OraBanco := Trim(edtStringBD.Text);
  FConfig.OraUsuario := Trim(edtUsuario.Text);
  FConfig.OraSenha := Trim(edtsenhaBD.Text);
  FConfig.SenhaADM := UpperCase(NovaSenha);
  FConfig.DirAtualizacao := Trim(edtDiretorioBIN.Text);
  FConfig.SalvarOracleESenhaADM;

  MessageDlg(
    'Configuração gravada com sucesso no PDV2030.ini.'#13#13 +
    'Rotina será fechada para nova validação destes arquivos.',
    mtInformation, [mbOK], 0);
  ModalResult := mrOk;
end;

end.
