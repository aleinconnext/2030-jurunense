unit uPDV.UI.ControleNFCe;

{ F4 / menu Controle NFC-e — base do ufrmControleNFCE do 2030.
  Lista as notas do dia sem CHAVENFCE (pendentes de emissão). Cancelamento,
  inutilização e reimpressão DANFE entram quando o certificado estiver ativo. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, System.DateUtils,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  uPDV.Config, uPDV.Conexoes, uPDV.Tipos, uPDV.Repo.VendaLocal, uPDV.UI.Tema,
  uPDV.Servico.NFCe;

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
    btnSair: TButton;
    procedure Montar;
    procedure AtualizarLista;
    procedure btnAtualizarClick(Sender: TObject);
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

  btnSair := TButton.Create(Self);
  btnSair.Parent := Self;
  btnSair.Left := 128;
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

procedure TFrmControleNFCe.btnAtualizarClick(Sender: TObject);
begin
  AtualizarLista;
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
