unit uPDV.UI.ControleNFCe;

{ F4 / menu Controle NFC-e — base do ufrmControleNFCE do 2030.
  Lista notas do dia sem chave e com chave; estorno PIX Hub; cancelamento e
  inutilização via ACBr (A1+CSC da rotina 535). }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, System.DateUtils,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  uPDV.Config, uPDV.Conexoes, uPDV.Tipos, uPDV.Venda, uPDV.Repo.VendaLocal, uPDV.UI.Tema,
  uPDV.Servico.NFCe, uPDV.Servico.PaymentHub, uPDV.Servico.Login, uPDV.UI.Autorizacao;

type
  TFrmControleNFCe = class(TForm)
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    FContexto: TContextoPDV;
    lblTitulo: TLabel;
    lblStatus: TLabel;
    lstPendentes: TListBox;
    lstAutorizadas: TListBox;
    btnAtualizar: TButton;
    btnEstornarPix: TButton;
    btnCancelar: TButton;
    btnInutilizar: TButton;
    btnSair: TButton;
    procedure Montar;
    procedure AtualizarLista;
    function NotaDaLista(ALista: TListBox): Integer;
    procedure btnAtualizarClick(Sender: TObject);
    procedure btnEstornarPixClick(Sender: TObject);
    procedure btnCancelarClick(Sender: TObject);
    procedure btnInutilizarClick(Sender: TObject);
    procedure btnSairClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    class procedure Executar(AConfig: TPDVConfig; AConexoes: TConexoes;
      const AContexto: TContextoPDV);
  end;

implementation

class procedure TFrmControleNFCe.Executar(AConfig: TPDVConfig; AConexoes: TConexoes;
  const AContexto: TContextoPDV);
var
  F: TFrmControleNFCe;
begin
  F := TFrmControleNFCe.CreateNew(nil);
  try
    F.FConfig := AConfig;
    F.FConexoes := AConexoes;
    F.FContexto := AContexto;
    F.Montar;
    F.AtualizarLista;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmControleNFCe.Montar;
var
  Svc: TServicoNFCe;
  LblP, LblA: TLabel;
begin
  Caption := 'Controle NFC-e';
  Position := poScreenCenter;
  Width := 720;
  Height := 520;
  Color := JURU_AZUL;
  BorderStyle := bsDialog;
  KeyPreview := True;
  OnKeyDown := FormKeyDown;

  lblTitulo := TLabel.Create(Self);
  lblTitulo.Parent := Self;
  lblTitulo.Left := 16;
  lblTitulo.Top := 12;
  lblTitulo.Caption := 'Controle NFC-e do dia';
  lblTitulo.Font.Color := clWhite;
  lblTitulo.Font.Style := [fsBold];
  lblTitulo.Font.Size := 12;

  Svc := TServicoNFCe.Create(FConfig);
  try
    lblStatus := TLabel.Create(Self);
    lblStatus.Parent := Self;
    lblStatus.Left := 16;
    lblStatus.Top := 40;
    lblStatus.Width := 680;
    lblStatus.AutoSize := False;
    lblStatus.WordWrap := True;
    lblStatus.Height := 36;
    lblStatus.Font.Color := clWhite;
    lblStatus.Caption := Svc.StatusConfiguracao(FContexto.Parametros);
  finally
    Svc.Free;
  end;

  LblP := TLabel.Create(Self);
  LblP.Parent := Self;
  LblP.Left := 16;
  LblP.Top := 84;
  LblP.Caption := 'Sem chave (pendentes)';
  LblP.Font.Color := clWhite;

  lstPendentes := TListBox.Create(Self);
  lstPendentes.Parent := Self;
  lstPendentes.Left := 16;
  lstPendentes.Top := 104;
  lstPendentes.Width := 330;
  lstPendentes.Height := 260;
  lstPendentes.Font.Name := 'Courier New';
  lstPendentes.Font.Size := 10;

  LblA := TLabel.Create(Self);
  LblA.Parent := Self;
  LblA.Left := 360;
  LblA.Top := 84;
  LblA.Caption := 'Com chave (autorizadas)';
  LblA.Font.Color := clWhite;

  lstAutorizadas := TListBox.Create(Self);
  lstAutorizadas.Parent := Self;
  lstAutorizadas.Left := 360;
  lstAutorizadas.Top := 104;
  lstAutorizadas.Width := 330;
  lstAutorizadas.Height := 260;
  lstAutorizadas.Font.Name := 'Courier New';
  lstAutorizadas.Font.Size := 10;

  btnAtualizar := TButton.Create(Self);
  btnAtualizar.Parent := Self;
  btnAtualizar.Left := 16;
  btnAtualizar.Top := 390;
  btnAtualizar.Caption := 'F5 Atualizar';
  btnAtualizar.OnClick := btnAtualizarClick;

  btnEstornarPix := TButton.Create(Self);
  btnEstornarPix.Parent := Self;
  btnEstornarPix.Left := 120;
  btnEstornarPix.Top := 390;
  btnEstornarPix.Width := 140;
  btnEstornarPix.Caption := 'Estornar PIX';
  btnEstornarPix.OnClick := btnEstornarPixClick;

  btnCancelar := TButton.Create(Self);
  btnCancelar.Parent := Self;
  btnCancelar.Left := 270;
  btnCancelar.Top := 390;
  btnCancelar.Width := 140;
  btnCancelar.Caption := 'Cancelar NFC-e';
  btnCancelar.OnClick := btnCancelarClick;

  btnInutilizar := TButton.Create(Self);
  btnInutilizar.Parent := Self;
  btnInutilizar.Left := 420;
  btnInutilizar.Top := 390;
  btnInutilizar.Width := 140;
  btnInutilizar.Caption := 'Inutilizar';
  btnInutilizar.OnClick := btnInutilizarClick;

  btnSair := TButton.Create(Self);
  btnSair.Parent := Self;
  btnSair.Left := 570;
  btnSair.Top := 390;
  btnSair.Caption := 'Esc Sair';
  btnSair.OnClick := btnSairClick;
