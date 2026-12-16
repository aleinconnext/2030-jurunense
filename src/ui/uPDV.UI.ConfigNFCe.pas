unit uPDV.UI.ConfigNFCe;

{ Configurações NFC-e (Utilitários → NFC-e → Configurações / uFrmConfiguracaoNFCe).
  Layout e legendas do DFM original (caminho, senha, IdToken/CSC, tipo emissão, F5/F1/Esc).
  Certificado A1 + CSC vêm da rotina 535 (PARAMETRO); o .ini guarda PathSchemas/SSL e fallback.
  "Registrar DLL" do DocFiscal/2097 não se aplica (ACBrNFe embutido). }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, System.IniFiles,
  System.Math, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  uPDV.Config, uPDV.Tipos, uPDV.UI.Tema, uPDV.Servico.NFCe;

type
  TFrmConfigNFCe = class(TForm)
    lblTitulo: TLabel;
    Label43: TLabel;
    Label3: TLabel;
    Label32: TLabel;
    Label1: TLabel;
    Label2: TLabel;
    Label25: TLabel;
    Label33: TLabel;
    Label34: TLabel;
    Label5: TLabel;
    Label6: TLabel;
    Label4: TLabel;
    lblMensagem1: TLabel;
    cbTipoCriptografia: TComboBox;
    cbTipoEmissao: TComboBox;
    edtVersao: TEdit;
    edtCaminho: TEdit;
    edtSenha: TEdit;
    edtNumSerie: TEdit;
    edtIdToken: TEdit;
    edtToken: TEdit;
    edtCNPJCPF: TEdit;
    edtDtValidade: TEdit;
    chkHabilitado: TCheckBox;
  private
    FConfig: TPDVConfig;
    FContexto: TContextoPDV;
    procedure Preparar;
    procedure CarregarCampos;
    procedure AtualizarStatus;
    procedure SalvarIni;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    class procedure Executar(AConfig: TPDVConfig); overload;
    class procedure Executar(AConfig: TPDVConfig; const AContexto: TContextoPDV); overload;
  end;

implementation

{$R *.dfm}

class procedure TFrmConfigNFCe.Executar(AConfig: TPDVConfig);
begin
  Executar(AConfig, Default(TContextoPDV));
end;

class procedure TFrmConfigNFCe.Executar(AConfig: TPDVConfig; const AContexto: TContextoPDV);
var
  F: TFrmConfigNFCe;
begin
  F := TFrmConfigNFCe.Create(nil);
  try
    F.FConfig := AConfig;
    F.FContexto := AContexto;
    F.Preparar;
    F.CarregarCampos;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmConfigNFCe.Preparar;
begin
  Color := JURU_AZUL;
  KeyPreview := True;
  OnKeyDown := FormKeyDown;
  edtVersao.Text := '4.00';
  if Trim(FContexto.Parametros.CpfCnpj) <> '' then
    edtCNPJCPF.Text := FContexto.Parametros.CpfCnpj;
  if FContexto.Parametros.NumCxFiscal > 0 then
    edtNumSerie.Text := IntToStr(FContexto.Parametros.NumCxFiscal);
end;

procedure TFrmConfigNFCe.CarregarCampos;
begin
  { Com certificado da 535, os campos de A1/CSC ficam somente leitura (fonte WinThor). }
  if FContexto.Parametros.Certificado535Pronto then
  begin
    chkHabilitado.Checked := True;
    edtCaminho.Text := '(rotina 535 — CERTIFICADOA1)';
    edtSenha.Text := StringOfChar('*', Min(8, Length(FContexto.Parametros.SenhaCertificado)));
    edtIdToken.Text := FContexto.Parametros.IdTokenCertificadoA1;
    edtToken.Text := StringOfChar('*', Min(8, Length(FContexto.Parametros.TokenCertificadoA1)));
    edtCaminho.ReadOnly := True;
    edtSenha.ReadOnly := True;
    edtIdToken.ReadOnly := True;
    edtToken.ReadOnly := True;
  end
  else
  begin
    chkHabilitado.Checked := FConfig.NFCe.Habilitado;
    edtCaminho.Text := FConfig.NFCe.Certificado;
    edtSenha.Text := FConfig.NFCe.SenhaCertificado;
    edtIdToken.Text := FConfig.NFCe.IdCSC;
    edtToken.Text := FConfig.NFCe.CSC;
    edtCaminho.ReadOnly := False;
    edtSenha.ReadOnly := False;
    edtIdToken.ReadOnly := False;
    edtToken.ReadOnly := False;
  end;
  if SameText(FConfig.NFCe.Ambiente, 'P') then
    cbTipoEmissao.ItemIndex := 0
  else
    cbTipoEmissao.ItemIndex := 1;
  if FConfig.NFCe.SSLLib = 1 then
    cbTipoCriptografia.ItemIndex := 1
  else
    cbTipoCriptografia.ItemIndex := 0;
  AtualizarStatus;
end;

procedure TFrmConfigNFCe.AtualizarStatus;
var
  Svc: TServicoNFCe;
begin
  FConfig.NFCe.Habilitado := chkHabilitado.Checked or FContexto.Parametros.Certificado535Pronto;
  if cbTipoEmissao.ItemIndex = 0 then
    FConfig.NFCe.Ambiente := 'P'
  else
    FConfig.NFCe.Ambiente := 'H';
  if cbTipoCriptografia.ItemIndex = 1 then
    FConfig.NFCe.SSLLib := 1
  else
    FConfig.NFCe.SSLLib := 4;
  if not FContexto.Parametros.Certificado535Pronto then
  begin
    FConfig.NFCe.Certificado := Trim(edtCaminho.Text);
    FConfig.NFCe.SenhaCertificado := edtSenha.Text;
    FConfig.NFCe.IdCSC := Trim(edtIdToken.Text);
    FConfig.NFCe.CSC := Trim(edtToken.Text);
  end;
  Svc := TServicoNFCe.Create(FConfig);
  try
    lblMensagem1.Caption := Svc.StatusConfiguracao(FContexto.Parametros);
  finally
    Svc.Free;
  end;
end;

procedure TFrmConfigNFCe.SalvarIni;
var
  Ini: TMemIniFile;
begin
  AtualizarStatus;
  Ini := TMemIniFile.Create(FConfig.Arquivo);
  try
    if chkHabilitado.Checked then
      Ini.WriteString('NFCe', 'Habilitado', 'S')
    else
      Ini.WriteString('NFCe', 'Habilitado', 'N');
    Ini.WriteString('NFCe', 'Ambiente', FConfig.NFCe.Ambiente);
    Ini.WriteString('NFCe', 'Certificado', Trim(edtCaminho.Text));
    Ini.WriteString('NFCe', 'SenhaCertificado', edtSenha.Text);
    Ini.WriteString('NFCe', 'IdCSC', Trim(edtIdToken.Text));
    Ini.WriteString('NFCe', 'CSC', Trim(edtToken.Text));
    Ini.WriteInteger('NFCe', 'SSLLib', FConfig.NFCe.SSLLib);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
  FConfig.Carregar;
  CarregarCampos;
  MensagemInforma('Configuração NFC-e gravada no PDV2030.ini.');
end;

procedure TFrmConfigNFCe.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift <> [] then
    Exit;
  case Key of
    VK_F1:
      begin
        Key := 0;
        SalvarIni;
      end;
    VK_F5:
      begin
        Key := 0;
        AtualizarStatus;
      end;
    VK_ESCAPE:
      begin
        Key := 0;
        ModalResult := mrCancel;
      end;
  end;
end;

end.