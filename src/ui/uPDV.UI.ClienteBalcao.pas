unit uPDV.UI.ClienteBalcao;

{ B - Dados Cliente Consumidor Final (venda assistida). O .dfm é o frmClienteBALCAO (ufrmClienteBALCAO) do 2030
  convertido pelo tools/conversor-dfm: TDBEdit -> TEdit (mesmas posições, CharCase e ordem de tabulação) e a
  moldura TWallpaperRotinaPC -> TPanel com a faixa de título em azul Jurunense.

  Como no 2030 (TfrmVendaAssistida.sbDadosClienteBalcaoClick 0x2B52610 e fontes\untClienteBALCAO.pas):
  - só para o consumidor final (código de cliente 1, 2 ou 3); senão 'Alteração dos Dados do Cliente Permitida
    Apenas para Cliente Consumidor Final.(Cod.Cliente=1, 2 e 3).';
  - os campos vêm do PCVENDACONSUM do pedido ou, sem linha, do cliente do pedido;
  - CPF/CNPJ obrigatório para venda a partir de PARAMETRO.VALOROBRIGDIGCPFCNPJ quando
    PARAMETRO.SOLICITACPFCNPJECF = 'S' (os dois campos ficam lado a lado no qryPARAMETRO, offsets 0x4DC/0x4E0
    lidos pelo sbDadosClienteBalcaoClick);
  - Confirmar (BtnConfirmarClick): Razão Social e CNPJ/CPF obrigatórios; os números de preenchimento
    (11111111111, 00000000000, 11111111979 ...) contam como não informados; CPF/CNPJ com dígito errado é
    recusado; grava PCVENDACONSUM do TV7 (e do TV8, se já existir) numa transação;
  - Enter passa para o próximo campo (FormKeyPress).
  O 2030 também grava o PCVENDACONSUM local (Firebird, por NUMNOTA) para o destinatário do cupom da parte RI:
  entra com a NFC-e. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  uPDV.Venda, uPDV.Repo.PedidoVA, uPDV.UI.Tema;

type
  TFrmClienteBalcao = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    Label4: TLabel;
    Label3: TLabel;
    Label1: TLabel;
    Label2: TLabel;
    Label7: TLabel;
    Label9: TLabel;
    Label10: TLabel;
    Label8: TLabel;
    Panel2: TPanel;
    BtnConfirmar: TBitBtn;
    BtnCancelar: TBitBtn;
    DBEdit1: TEdit;
    DBEdit2: TEdit;
    DBEdit3: TEdit;
    DBEdit4: TEdit;
    DBEdit5: TEdit;
    DBEdit6: TEdit;
    DBEdit7: TEdit;
    DBEdit8: TEdit;
    pnMenuFiscal: TPanel;
    Label5: TLabel;
    Label6: TLabel;
  private
    FRepo: TRepoPedidoVA;
    FNumPed: Int64;
    FCepEnt: string;
    FObrigarCPF: Boolean;
    FValorObriga: Currency;
    FConfirmado: Boolean;
    FModoBalcao: Boolean;
    FConsumidor: TConsumidorBalcao;
    procedure Preparar;
    procedure MostrarDados(const ADados: TDadosConsumidor);
    function MensagemObrigatorio: string;
    procedure BtnConfirmarClick(Sender: TObject);
    procedure BtnCancelarClick(Sender: TObject);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  public
    { InformarCPF_VA: devolve True se os dados foram gravados no PCVENDACONSUM do pedido. }
    class function InformarCPF_VA(ARepo: TRepoPedidoVA; ANumPed, ACodCli: Int64; AVlAtend: Currency): Boolean;
    { InformarCPF no fechamento do balcão (sbDadosBalcaoClick): só CODCLI 1/2/3; devolve os dados em
      memória (PCVENDACONSUM local entra com a NFC-e). }
    class function InformarCPF_Balcao(ACodCli: Integer; AVlAtend, AValorObriga: Currency;
      var AConsumidor: TConsumidorBalcao): Boolean;
  end;

{ CPF (11) ou CNPJ (14 dígitos) com dígitos verificadores corretos. }
function CpfCnpjValido(const ADoc: string): Boolean;

implementation

{$R *.dfm}

function SoDigitos(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    if CharInSet(C, ['0'..'9']) then
      Result := Result + C;
end;

function CpfCnpjValido(const ADoc: string): Boolean;

  function Digito(const ABase: string; const APesos: array of Integer): Integer;
  var
    I, Soma: Integer;
  begin
    Soma := 0;
    for I := 1 to Length(ABase) do
      Inc(Soma, (Ord(ABase[I]) - Ord('0')) * APesos[I - 1]);
    Result := 11 - Soma mod 11;
    if Result >= 10 then
      Result := 0;
  end;

const
  PESOS_CPF1: array[0..8] of Integer = (10, 9, 8, 7, 6, 5, 4, 3, 2);
  PESOS_CPF2: array[0..9] of Integer = (11, 10, 9, 8, 7, 6, 5, 4, 3, 2);
  PESOS_CNPJ1: array[0..11] of Integer = (5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2);
  PESOS_CNPJ2: array[0..12] of Integer = (6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2);
var
  D: string;
begin
  D := SoDigitos(ADoc);
  Result := False;
  if (Length(D) = 11) and (D <> StringOfChar(D[1], 11)) then
    Result := (Digito(Copy(D, 1, 9), PESOS_CPF1) = Ord(D[10]) - Ord('0')) and
      (Digito(Copy(D, 1, 10), PESOS_CPF2) = Ord(D[11]) - Ord('0'))
  else if (Length(D) = 14) and (D <> StringOfChar(D[1], 14)) then
    Result := (Digito(Copy(D, 1, 12), PESOS_CNPJ1) = Ord(D[13]) - Ord('0')) and
      (Digito(Copy(D, 1, 13), PESOS_CNPJ2) = Ord(D[14]) - Ord('0'));
end;

{ Números que o 2030 aceita como "CPF/CNPJ não informado" (literais do BtnConfirmarClick). }
function DocumentoPreenchimento(const ADoc: string): Boolean;
const
  NUMEROS: array[0..5] of string = ('11111111111111', '111111111111111111', '11111111111', '00000000000000',
    '00000000000', '11111111979');
var
  D, N: string;
begin
  D := SoDigitos(ADoc);
  Result := False;
  for N in NUMEROS do
    if D = N then
      Exit(True);
end;

class function TFrmClienteBalcao.InformarCPF_VA(ARepo: TRepoPedidoVA; ANumPed, ACodCli: Int64;
  AVlAtend: Currency): Boolean;
var
  F: TFrmClienteBalcao;
  Dados: TDadosConsumidor;
begin
  Result := False;
  if (ACodCli < 1) or (ACodCli > 3) then
  begin
    MensagemInforma('Alteração dos Dados do Cliente Permitida Apenas para Cliente Consumidor Final.' +
      '(Cod.Cliente=1, 2 e 3).');
    Exit;
  end;
  F := TFrmClienteBalcao.Create(Application);
  try
    F.FRepo := ARepo;
    F.FNumPed := ANumPed;
    F.FModoBalcao := False;
    F.FValorObriga := ARepo.ValorObrigaCpfCnpj;
    F.FObrigarCPF := (F.FValorObriga > 0) and (F.FValorObriga <= AVlAtend);
    Dados := ARepo.LerConsumidor(ANumPed, ACodCli);
    F.Preparar;
    F.MostrarDados(Dados);
    F.ShowModal;
    Result := F.FConfirmado;
  finally
    F.Free;
  end;
end;

class function TFrmClienteBalcao.InformarCPF_Balcao(ACodCli: Integer; AVlAtend, AValorObriga: Currency;
  var AConsumidor: TConsumidorBalcao): Boolean;
var
  F: TFrmClienteBalcao;
  Dados: TDadosConsumidor;
begin
  Result := False;
  if (ACodCli < 1) or (ACodCli > 3) then
  begin
    MensagemInforma('Alteração dos Dados do Cliente Permitida Apenas para Cliente Consumidor Final.' +
      '(Cod.Cliente=1, 2 e 3).');
    Exit;
  end;
  F := TFrmClienteBalcao.Create(Application);
  try
    F.FRepo := nil;
    F.FNumPed := 0;
    F.FModoBalcao := True;
    F.FValorObriga := AValorObriga;
    F.FObrigarCPF := (F.FValorObriga > 0) and (F.FValorObriga <= AVlAtend);
    Dados := Default(TDadosConsumidor);
    if AConsumidor.Informado then
    begin
      Dados.Cliente := AConsumidor.Cliente;
      Dados.CgcEnt := AConsumidor.CgcEnt;
      Dados.EnderEnt := AConsumidor.EnderecoEnt;
      Dados.BairroEnt := AConsumidor.BairroEnt;
      Dados.MunicEnt := AConsumidor.MunicipioEnt;
      Dados.EstEnt := AConsumidor.EstEnt;
      Dados.IeEnt := AConsumidor.IeEnt;
      Dados.IdEstrangeiro := AConsumidor.IdEstrangeiro;
    end;
    F.Preparar;
    F.MostrarDados(Dados);
    F.ShowModal;
    Result := F.FConfirmado;
    if Result then
      AConsumidor := F.FConsumidor;
  finally
    F.Free;
  end;
end;

procedure TFrmClienteBalcao.Preparar;
begin
  OnKeyPress := FormKeyPress;
  OnShow := FormShow;
  OnCloseQuery := FormCloseQuery;
  BtnConfirmar.OnClick := BtnConfirmarClick;
  BtnCancelar.OnClick := BtnCancelarClick;
  btnFecharRotina.OnClick := BtnCancelarClick;
  { Tamanhos das colunas de PCVENDACONSUM (o TDBEdit do 2030 herdava do campo). }
  DBEdit1.MaxLength := 60;
  DBEdit2.MaxLength := 40;
  DBEdit3.MaxLength := 40;
  DBEdit4.MaxLength := 15;
  DBEdit5.MaxLength := 2;
  DBEdit6.MaxLength := 18;
  DBEdit7.MaxLength := 15;
  DBEdit8.MaxLength := 20;
end;

procedure TFrmClienteBalcao.MostrarDados(const ADados: TDadosConsumidor);
begin
  DBEdit1.Text := ADados.Cliente;
  DBEdit2.Text := ADados.EnderEnt;
  DBEdit3.Text := ADados.BairroEnt;
  DBEdit4.Text := ADados.MunicEnt;
  DBEdit5.Text := ADados.EstEnt;
  DBEdit6.Text := ADados.CgcEnt;
  DBEdit7.Text := ADados.IeEnt;
  DBEdit8.Text := ADados.IdEstrangeiro;
  FCepEnt := ADados.CepEnt;
end;

function TFrmClienteBalcao.MensagemObrigatorio: string;
begin
  Result := Format('CNPJ/CPF obrigatório para venda acima de R$ %f', [Double(FValorObriga)]);
end;

procedure TFrmClienteBalcao.FormShow(Sender: TObject);
begin
  DBEdit6.SetFocus;
end;

procedure TFrmClienteBalcao.FormKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    PostMessage(Handle, WM_NEXTDLGCTL, 0, 0);
  end;
end;

procedure TFrmClienteBalcao.BtnConfirmarClick(Sender: TObject);
var
  Dados: TDadosConsumidor;
begin
  if Trim(DBEdit1.Text) = '' then
  begin
    MensagemInforma('Razão Social Obrigatória.');
    DBEdit1.SetFocus;
    Exit;
  end;
  if Trim(DBEdit6.Text) = '' then
  begin
    MensagemInforma('CNPJ/CPF Obrigatório.');
    DBEdit6.SetFocus;
    Exit;
  end;
  if DocumentoPreenchimento(DBEdit6.Text) then
  begin
    if FObrigarCPF then
    begin
      MensagemInforma(MensagemObrigatorio);
      DBEdit6.SetFocus;
      Exit;
    end;
  end
  else if not CpfCnpjValido(DBEdit6.Text) then
  begin
    MensagemInforma('CPF/CNPJ Inválido.');
    DBEdit6.SetFocus;
    Exit;
  end;

  Dados := Default(TDadosConsumidor);
  Dados.Cliente := Trim(DBEdit1.Text);
  Dados.EnderEnt := Trim(DBEdit2.Text);
  Dados.BairroEnt := Trim(DBEdit3.Text);
  Dados.MunicEnt := Trim(DBEdit4.Text);
  Dados.EstEnt := Trim(DBEdit5.Text);
  Dados.CgcEnt := Trim(DBEdit6.Text);
  Dados.IeEnt := Trim(DBEdit7.Text);
  Dados.IdEstrangeiro := Trim(DBEdit8.Text);
  Dados.CepEnt := FCepEnt;
  if FModoBalcao then
  begin
    FConsumidor := Default(TConsumidorBalcao);
    FConsumidor.Informado := True;
    FConsumidor.Cliente := Dados.Cliente;
    FConsumidor.CgcEnt := Dados.CgcEnt;
    FConsumidor.EnderecoEnt := Dados.EnderEnt;
    FConsumidor.BairroEnt := Dados.BairroEnt;
    FConsumidor.MunicipioEnt := Dados.MunicEnt;
    FConsumidor.EstEnt := Dados.EstEnt;
    FConsumidor.IeEnt := Dados.IeEnt;
    FConsumidor.IdEstrangeiro := Dados.IdEstrangeiro;
  end
  else
  try
    FRepo.GravarConsumidor(FNumPed, Dados);
  except
    on E: Exception do
    begin
      MessageDlg('Erro ao tentar gravar dados consumidor final.'#13#13'Retorno do Sistema: ' + E.Message,
        mtError, [mbOK], 0);
      Exit;
    end;
  end;
  FConfirmado := True;
  Close;
end;

procedure TFrmClienteBalcao.BtnCancelarClick(Sender: TObject);
begin
  Close;
end;

procedure TFrmClienteBalcao.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  { FormClose / BtnCancelarClick do 2030: com CPF obrigatório não sai sem informar o documento. }
  if FObrigarCPF and not FConfirmado then
  begin
    MensagemInforma(MensagemObrigatorio);
    DBEdit6.SetFocus;
    CanClose := False;
  end;
end;

end.