end;

procedure TFrmControleNFCe.AtualizarLista;
var
  Repo: TRepoVendaLocal;
  Notas: TArray<Integer>;
  N: Integer;
begin
  lstPendentes.Items.Clear;
  lstAutorizadas.Items.Clear;
  Repo := TRepoVendaLocal.Create(FConexoes);
  try
    Notas := Repo.NotasSemChaveNFCe(Date);
    if Length(Notas) = 0 then
      lstPendentes.Items.Add('(nenhuma pendente)')
    else
      for N in Notas do
        lstPendentes.Items.Add(Format('NUMNOTA %d', [N]));

    Notas := Repo.NotasComChaveNFCe(Date);
    if Length(Notas) = 0 then
      lstAutorizadas.Items.Add('(nenhuma autorizada hoje)')
    else
      for N in Notas do
        lstAutorizadas.Items.Add(Format('NUMNOTA %d', [N]));
  finally
    Repo.Free;
  end;
end;

function TFrmControleNFCe.NotaDaLista(ALista: TListBox): Integer;
var
  S: string;
  P: Integer;
begin
  Result := 0;
  if (ALista = nil) or (ALista.ItemIndex < 0) then
    Exit;
  S := ALista.Items[ALista.ItemIndex];
  P := Pos('NUMNOTA ', S);
  if P = 0 then
    Exit;
  Result := StrToIntDef(Trim(Copy(S, P + Length('NUMNOTA '), MaxInt)), 0);
end;

procedure TFrmControleNFCe.btnAtualizarClick(Sender: TObject);
begin
  AtualizarLista;
end;

procedure TFrmControleNFCe.btnEstornarPixClick(Sender: TObject);
var
  NumNota: Integer;
  Repo: TRepoVendaLocal;
  Pags: TPagamentosVenda;
  Pg: TPagamentoVenda;
  Hub: TServicoPaymentHub;
  Res: TResultadoPagHub;
  OkCount: Integer;
