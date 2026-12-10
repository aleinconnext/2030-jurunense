unit uPDV.UI.PagamentoHub;

{ Modal de pagamento por carteira digital / PIX (Payment Hub, BIN 39).
  Exibe o QR (PNG base64), faz polling do status e devolve NSU / processorTransactionId.
  Esc cancela e tenta estorno se já houver transação. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Imaging.pngimage,
  System.NetEncoding, uPDV.Tipos, uPDV.Servico.PaymentHub, uPDV.UI.Tema;

type
  TFrmPagamentoHub = class(TForm)
  private
    FParametros: TParametrosPDV;
    FHub: TServicoPaymentHub;
    FValor: Currency;
    FNomeCarteira: string;
    FResultado: TResultadoPagHub;
    FConfirmado: Boolean;
    FEncerrando: Boolean;
    lblTitulo: TLabel;
    lblStatus: TLabel;
    lblValor: TLabel;
    imgQr: TImage;
    btnCancelar: TButton;
    tmrPoll: TTimer;
    procedure MontarControles;
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnCancelarClick(Sender: TObject);
    procedure tmrPollTimer(Sender: TObject);
    procedure IniciarPagamento;
    procedure MostrarQr(const ABase64: string);
    procedure CancelarComEstorno;
  public
    class function Executar(const AParametros: TParametrosPDV; AValor: Currency;
      const ANomeCarteira: string; out AResultado: TResultadoPagHub): Boolean;
  end;

implementation

class function TFrmPagamentoHub.Executar(const AParametros: TParametrosPDV; AValor: Currency;
  const ANomeCarteira: string; out AResultado: TResultadoPagHub): Boolean;
var
  F: TFrmPagamentoHub;
begin
  AResultado := Default(TResultadoPagHub);
  if not TServicoPaymentHub.HubPronto(AParametros) then
  begin
    MessageDlg(TServicoPaymentHub.MensagemHubDesligado, mtWarning, [mbOK], 0);
    Exit(False);
  end;

  F := TFrmPagamentoHub.CreateNew(nil);
  try
    F.FParametros := AParametros;
    F.FValor := AValor;
    F.FNomeCarteira := ANomeCarteira;
    F.FHub := TServicoPaymentHub.Create;
    F.MontarControles;
    F.ShowModal;
    Result := F.FConfirmado;
    if Result then
      AResultado := F.FResultado;
  finally
    F.FHub.Free;
    F.Free;
  end;
end;

procedure TFrmPagamentoHub.MontarControles;
begin
  Caption := 'Payment Hub - Carteira digital';
  Position := poScreenCenter;
  BorderStyle := bsDialog;
  ClientWidth := 420;
  ClientHeight := 520;
  Color := JURU_AZUL;
  KeyPreview := True;
  OnShow := FormShow;
  OnCloseQuery := FormCloseQuery;
  OnKeyDown := FormKeyDown;

  lblTitulo := TLabel.Create(Self);
  lblTitulo.Parent := Self;
  lblTitulo.Left := 16;
  lblTitulo.Top := 12;
  lblTitulo.Font.Name := 'Arial';
  lblTitulo.Font.Size := 12;
  lblTitulo.Font.Style := [fsBold];
  lblTitulo.Font.Color := clWhite;
  lblTitulo.Caption := 'Pagamento Instantâneo (PIX)';

  lblValor := TLabel.Create(Self);
  lblValor.Parent := Self;
  lblValor.Left := 16;
  lblValor.Top := 40;
  lblValor.Font.Name := 'Arial';
  lblValor.Font.Size := 11;
  lblValor.Font.Color := clWhite;
  lblValor.Caption := Format('Valor: R$ %s', [FormatFloat(',0.00', FValor)]);

  imgQr := TImage.Create(Self);
  imgQr.Parent := Self;
  imgQr.Left := 60;
  imgQr.Top := 70;
  imgQr.Width := 300;
  imgQr.Height := 300;
  imgQr.Stretch := True;
  imgQr.Proportional := True;
  imgQr.Center := True;

  lblStatus := TLabel.Create(Self);
  lblStatus.Parent := Self;
  lblStatus.Left := 16;
  lblStatus.Top := 380;
  lblStatus.Width := 388;
  lblStatus.AutoSize := False;
  lblStatus.WordWrap := True;
  lblStatus.Font.Name := 'Arial';
  lblStatus.Font.Color := clWhite;
  lblStatus.Caption := 'Obtendo Qrcode pagamento carteira :';

  btnCancelar := TButton.Create(Self);
  btnCancelar.Parent := Self;
  btnCancelar.Left := 150;
  btnCancelar.Top := 460;
  btnCancelar.Width := 120;
  btnCancelar.Caption := 'Cancelar (Esc)';
  btnCancelar.OnClick := btnCancelarClick;
  btnCancelar.Cancel := True;

  tmrPoll := TTimer.Create(Self);
  tmrPoll.Enabled := False;
  tmrPoll.Interval := 2000;
  tmrPoll.OnTimer := tmrPollTimer;
end;

procedure TFrmPagamentoHub.FormShow(Sender: TObject);
begin
  IniciarPagamento;
end;

procedure TFrmPagamentoHub.IniciarPagamento;
begin
  Screen.Cursor := crHourGlass;
  try
    FResultado := FHub.CriarPagamento(FParametros, FValor, FNomeCarteira,
      FParametros.CodFilial, FParametros.NumCx);
  finally
    Screen.Cursor := crDefault;
  end;

  if not FResultado.Sucesso then
  begin
    lblStatus.Caption := FResultado.Mensagem;
    MessageDlg(FResultado.Mensagem, mtError, [mbOK], 0);
    ModalResult := mrCancel;
    Exit;
  end;

  MostrarQr(FResultado.QrCodePngBase64);
  if FResultado.Status = sphAprovado then
  begin
    FConfirmado := True;
    ModalResult := mrOk;
    Exit;
  end;

  lblStatus.Caption := 'Aguardando confirmação pagamento :';
  tmrPoll.Enabled := True;
end;

procedure TFrmPagamentoHub.MostrarQr(const ABase64: string);
var
  Bytes: TBytes;
  Stream: TMemoryStream;
  Png: TPngImage;
begin
  if Trim(ABase64) = '' then
    Exit;
  try
    Bytes := TNetEncoding.Base64.DecodeStringToBytes(ABase64);
    Stream := TMemoryStream.Create;
    try
      if Length(Bytes) = 0 then
        Exit;
      Stream.WriteBuffer(Bytes[0], Length(Bytes));
      Stream.Position := 0;
      Png := TPngImage.Create;
      try
        Png.LoadFromStream(Stream);
        imgQr.Picture.Assign(Png);
      finally
        Png.Free;
      end;
    finally
      Stream.Free;
    end;
  except
    { QR inválido: mantém só o texto de status. }
  end;
end;

procedure TFrmPagamentoHub.tmrPollTimer(Sender: TObject);
var
  St: TResultadoPagHub;
begin
  if FEncerrando or (FResultado.ProcessorTransactionId = '') then
    Exit;
  try
    St := FHub.ConsultarStatus(FParametros, FParametros.CodFilial, FParametros.NumCx,
      FResultado.ProcessorTransactionId);
  except
    on E: Exception do
    begin
      lblStatus.Caption := E.Message;
      Exit;
    end;
  end;

  lblStatus.Caption := St.Mensagem;
  if St.Nsu <> '' then
    FResultado.Nsu := St.Nsu;
  if St.TransactionId <> '' then
    FResultado.TransactionId := St.TransactionId;
  if St.Processador <> '' then
    FResultado.Processador := St.Processador;
  FResultado.Status := St.Status;

  case St.Status of
    sphAprovado:
      begin
        tmrPoll.Enabled := False;
        FResultado.Sucesso := True;
        FConfirmado := True;
        ModalResult := mrOk;
      end;
    sphCancelado, sphErro:
      begin
        tmrPoll.Enabled := False;
        MessageDlg(St.Mensagem, mtWarning, [mbOK], 0);
        ModalResult := mrCancel;
      end;
  end;
end;

procedure TFrmPagamentoHub.CancelarComEstorno;
begin
  if FEncerrando then
    Exit;
  FEncerrando := True;
  tmrPoll.Enabled := False;
  if FResultado.ProcessorTransactionId <> '' then
  try
    FHub.Estornar(FParametros, FResultado.ProcessorTransactionId,
      FResultado.TransactionId, FResultado.Processador);
  except
    { Melhor esforço: operador já pediu cancelar. }
  end;
  FConfirmado := False;
  ModalResult := mrCancel;
end;

procedure TFrmPagamentoHub.btnCancelarClick(Sender: TObject);
begin
  CancelarComEstorno;
end;

procedure TFrmPagamentoHub.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    CancelarComEstorno;
  end;
end;

procedure TFrmPagamentoHub.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if FConfirmado or FEncerrando then
    Exit;
  if FResultado.ProcessorTransactionId <> '' then
  begin
    CanClose := False;
    CancelarComEstorno;
  end;
end;

end.
