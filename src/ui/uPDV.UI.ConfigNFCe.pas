unit uPDV.UI.ConfigNFCe;

{ Configurações NFC-e (menu Utilitários → NFC-e → Configurações), equivalente ao
  uFrmConfiguracaoNFCe do 2030 / artigo TOTVS (Status / Salvar / Registrar DLL).

  Nesta versão Jurunense a configuração vive no PDV2030.ini seção [NFCe] (certificado
  e CSC não vão para o git). A tela mostra o status e permite gravar os campos no .ini.
  "Registrar DLL" do DocFiscal/2097 não se aplica — usamos ACBrNFe embutido. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, System.IniFiles,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  uPDV.Config, uPDV.UI.Tema, uPDV.Servico.NFCe;

type
  TFrmConfigNFCe = class(TForm)
  private
    FConfig: TPDVConfig;
    lblTitulo: TLabel;
    lblStatus: TLabel;
    edtCertificado: TEdit;
    edtSenha: TEdit;
    edtIdCSC: TEdit;
    edtCSC: TEdit;
    edtAmbiente: TEdit;
    edtSchemas: TEdit;
    chkHabilitado: TCheckBox;
    btnStatus: TButton;
    btnSalvar: TButton;
    btnSair: TButton;
    procedure Montar;
    procedure CarregarCampos;
    procedure btnStatusClick(Sender: TObject);
    procedure btnSalvarClick(Sender: TObject);
    procedure btnSairClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    class procedure Executar(AConfig: TPDVConfig);
  end;

implementation

function NovoLabel(AOwner: TWinControl; const ACaption: string; AX, AY: Integer): TLabel;
begin
  Result := TLabel.Create(AOwner.Owner);
  Result.Parent := AOwner;
  Result.Left := AX;
  Result.Top := AY;
  Result.Caption := ACaption;
  Result.Font.Color := clWhite;
  Result.Font.Style := [fsBold];
end;

function NovoEdit(AOwner: TWinControl; AX, AY, AWidth: Integer; APassword: Boolean = False): TEdit;
begin
  Result := TEdit.Create(AOwner.Owner);
  Result.Parent := AOwner;
  Result.Left := AX;
  Result.Top := AY;
  Result.Width := AWidth;
  Result.Font.Name := 'Arial';
  Result.Font.Size := 10;
  if APassword then
    Result.PasswordChar := '*';
end;

class procedure TFrmConfigNFCe.Executar(AConfig: TPDVConfig);
var
  F: TFrmConfigNFCe;
begin
  F := TFrmConfigNFCe.CreateNew(nil);
  try
    F.FConfig := AConfig;
    F.Montar;
    F.CarregarCampos;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmConfigNFCe.Montar;
begin
  Caption := 'Configurações NFC-e';
  Position := poScreenCenter;
  Width := 720;
  Height := 480;
  Color := JURU_AZUL;
  BorderStyle := bsDialog;
  KeyPreview := True;
  OnKeyDown := FormKeyDown;

  lblTitulo := NovoLabel(Self, 'NFC-e / ACBrNFe (modelo 65)', 16, 12);
  lblTitulo.Font.Size := 14;

  chkHabilitado := TCheckBox.Create(Self);
  chkHabilitado.Parent := Self;
  chkHabilitado.Left := 16;
  chkHabilitado.Top := 48;
  chkHabilitado.Caption := 'Habilitado (emite no fechamento)';
  chkHabilitado.Font.Color := clWhite;
  chkHabilitado.Width := 280;

  NovoLabel(Self, 'Ambiente (H/P)', 16, 80);
  edtAmbiente := NovoEdit(Self, 16, 100, 60);

  NovoLabel(Self, 'Caminho do certificado A1 (.pfx)', 16, 132);
  edtCertificado := NovoEdit(Self, 16, 152, 680);

  NovoLabel(Self, 'Senha do certificado', 16, 184);
  edtSenha := NovoEdit(Self, 16, 204, 280, True);

  NovoLabel(Self, 'Id CSC', 320, 184);
  edtIdCSC := NovoEdit(Self, 320, 204, 100);

  NovoLabel(Self, 'CSC (token)', 440, 184);
  edtCSC := NovoEdit(Self, 440, 204, 256, True);

  NovoLabel(Self, 'PathSchemas (XSD NFe do ACBr)', 16, 236);
  edtSchemas := NovoEdit(Self, 16, 256, 680);

  lblStatus := NovoLabel(Self, '', 16, 300);
  lblStatus.Font.Style := [];
  lblStatus.Width := 680;
  lblStatus.AutoSize := False;
  lblStatus.WordWrap := True;
  lblStatus.Height := 60;

  btnStatus := TButton.Create(Self);
  btnStatus.Parent := Self;
  btnStatus.Left := 16;
  btnStatus.Top := 380;
  btnStatus.Caption := 'F5 Status';
  btnStatus.OnClick := btnStatusClick;

  btnSalvar := TButton.Create(Self);
  btnSalvar.Parent := Self;
  btnSalvar.Left := 120;
  btnSalvar.Top := 380;
  btnSalvar.Caption := 'F1 Salvar';
  btnSalvar.OnClick := btnSalvarClick;

  btnSair := TButton.Create(Self);
  btnSair.Parent := Self;
  btnSair.Left := 224;
  btnSair.Top := 380;
  btnSair.Caption := 'Esc Sair';
  btnSair.OnClick := btnSairClick;
end;

procedure TFrmConfigNFCe.CarregarCampos;
begin
  chkHabilitado.Checked := FConfig.NFCe.Habilitado;
  edtAmbiente.Text := FConfig.NFCe.Ambiente;
  edtCertificado.Text := FConfig.NFCe.Certificado;
  edtSenha.Text := FConfig.NFCe.SenhaCertificado;
  edtIdCSC.Text := FConfig.NFCe.IdCSC;
  edtCSC.Text := FConfig.NFCe.CSC;
  edtSchemas.Text := FConfig.NFCe.PathSchemas;
  lblStatus.Caption := FConfig.NFCe.ResumoStatus;
end;

procedure TFrmConfigNFCe.btnStatusClick(Sender: TObject);
var
  Svc: TServicoNFCe;
begin
  FConfig.NFCe.Habilitado := chkHabilitado.Checked;
  FConfig.NFCe.Ambiente := UpperCase(Trim(edtAmbiente.Text));
  FConfig.NFCe.Certificado := Trim(edtCertificado.Text);
  FConfig.NFCe.SenhaCertificado := edtSenha.Text;
  FConfig.NFCe.IdCSC := Trim(edtIdCSC.Text);
  FConfig.NFCe.CSC := Trim(edtCSC.Text);
  FConfig.NFCe.PathSchemas := Trim(edtSchemas.Text);
  Svc := TServicoNFCe.Create(FConfig);
  try
    lblStatus.Caption := Svc.StatusConfiguracao;
  finally
    Svc.Free;
  end;
end;

procedure TFrmConfigNFCe.btnSalvarClick(Sender: TObject);
var
  Ini: TMemIniFile;
begin
  Ini := TMemIniFile.Create(FConfig.Arquivo);
  try
    if chkHabilitado.Checked then
      Ini.WriteString('NFCe', 'Habilitado', 'S')
    else
      Ini.WriteString('NFCe', 'Habilitado', 'N');
    Ini.WriteString('NFCe', 'Ambiente', UpperCase(Trim(edtAmbiente.Text)));
    Ini.WriteString('NFCe', 'Certificado', Trim(edtCertificado.Text));
    Ini.WriteString('NFCe', 'SenhaCertificado', edtSenha.Text);
    Ini.WriteString('NFCe', 'IdCSC', Trim(edtIdCSC.Text));
    Ini.WriteString('NFCe', 'CSC', Trim(edtCSC.Text));
    Ini.WriteString('NFCe', 'PathSchemas', Trim(edtSchemas.Text));
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
  FConfig.Carregar;
  CarregarCampos;
  MensagemInforma('Configuração NFC-e gravada no PDV2030.ini.');
end;

procedure TFrmConfigNFCe.btnSairClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TFrmConfigNFCe.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift <> [] then
    Exit;
  case Key of
    VK_F1:
      begin
        Key := 0;
        btnSalvarClick(Self);
      end;
    VK_F5:
      begin
        Key := 0;
        btnStatusClick(Self);
      end;
    VK_ESCAPE:
      begin
        Key := 0;
        btnSairClick(Self);
      end;
  end;
end;

end.
