unit uPDV.UI.Principal;

{ Tela principal do caixa (PoC). A venda de balcão entra na etapa 3. }

interface

uses
  System.SysUtils, System.Classes, System.UITypes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Dialogs, Winapi.Windows,
  uPDV.Tipos, uPDV.Config, uPDV.Conexoes, uPDV.UI.VendaAssistida;

type
  TFrmPrincipal = class(TForm)
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    FContexto: TContextoPDV;
    lblStatus: TLabel;
    btnVendaBalcao: TButton;
    btnVendaAssistida: TButton;
    btnSair: TButton;
    procedure Montar;
    procedure AtualizarStatus;
    procedure VendaAssistidaClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    class procedure Executar(AConfig: TPDVConfig; AConexoes: TConexoes; const AContexto: TContextoPDV);
  end;

implementation

class procedure TFrmPrincipal.Executar(AConfig: TPDVConfig; AConexoes: TConexoes;
  const AContexto: TContextoPDV);
var
  F: TFrmPrincipal;
begin
  F := TFrmPrincipal.CreateNew(nil);
  try
    F.FConfig := AConfig;
    F.FConexoes := AConexoes;
    F.FContexto := AContexto;
    F.Montar;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmPrincipal.Montar;

  function Botao(const ACaption: string; ATop: Integer): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Self;
    Result.Caption := ACaption;
    Result.SetBounds(24, ATop, 320, 40);
  end;

begin
  Caption := 'PDV 2030 - Caixa';
  Position := poScreenCenter;
  ClientWidth := 640;
  ClientHeight := 320;
  KeyPreview := True;
  OnKeyDown := FormKeyDown;

  lblStatus := TLabel.Create(Self);
  lblStatus.Parent := Self;
  lblStatus.SetBounds(24, 16, 600, 60);
  lblStatus.AutoSize := False;
  lblStatus.WordWrap := True;

  btnVendaBalcao := Botao('F5 - Venda de balcão (etapa 3 da PoC)', 96);
  btnVendaBalcao.Enabled := False;

  btnVendaAssistida := Botao('F6 - Venda assistida', 144);
  btnVendaAssistida.OnClick := VendaAssistidaClick;
  btnVendaAssistida.Enabled := FContexto.Parametros.UsaVendaAssistida;

  btnSair := Botao('Esc - Sair', 240);
  btnSair.ModalResult := mrCancel;
  btnSair.Cancel := True;

  AtualizarStatus;
end;

procedure TFrmPrincipal.AtualizarStatus;
begin
  lblStatus.Caption := Format('Filial %s  |  Caixa %d (fiscal %d)  |  UF %s'#13#10 +
    'Operador: %d - %s',
    [FContexto.Parametros.CodFilial, FContexto.Parametros.NumCx, FContexto.Parametros.NumCxFiscal,
     FContexto.Parametros.Estado, FContexto.Operador.CodFunc, FContexto.Operador.Nome]);
end;

procedure TFrmPrincipal.VendaAssistidaClick(Sender: TObject);
begin
  TFrmVendaAssistida.Executar(FConfig, FConexoes, FContexto);
end;

procedure TFrmPrincipal.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_F6) and btnVendaAssistida.Enabled then
  begin
    Key := 0;
    VendaAssistidaClick(Self);
  end;
end;

end.
