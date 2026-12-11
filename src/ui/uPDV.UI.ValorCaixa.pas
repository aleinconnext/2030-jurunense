unit uPDV.UI.ValorCaixa;

{ Base das telas J - Sangria (frmSangria) e O - Suprimento (frmSuprimento) do 2030. As duas telas têm os
  mesmos componentes (moldura WinThor, banco, valor, Imprimir e Cancelar); cada uma tem seu .dfm convertido
  do original (uPDV.UI.Sangria / uPDV.UI.Suprimento) e herda daqui os campos e a lógica.

  Como no 2030 (fontes\analise\uSangria.asm.txt e uSuprimento.asm.txt), caixa NFC-e:
    - FormShow: bancos de PCBANCO (PARAMETRO.CODBANCO e VALIDAR131), o primeiro já selecionado;
    - FormActivate: valor 0,00; Enter passa para o próximo campo;
    - Imprimir: sem banco -> 'Nenhum banco foi selecionado...'; valor <= 0 não faz nada;
      sangria: valor maior que VALORMAIORSANGRIA + dinheiro em caixa -> 'Não foi possível efetuar a Sangria...';
      grava PCDETALHECUPOM com o próximo COO (uPDV.Repo.Caixa.RegistrarMovimento) e fecha.
  O comprovante (prc_EmiteRelatorioNFCE 'SANGRIA'/'SUPRIMENTO') imprime na impressora padrão do Windows;
  com EMITIR2VIASSANGRIA = 'S' sai a 2ª via. Ver docs/OPERACAO-CAIXA.md. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Printers,
  uPDV.Tipos, uPDV.Repo.Caixa, uPDV.UI.Tema;

type
  TFrmValorCaixaClass = class of TFrmValorCaixa;

  TFrmValorCaixa = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    Panel1: TPanel;
    label1: TLabel;
    SpeedButton19: TSpeedButton;
    SpeedButton20: TSpeedButton;
    Label13: TLabel;
    ceValor: TEdit;
    dblcBANCO: TComboBox;
  private
    FRepo: TRepoCaixa;
    FContexto: TContextoPDV;
    FParam: TParametrosSangria;
    FBancos: TArray<TBancoCaixa>;
    FProcessando: Boolean;
    procedure Preparar(ARepo: TRepoCaixa; const AContexto: TContextoPDV; const AParam: TParametrosSangria);
    procedure FormActivate(Sender: TObject);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure FormShow(Sender: TObject);
    procedure ceValorEnter(Sender: TObject);
    procedure ceValorExit(Sender: TObject);
    procedure ceValorKeyPress(Sender: TObject; var Key: Char);
    procedure SpeedButton19Click(Sender: TObject);
    procedure SpeedButton20Click(Sender: TObject);
    function ValorDigitado: Currency;
    function TextoComprovante(const AMov: TMovimentoCaixa): string;
    procedure ImprimirComprovante(const AMov: TMovimentoCaixa);
  protected
    class function TipoMovimento: string; virtual;     // 'A' sangria, 'U' suprimento
    class function Titulo: string; virtual;            // 'SANGRIA' / 'SUPRIMENTO'
    class function NomeOperacao: string; virtual;      // 'Sangria' / 'Suprimento'
  public
    class function Executar(ARepo: TRepoCaixa; const AContexto: TContextoPDV;
      const AParam: TParametrosSangria): Boolean;
  end;

implementation

class function TFrmValorCaixa.TipoMovimento: string;
begin
  Result := '';
end;

class function TFrmValorCaixa.Titulo: string;
begin
  Result := '';
end;

class function TFrmValorCaixa.NomeOperacao: string;
begin
  Result := '';
end;

class function TFrmValorCaixa.Executar(ARepo: TRepoCaixa; const AContexto: TContextoPDV;
  const AParam: TParametrosSangria): Boolean;
var
  F: TFrmValorCaixa;
begin
  F := Self.Create(Application);
  try
    F.Preparar(ARepo, AContexto, AParam);
    Result := F.ShowModal = mrOk;
  finally
    F.Free;
  end;
end;

procedure TFrmValorCaixa.Preparar(ARepo: TRepoCaixa; const AContexto: TContextoPDV;
  const AParam: TParametrosSangria);
begin
  FRepo := ARepo;
  FContexto := AContexto;
  FParam := AParam;
  OnActivate := FormActivate;
  OnKeyPress := FormKeyPress;
  OnShow := FormShow;
  ceValor.OnEnter := ceValorEnter;
  ceValor.OnExit := ceValorExit;
  ceValor.OnKeyPress := ceValorKeyPress;
  SpeedButton19.OnClick := SpeedButton19Click;
  SpeedButton20.OnClick := SpeedButton20Click;
  btnFecharRotina.OnClick := SpeedButton20Click;
end;

procedure TFrmValorCaixa.FormShow(Sender: TObject);
var
  B: TBancoCaixa;
begin
  FBancos := FRepo.ListarBancos(FParam, FContexto.Operador.CodFunc);
  dblcBANCO.Items.BeginUpdate;
  try
    dblcBANCO.Items.Clear;
    for B in FBancos do
      dblcBANCO.Items.Add(B.Nome);
  finally
    dblcBANCO.Items.EndUpdate;
  end;
  if Length(FBancos) > 0 then
    dblcBANCO.ItemIndex := 0;
end;

procedure TFrmValorCaixa.FormActivate(Sender: TObject);
begin
  ceValor.Text := FormatFloat('#,##0.00', 0);
  ActiveControl := ceValor;
end;

procedure TFrmValorCaixa.FormKeyPress(Sender: TObject; var Key: Char);
begin
  case Key of
    #13:
      begin
        Key := #0;
        PostMessage(Handle, WM_NEXTDLGCTL, 0, 0);
      end;
    #27:
      begin
        Key := #0;
        ModalResult := mrCancel;   // dica 'Esc-Cancelar' do botão Cancelar
      end;
  end;
end;

procedure TFrmValorCaixa.ceValorEnter(Sender: TObject);
begin
  ceValor.SelectAll;
end;

procedure TFrmValorCaixa.ceValorExit(Sender: TObject);
begin
  ceValor.Text := FormatFloat('#,##0.00', ValorDigitado);
end;

procedure TFrmValorCaixa.ceValorKeyPress(Sender: TObject; var Key: Char);
begin
  if CharInSet(Key, ['.', ',']) then
  begin
    if Pos(FormatSettings.DecimalSeparator, ceValor.Text) > 0 then
      Key := #0
    else
      Key := FormatSettings.DecimalSeparator;
  end
  else if not CharInSet(Key, ['0'..'9', #8, #13, #27]) then
    Key := #0;
end;

function TFrmValorCaixa.ValorDigitado: Currency;
var
  S: string;
begin
  S := StringReplace(Trim(ceValor.Text), FormatSettings.ThousandSeparator, '', [rfReplaceAll]);
  Result := StrToCurrDef(S, 0);
end;

function TFrmValorCaixa.TextoComprovante(const AMov: TMovimentoCaixa): string;
begin
  Result :=
    Titulo + #13#13 +
    'VALOR: R$' + FormatCurr('#0.00', AMov.Valor) + #13#13 +
    'COO: ' + IntToStr(AMov.COO) + #13 +
    'Data: ' + FormatDateTime('dd/mm/yyyy', AMov.DataHora) +
    ' - Hora: ' + FormatDateTime('hh:nn:ss', AMov.DataHora) + #13 +
    'Caixa: ' + IntToStr(FContexto.Parametros.NumCx) + #13 +
    'Caixa Fiscal: ' + IntToStr(FContexto.Parametros.NumCxFiscal) + #13#13 +
    'Funcionário: ' + FContexto.Operador.Nome;
end;

procedure TFrmValorCaixa.ImprimirComprovante(const AMov: TMovimentoCaixa);
var
  Linhas: TArray<string>;
  I, Y: Integer;
  Texto: string;
begin
  { Equivalente ao prc_EmiteRelatorioNFCE do 2030 (comprovante não fiscal na térmica). }
  Texto := TextoComprovante(AMov);
  Linhas := Texto.Split([#13, #10], TStringSplitOptions.ExcludeEmpty);
  Printer.Title := Titulo;
  Printer.BeginDoc;
  try
    Printer.Canvas.Font.Name := 'Courier New';
    Printer.Canvas.Font.Size := 10;
    Y := 40;
    for I := 0 to High(Linhas) do
    begin
      Printer.Canvas.TextOut(40, Y, Linhas[I]);
      Inc(Y, Printer.Canvas.TextHeight('A') + 4);
    end;
    Printer.Canvas.TextOut(40, Y + 8, StringOfChar('-', 32));
  finally
    Printer.EndDoc;
  end;
end;

procedure TFrmValorCaixa.SpeedButton19Click(Sender: TObject);
var
  Valor, Disponivel: Currency;
  Mov: TMovimentoCaixa;
  Msg: string;
begin
  if FProcessando then
    Exit;
  SpeedButton19.Enabled := False;
  FProcessando := True;
  try
    if dblcBANCO.ItemIndex < 0 then
    begin
      MensagemInforma('Nenhum banco foi selecionado. Verifique a importação ou o banco selecionado nos parametros.');
      Exit;
    end;
    Valor := ValorDigitado;
    if Valor <= 0 then
      Exit;

    if TipoMovimento = 'A' then
    begin
      Disponivel := FParam.ValorMaiorSangria +
        FRepo.ValorDinheiroCaixa(FContexto.Operador.CodFunc, FParam.IncluirSuprimento);
      if Valor > Disponivel then
      begin
        MensagemInforma('Não foi possível efetuar a Sangria.' + #13 +
          'Valor da Sangria maior que o valor em caixa.');
        Exit;
      end;
    end;

    Screen.Cursor := crHourGlass;
    try
      Mov := FRepo.RegistrarMovimento(FContexto, TipoMovimento, FBancos[dblcBANCO.ItemIndex].CodBanco, Valor);
    finally
      Screen.Cursor := crDefault;
    end;

    { prc_EmiteRelatorioNFCE(Titulo, texto) e, com EMITIR2VIASSANGRIA = 'S', a 2ª via. }
    try
      ImprimirComprovante(Mov);
      if FParam.Emitir2Via then
        ImprimirComprovante(Mov);
      if TipoMovimento = 'A' then
        Msg := 'Sangria registrada e comprovante enviado à impressora.'
      else
        Msg := 'Suprimento registrado e comprovante enviado à impressora.';
      if FParam.Emitir2Via then
        Msg := Msg + #13 + '2ª via impressa (EMITIR2VIASSANGRIA = S).';
    except
      on E: Exception do
      begin
        if TipoMovimento = 'A' then
          Msg := 'Sangria registrada.'
        else
          Msg := 'Suprimento registrado.';
        Msg := Msg + #13#13 + TextoComprovante(Mov) + #13#13 +
          'Não foi possível imprimir o comprovante: ' + E.Message;
      end;
    end;
    MensagemInforma(Msg);
    ModalResult := mrOk;
  finally
    SpeedButton19.Enabled := True;
    FProcessando := False;
  end;
end;

procedure TFrmValorCaixa.SpeedButton20Click(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

end.