begin
  NumNota := NotaDaLista(lstPendentes);
  if NumNota <= 0 then
    NumNota := NotaDaLista(lstAutorizadas);
  if NumNota <= 0 then
  begin
    MessageDlg('Selecione uma nota da lista.', mtInformation, [mbOK], 0);
    Exit;
  end;
  if not FContexto.Parametros.UtilizaPaymentHub then
  begin
    MessageDlg(TServicoPaymentHub.MensagemHubDesligado, mtWarning, [mbOK], 0);
    Exit;
  end;

  Repo := TRepoVendaLocal.Create(FConexoes);
  try
    Pags := Repo.PagamentosDigitais(NumNota);
  finally
    Repo.Free;
  end;
  if Length(Pags) = 0 then
  begin
    MessageDlg('A nota não possui pagamento digital (NUMTRANSPAGDIGITAL).', mtInformation, [mbOK], 0);
    Exit;
  end;
  if MessageDlg(Format('Estornar %d pagamento(s) PIX/Hub da nota %d?',
    [Length(Pags), NumNota]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  Hub := TServicoPaymentHub.Create;
  OkCount := 0;
  try
    for Pg in Pags do
    begin
      Res := Hub.Estornar(FContexto.Parametros, Pg.NumTransPagDigital, Pg.NsuPagDigital,
        Pg.ProcessadorTransPagDigital);
      if Res.Sucesso then
        Inc(OkCount)
      else
        MessageDlg(Res.Mensagem, mtWarning, [mbOK], 0);
    end;
  finally
    Hub.Free;
  end;
  MessageDlg(Format('Estornos Hub concluídos: %d de %d.', [OkCount, Length(Pags)]),
    mtInformation, [mbOK], 0);
end;

procedure TFrmControleNFCe.btnCancelarClick(Sender: TObject);
var
  NumNota: Integer;
  Repo: TRepoVendaLocal;
  Login: TServicoLogin;
  Svc: TServicoNFCe;
  Chave, Protocolo, Just: string;
  Res: TResultadoNFCe;
begin
  NumNota := NotaDaLista(lstAutorizadas);
  if NumNota <= 0 then
  begin
    MessageDlg('Selecione uma nota autorizada (com chave) para cancelar.', mtInformation, [mbOK], 0);
    Exit;
  end;

  Login := TServicoLogin.Create(FConfig, FConexoes);
  try
    if not TFrmAutorizacao.SolicitarPermissao(Login, 'Cancelar NFC-e') then
      Exit;
  finally
    Login.Free;
  end;

  Just := '';
  if not InputQuery('Cancelar NFC-e', 'Justificativa (mín. 15 caracteres):', Just) then
    Exit;

  Repo := TRepoVendaLocal.Create(FConexoes);
  try
    if not Repo.DadosNFCeNota(NumNota, Chave, Protocolo) then
    begin
      MessageDlg('Nota sem chave NFC-e.', mtWarning, [mbOK], 0);
      Exit;
    end;
    Svc := TServicoNFCe.Create(FConfig);
    try
      Res := Svc.Cancelar(FContexto, Chave, Protocolo, Just);
    finally
      Svc.Free;
    end;
    if Res.Autorizada then
    begin
      Repo.MarcarCanceladaNFCe(NumNota, Res.Protocolo);
      MessageDlg('NFC-e cancelada na SEFAZ.'#13#13 + Res.Mensagem, mtInformation, [mbOK], 0);
      AtualizarLista;
    end
    else
      MessageDlg(Res.Mensagem, mtWarning, [mbOK], 0);
  finally
    Repo.Free;
  end;
end;

procedure TFrmControleNFCe.btnInutilizarClick(Sender: TObject);
var
  Login: TServicoLogin;
  Svc: TServicoNFCe;
  Just, SIni, SFim: string;
  NumIni, NumFim, Serie: Integer;
  Res: TResultadoNFCe;
begin
  Login := TServicoLogin.Create(FConfig, FConexoes);
  try
    if not TFrmAutorizacao.SolicitarPermissao(Login, 'Inutilizar NFC-e') then
      Exit;
  finally
    Login.Free;
  end;

  SIni := '';
  SFim := '';
  Just := '';
  if not InputQuery('Inutilizar NFC-e', 'Número inicial da faixa:', SIni) then
    Exit;
  if not InputQuery('Inutilizar NFC-e', 'Número final da faixa:', SFim) then
    Exit;
  if not InputQuery('Inutilizar NFC-e', 'Justificativa (mín. 15 caracteres):', Just) then
    Exit;
  NumIni := StrToIntDef(Trim(SIni), 0);
  NumFim := StrToIntDef(Trim(SFim), 0);
  Serie := FConfig.NFCe.Serie;
  if Serie <= 0 then
    Serie := FContexto.Parametros.NumCxFiscal;

  Svc := TServicoNFCe.Create(FConfig);
  try
    Res := Svc.Inutilizar(FContexto, Serie, NumIni, NumFim, Just);
  finally
    Svc.Free;
  end;
  if Res.Autorizada then
    MessageDlg('Faixa inutilizada na SEFAZ.'#13#13 + Res.Mensagem, mtInformation, [mbOK], 0)
  else
    MessageDlg(Res.Mensagem, mtWarning, [mbOK], 0);
end;

procedure TFrmControleNFCe.btnSairClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TFrmControleNFCe.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift <> [] then
    Exit;
  case Key of
    VK_F5:
      begin
        Key := 0;
        btnAtualizarClick(Self);
      end;
    VK_ESCAPE:
      begin
        Key := 0;
        btnSairClick(Self);
      end;
  end;
end;

end.
