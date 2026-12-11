unit uPDV.UI.ValidarRI;

{ V - Validar Produtos de Retirada Imediata (frmValidarRI / ufrmValidarRI). O .dfm vem do conversor
  (tools/conversor-dfm) a partir do DFM do v36: mesmas posições, legendas, dicas e teclas; a moldura
  TWallpaperRotinaPC virou TPanel com a faixa azul Jurunense, os TDBGrid viraram TRxDBGrid e o
  TFnpNumericEdit/TCurrencyEdit viraram TEdit (ver docs/REGRAS-UI.md).

  Como no 2030 (fontes\untValidarRI.pas, corpo stub no v36):
    - as grades mostram os itens 'RI' do pedido que o produto manda conferir no checkout (rotina 203,
      PCPRODUT.CONFERENOCHECKOUT = 'S'), separados em "Itens à Confirmar" e "Itens Confirmados"
      (cdsValidar / cdsValido do fVendaAssistida);
    - a bipagem em "Cód. Barra/Cód.Produto" procura primeiro por CODAUXILIAR e depois por CODPROD e
      confirma a quantidade de "Qtde a Confirmar" (padrão 1); item com a quantidade toda confirmada
      passa para a grade de confirmados;
    - digitar a quantidade e pressionar '*' joga o valor para "Qtde a Confirmar";
    - "Liberar a Conferência" pede senha de supervisor (frm00900, caption "Liberar RI sem conferência?");
    - 'C' pesquisa preço (frm00100), 'R'/Esc fecham e 'M' chama o Inserir/Modificar Itens.
  Diferenças desta versão: a inclusão/alteração de itens é da rotina 4136 do WinThor, que o PDV não
  chama; o botão fica no lugar e avisa. O painel Menu Fiscal (PAF-ECF) não se aplica ao caixa NFC-e. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, Data.DB, Vcl.Graphics, Vcl.Controls,
  Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, FireDAC.Comp.Client, RxDBCtrl,
  uPDV.Repo.PedidoVA, uPDV.Repo.Produtos, uPDV.Servico.Login, uPDV.UI.Tema;

type
  TFrmValidarRI = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    Label59: TLabel;
    Label2: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    Label5: TLabel;
    Label12: TLabel;
    fnpQtde: TEdit;
    GroupBox1: TGroupBox;
    DBGridConferir: TRxDBGrid;
    GroupBox2: TGroupBox;
    DBGridConferidos: TRxDBGrid;
    BtnLocalizar: TBitBtn;
    fnCodBarraValida: TEdit;
    btnLiberarRI: TBitBtn;
    btnMODIFICARPEDIDO: TBitBtn;
    pnMenuFiscal: TPanel;
    Label1: TLabel;
    Label6: TLabel;
  private
    FRepo: TRepoPedidoVA;
    FLogin: TServicoLogin;
    FProdutos: TRepoProdutos;
    FCodFilial: string;
    FNumPed: Int64;
    FValidado: Boolean;
    FConferir: TArray<TItemRI>;
    FConferidos: TArray<TItemRI>;
    FMemConferir: TFDMemTable;
    FMemConferidos: TFDMemTable;
    procedure Preparar(const AItens: TArray<TItemRI>);
    procedure MostrarItens;
    procedure PreencherGrade(AMem: TFDMemTable; AGrade: TRxDBGrid; const AItens: TArray<TItemRI>);
    procedure Bipar;
    function LocalizarItem(const ACodigo: string): Integer;
    procedure ConfirmarItem(AIndice: Integer; AQtde: Double);
    procedure MoverParaConferidos(AIndice: Integer);
    function QuantidadeDigitada: Double;
    function TudoConferido: Boolean;
    procedure PesquisarPreco;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure fnpQtdeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure fnCodBarraValidaKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure fnCodBarraValidaKeyPress(Sender: TObject; var Key: Char);
    procedure btnLiberarRIClick(Sender: TObject);
    procedure btnMODIFICARPEDIDOClick(Sender: TObject);
    procedure BtnLocalizarClick(Sender: TObject);
  public
    { Devolve True quando a conferência terminou (todos os itens confirmados) ou foi liberada pelo
      supervisor — é o vbRI_Validos do fVendaAssistida. }
    class function Executar(ARepo: TRepoPedidoVA; ALogin: TServicoLogin; AProdutos: TRepoProdutos;
      const ACodFilial: string; ANumPed: Int64; const AItens: TArray<TItemRI>): Boolean;
  end;

implementation

{$R *.dfm}

uses
  uPDV.UI.Autorizacao, uPDV.UI.PesquisaPreco;

function Valor(AValor: Double): string;
begin
  Result := FormatFloat('#0.00', AValor);
end;

function Quantidade(AValor: Double): string;
begin
  Result := FormatFloat('###,###,##0.000', AValor);
end;

class function TFrmValidarRI.Executar(ARepo: TRepoPedidoVA; ALogin: TServicoLogin;
  AProdutos: TRepoProdutos; const ACodFilial: string; ANumPed: Int64;
  const AItens: TArray<TItemRI>): Boolean;
var
  F: TFrmValidarRI;
begin
  F := TFrmValidarRI.Create(Application);
  try
    F.FRepo := ARepo;
    F.FLogin := ALogin;
    F.FProdutos := AProdutos;
    F.FCodFilial := ACodFilial;
    F.FNumPed := ANumPed;
    F.Preparar(AItens);
    F.ShowModal;
    Result := F.FValidado;
  finally
    F.Free;
  end;
end;

procedure TFrmValidarRI.Preparar(const AItens: TArray<TItemRI>);
begin
  KeyPreview := True;
  OnKeyDown := FormKeyDown;
  OnKeyPress := FormKeyPress;
  fnpQtde.OnKeyDown := fnpQtdeKeyDown;
  fnCodBarraValida.OnKeyDown := fnCodBarraValidaKeyDown;
  fnCodBarraValida.OnKeyPress := fnCodBarraValidaKeyPress;
  btnLiberarRI.OnClick := btnLiberarRIClick;
  btnMODIFICARPEDIDO.OnClick := btnMODIFICARPEDIDOClick;
  BtnLocalizar.OnClick := BtnLocalizarClick;
  btnFecharRotina.OnClick := BtnLocalizarClick;

  { Colunas do DBGridConferir e do DBGridConferidos do 2030, com os mesmos títulos e larguras. }
  FMemConferir := TDesenhoGrade.Configurar(DBGridConferir, [
    Coluna('NUMSEQ', 'NUMSEQ', 30, taRightJustify),
    Coluna('CODAUXILIAR', 'CODAUXILIAR', 103),
    Coluna('CODPROD', 'CODPROD', 62, taRightJustify),
    Coluna('DESCRICAO', 'DESCRICAO', 235),
    Coluna('PVENDA', 'PVENDA', 61, taRightJustify),
    Coluna('QT', 'QT', 77, taRightJustify),
    Coluna('QTVALIDA', 'Qt. Confirmada', 90, taRightJustify),
    Coluna('EMBALAGEM', 'Embalagem', 74),
    Coluna('ITEMCESTA', 'ITEMCESTA', 64),
    Coluna('UNIDADE', 'UNIDADE', 64),
    Coluna('CODFORMULA', 'CODFORMULA', 113),
    Coluna('CODBASE', 'CODBASE', 126),
    Coluna('VOLUMEDESEJADO', 'VOLUMEDESEJADO', 85, taRightJustify),
    Coluna('SIGLAQUALIDADE', 'SIGLAQUALIDADE', 64),
    Coluna('ALTERNATIVO', 'ALTERNATIVO', 64),
    Coluna('MARCA', 'MARCA', 64)]);
  FMemConferidos := TDesenhoGrade.Configurar(DBGridConferidos, [
    Coluna('NUMSEQ', 'NUMSEQ', 33, taRightJustify),
    Coluna('CODAUXILIAR', 'CODAUXILIAR', 103),
    Coluna('CODPROD', 'CODPROD', 64, taRightJustify),
    Coluna('DESCRICAO', 'DESCRICAO', 254),
    Coluna('PVENDA', 'PVENDA', 64, taRightJustify),
    Coluna('QT', 'QT', 81, taRightJustify),
    Coluna('QTVALIDA', 'Qt. Confirmada', 64, taRightJustify),
    Coluna('EMBALAGEM', 'Embalagem', 64),
    Coluna('UNIDADE', 'UNIDADE', 64),
    Coluna('CODFORMULA', 'CODFORMULA', 113),
    Coluna('CODBASE', 'CODBASE', 126),
    Coluna('VOLUMEDESEJADO', 'VOLUMEDESEJADO', 85, taRightJustify),
    Coluna('SIGLAQUALIDADE', 'SIGLAQUALIDADE', 64),
    Coluna('ALTERNATIVO', 'ALTERNATIVO', 64),
    Coluna('MARCA', 'MARCA', 64)]);

  FConferir := Copy(AItens);
  SetLength(FConferidos, 0);
  fnpQtde.Text := '1';
  fnCodBarraValida.Text := '';
  MostrarItens;
  ActiveControl := fnCodBarraValida;
end;

procedure TFrmValidarRI.PreencherGrade(AMem: TFDMemTable; AGrade: TRxDBGrid;
  const AItens: TArray<TItemRI>);
var
  I: Integer;
begin
  LimparGrade(AGrade);
  AMem.DisableControls;
  try
    for I := 0 to High(AItens) do
    begin
      AMem.Append;
      AMem.FieldByName('NUMSEQ').AsString := IntToStr(AItens[I].NumSeq);
      AMem.FieldByName('CODAUXILIAR').AsString := AItens[I].CodAuxiliar;
      AMem.FieldByName('CODPROD').AsString := IntToStr(AItens[I].CodProd);
      AMem.FieldByName('DESCRICAO').AsString := AItens[I].Descricao;
      AMem.FieldByName('PVENDA').AsString := Valor(AItens[I].PVenda);
      AMem.FieldByName('QT').AsString := Quantidade(AItens[I].Qt);
      AMem.FieldByName('QTVALIDA').AsString := Quantidade(AItens[I].QtValida);
      AMem.FieldByName('EMBALAGEM').AsString := AItens[I].Embalagem;
      if AMem.FindField('ITEMCESTA') <> nil then
        AMem.FieldByName('ITEMCESTA').AsString := AItens[I].ItemCesta;
      AMem.FieldByName('UNIDADE').AsString := AItens[I].Unidade;
      AMem.FieldByName('CODFORMULA').AsString := AItens[I].CodFormula;
      AMem.FieldByName('CODBASE').AsString := AItens[I].CodBase;
      AMem.FieldByName('VOLUMEDESEJADO').AsString := Quantidade(AItens[I].VolumeDesejado);
      AMem.FieldByName('SIGLAQUALIDADE').AsString := AItens[I].SiglaQualidade;
      AMem.FieldByName('ALTERNATIVO').AsString := AItens[I].Alternativo;
      AMem.FieldByName('MARCA').AsString := AItens[I].Marca;
      AMem.Post;
    end;
    if not AMem.IsEmpty then
      AMem.First;
  finally
    AMem.EnableControls;
  end;
end;

procedure TFrmValidarRI.MostrarItens;
begin
  PreencherGrade(FMemConferir, DBGridConferir, FConferir);
  PreencherGrade(FMemConferidos, DBGridConferidos, FConferidos);
end;

function TFrmValidarRI.QuantidadeDigitada: Double;
var
  Qt: Double;
begin
  { O fnpQtde do 2030 tem 3 casas; vazio = 1 unidade. }
  if not TryStrToFloat(Trim(fnpQtde.Text), Qt) or (Qt <= 0) then
    Qt := 1;
  Result := Qt;
end;

function TFrmValidarRI.LocalizarItem(const ACodigo: string): Integer;
var
  I: Integer;
  Cod: Int64;
begin
  { Como no fnCodBarraValidaKeyDown: Locate por CODAUXILIAR e, não achando, por CODPROD. }
  for I := 0 to High(FConferir) do
    if FConferir[I].CodAuxiliar = ACodigo then
      Exit(I);
  if TryStrToInt64(ACodigo, Cod) then
    for I := 0 to High(FConferir) do
      if FConferir[I].CodProd = Cod then
        Exit(I);
  Result := -1;
end;

procedure TFrmValidarRI.MoverParaConferidos(AIndice: Integer);
var
  I: Integer;
begin
  SetLength(FConferidos, Length(FConferidos) + 1);
  FConferidos[High(FConferidos)] := FConferir[AIndice];
  for I := AIndice to High(FConferir) - 1 do
    FConferir[I] := FConferir[I + 1];
  SetLength(FConferir, Length(FConferir) - 1);
end;

procedure TFrmValidarRI.ConfirmarItem(AIndice: Integer; AQtde: Double);
begin
  FConferir[AIndice].QtValida := FConferir[AIndice].QtValida + AQtde;
  if FConferir[AIndice].QtValida >= FConferir[AIndice].Qt then
  begin
    FConferir[AIndice].QtValida := FConferir[AIndice].Qt;
    MoverParaConferidos(AIndice);
  end;
  MostrarItens;
end;

procedure TFrmValidarRI.Bipar;
var
  Codigo: string;
  Indice: Integer;
begin
  Codigo := Trim(fnCodBarraValida.Text);
  if (Codigo = '') or (StrToInt64Def(Codigo, 0) = 0) then
  begin
    MensagemInforma('Código de Barras / Produto não pode ser zero.');
    fnCodBarraValida.Text := '';
    if fnCodBarraValida.CanFocus then
      fnCodBarraValida.SetFocus;
    Exit;
  end;

  Indice := LocalizarItem(Codigo);
  if Indice < 0 then
  begin
    { No 2030 este ramo chamaria a inclusão de itens pela rotina 4136 quando o parâmetro permite;
      aqui vale sempre a mensagem do ramo "não permite". }
    MensagemInforma('Produto não localizado, não será acionado a inclusão de itens.'#13 +
      'Parametro da 2030: Permitir incluir item? Marcado: Não');
    fnpQtde.Text := '1';
    fnCodBarraValida.Text := '';
    if fnCodBarraValida.CanFocus then
      fnCodBarraValida.SetFocus;
    Exit;
  end;

  ConfirmarItem(Indice, QuantidadeDigitada);
  fnpQtde.Text := '1';
  fnCodBarraValida.Text := '';
  if fnCodBarraValida.CanFocus then
    fnCodBarraValida.SetFocus;

  if TudoConferido then
  begin
    FValidado := True;
    MensagemInforma('Conferência dos itens de Retirada Imediata concluída.');
    Close;
  end;
end;

function TFrmValidarRI.TudoConferido: Boolean;
begin
  Result := Length(FConferir) = 0;
end;

procedure TFrmValidarRI.PesquisarPreco;
begin
  { FormKeyPress do 2030: PARAMETRO.PERMITIPESQUISAPRECO = 'N' bloqueia; senão abre o frm00100. }
  if FProdutos.ParametrosPesquisa.PermitePesquisaPreco = 'N' then
  begin
    MensagemInforma('Não é permitido pesquisar preço.');
    Exit;
  end;
  TFrmPesquisaPreco.Executar(FProdutos, FCodFilial);
end;

procedure TFrmValidarRI.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Key := 0;
    Close;
  end;
end;

procedure TFrmValidarRI.FormKeyPress(Sender: TObject; var Key: Char);
begin
  { Atalhos do FormKeyPress do 2030; a bipagem tem os próprios eventos e não passa por aqui. }
  if ActiveControl = fnCodBarraValida then
    Exit;
  case UpCase(Key) of
    'R': Close;
    'C': PesquisarPreco;
    'M': btnMODIFICARPEDIDOClick(Self);
  else
    Exit;
  end;
  Key := #0;
end;

procedure TFrmValidarRI.fnpQtdeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key <> VK_RETURN then
    Exit;
  Key := 0;
  if fnCodBarraValida.CanFocus then
    fnCodBarraValida.SetFocus;
end;

procedure TFrmValidarRI.fnCodBarraValidaKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key <> VK_RETURN then
    Exit;
  Key := 0;
  Bipar;
end;

procedure TFrmValidarRI.fnCodBarraValidaKeyPress(Sender: TObject; var Key: Char);
begin
  { Dica da tela: "digite por exemplo 2,5 e depois pressione *" — o valor digitado vira a quantidade. }
  if Key <> '*' then
    Exit;
  Key := #0;
  if Trim(fnCodBarraValida.Text) <> '' then
    fnpQtde.Text := Trim(fnCodBarraValida.Text);
  fnCodBarraValida.Text := '';
  if fnCodBarraValida.CanFocus then
    fnCodBarraValida.SetFocus;
end;

procedure TFrmValidarRI.btnLiberarRIClick(Sender: TObject);
begin
  if MessageDlg('Deseja Realmente liberar os produtos'#13'de "Retirada Imediata" sem conferência?',
       mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  if not TFrmAutorizacao.SolicitarPermissao(FLogin, 'Liberar RI sem conferência?') then
    Exit;
  FValidado := True;
  MensagemInforma('Conferência liberada com sucesso.');
  Close;
end;

procedure TFrmValidarRI.btnMODIFICARPEDIDOClick(Sender: TObject);
begin
  { prcModificarPedido('ALTERAR') do 2030 abre a rotina 4136 do WinThor, que não existe neste PDV. }
  MensagemInforma('M - Inserir / Modificar Itens'#13#13 +
    'A inclusão/alteração de itens do pedido é feita pela rotina 4136 do WinThor,'#13 +
    'que não é acionada nesta versão do PDV.');
end;

procedure TFrmValidarRI.BtnLocalizarClick(Sender: TObject);
begin
  { No 2030 o BtnLocalizar desta tela tem a legenda "Fechar". }
  Close;
end;

end.
