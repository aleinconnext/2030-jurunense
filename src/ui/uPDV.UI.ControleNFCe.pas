unit uPDV.UI.ControleNFCe;

{ F4 / menu Controle NFC-e — base do ufrmControleNFCE do 2030.
  Lista as notas do dia sem CHAVENFCE (pendentes de emissão).
  Estorno Payment Hub (PIX) da nota selecionada (BIN 39).
  Cancelamento/inutilização NFC-e e reimpressão DANFE entram com certificado ativo. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, System.DateUtils,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  uPDV.Config, uPDV.Conexoes, uPDV.Tipos, uPDV.Venda, uPDV.Repo.VendaLocal, uPDV.UI.Tema,
  uPDV.Servico.NFCe, uPDV.Servico.PaymentHub;

type
  TFrmControleNFCe = class(TForm)
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    FContexto: TContextoPDV;
    lblTitulo: TLabel;
    lblStatus: TLabel;
    lstNotas: TListBox;
    btnAtualizar: TButton;
    btnEstornarPix: TButton;
    btnSair: TButton;
    procedure Montar;
    procedure AtualizarLista;
    function NotaSelecionada: Integer;
    procedure btnAtualizarClick(Sender: TObject);
    procedure btnEstornarPixClick(Sender: TObject);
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
begin
  Caption := 'Controle NFC-e';
  Position := poScreenCenter;
  Width := 640;
  Height := 480;
  Color := JURU_AZUL;
  BorderStyle := bsDialog;
  KeyPreview := True;
  OnKeyDown := FormKeyDown;

  lblTitulo := TLabel.Create(Self);
  lblTitulo.Parent := Self;
  lblTitulo.Left := 16;
  lblTitulo.Top := 12;
  lblTitulo.Caption := 'Notas do dia sem chave NFC-e';
  lblTitulo.Font.Color := clWhite;
  lblTitulo.Font.Style := [fsBold];
  lblTitulo.Font.Size := 12;

  Svc := TServicoNFCe.Create(FConfig);
  try
    lblStatus := TLabel.Create(Self);
    lblStatus.Parent := Self;
    lblStatus.Left := 16;
    lblStatus.Top := 40;
    lblStatus.Width := 600;
    lblStatus.AutoSize := False;
    lblStatus.WordWrap := True;
    lblStatus.Height := 40;
    lblStatus.Font.Color := clWhite;
    lblStatus.Caption := Svc.StatusConfiguracao;
  finally
    Svc.Free;
  end;

  lstNotas := TListBox.Create(Self);
  lstNotas.Parent := Self;
  lstNotas.Left := 16;
  lstNotas.Top := 90;
  lstNotas.Width := 600;
  lstNotas.Height := 280;
  lstNotas.Font.Name := 'Courier New';
  lstNotas.Font.Size := 10;

  btnAtualizar := TButton.Create(Self);
  btnAtualizar.Parent := Self;
  btnAtualizar.Left := 16;
  btnAtualizar.Top := 390;
  btnAtualizar.Caption := 'F5 Atualizar';
  btnAtualizar.OnClick := btnAtualizarClick;

  btnEstornarPix := TButton.Create(Self);
  btnEstornarPix.Parent := Self;
  btnEstornarPix.Left := 128;
  btnEstornarPix.Top := 390;
  btnEstornarPix.Width := 200;
  btnEstornarPix.Caption := 'Estornar PIX (Hub)';
  btnEstornarPix.OnClick := btnEstornarPixClick;

  btnSair := TButton.Create(Self);
  btnSair.Parent := Self;
  btnSair.Left := 340;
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
  lstNotas.Items.Clear;
  Repo := TRepoVendaLocal.Create(FConexoes);
  try
    Notas := Repo.NotasSemChaveNFCe(Date);
    if Length(Notas) = 0 then
      lstNotas.Items.Add('(nenhuma nota pendente de chave hoje)')
    else
      for N in Notas do
        lstNotas.Items.Add(Format('NUMNOTA %d', [N]));
  finally
    Repo.Free;
  end;
end;

function TFrmControleNFCe.NotaSelecionada: Integer;
var
  S: string;
  P: Integer;
begin
  Result := 0;
  if lstNotas.ItemIndex < 0 then
    Exit;
  S := lstNotas.Items[lstNotas.ItemIndex];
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
  NumNota := NotaSelecionada;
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
