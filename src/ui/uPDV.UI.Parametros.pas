unit uPDV.UI.Parametros;

{ M / menu Rotinas → Abrir e Fechar Caixa / Parâmetros (uFrmParametro do 2030).
  No 2030: SolicitarPermissao('Parâmetros') e abre a grade DevExpress do PARAMETRO.
  Aqui: mesma senha; consulta (só SELECT) dos campos usados pelo PDV + atalho F4 para
  Configurações NFC-e (.ini). Edição completa do PARAMETRO Firebird fica para depois
  (precisa autorização explícita de escrita). }

interface

uses
  Winapi.Windows, System.SysUtils, System.StrUtils, System.Classes, System.UITypes, Data.DB,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  FireDAC.Comp.Client, RxDBCtrl, uPDV.Config, uPDV.Conexoes, uPDV.Tipos,
  uPDV.Servico.Login, uPDV.UI.Tema, uPDV.UI.Autorizacao, uPDV.UI.ConfigNFCe;

type
  TFrmParametros = class(TForm)
    lblTitulo: TLabel;
    Label1: TLabel;
    grdParametros: TRxDBGrid;
  private
    FConfig: TPDVConfig;
    FContexto: TContextoPDV;
    FMem: TFDMemTable;
    procedure Preparar;
    procedure CarregarGrade;
    procedure Adicionar(const ANome, AValor: string);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    class procedure Executar(AConfig: TPDVConfig; ALogin: TServicoLogin;
      const AContexto: TContextoPDV);
  end;

implementation

{$R *.dfm}

class procedure TFrmParametros.Executar(AConfig: TPDVConfig; ALogin: TServicoLogin;
  const AContexto: TContextoPDV);
var
  F: TFrmParametros;
begin
  { AbrireFecharCaixaParametros1Click do 2030: senha 'Parâmetros' antes de abrir. }
  if not TFrmAutorizacao.SolicitarPermissao(ALogin, 'Parâmetros') then
    Exit;
  F := TFrmParametros.Create(nil);
  try
    F.FConfig := AConfig;
    F.FContexto := AContexto;
    F.Preparar;
    F.CarregarGrade;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmParametros.Preparar;
begin
  Color := JURU_AZUL;
  KeyPreview := True;
  OnKeyDown := FormKeyDown;
  FMem := TDesenhoGrade.Configurar(grdParametros, [
    Coluna('CAMPO', 'Campo', 220),
    Coluna('VALOR', 'Valor', 450)]);
end;

procedure TFrmParametros.Adicionar(const ANome, AValor: string);
begin
  FMem.Append;
  FMem.FieldByName('CAMPO').AsString := ANome;
  FMem.FieldByName('VALOR').AsString := AValor;
  FMem.Post;
end;

procedure TFrmParametros.CarregarGrade;
var
  P: TParametrosPDV;
begin
  P := FContexto.Parametros;
  LimparGrade(grdParametros);
  FMem.DisableControls;
  try
    Adicionar('— Empresa —', '');
    Adicionar('CODFILIAL', P.CodFilial);
    Adicionar('EMPRESA', P.Empresa);
    Adicionar('CPFCNPJ', P.CpfCnpj);
    Adicionar('IE', P.IE);
    Adicionar('ESTADO', P.Estado);
    Adicionar('— Endereço —', '');
    Adicionar('ENDERECO', P.Endereco);
    Adicionar('NUMERO', P.Numero);
    Adicionar('BAIRRO', P.Bairro);
    Adicionar('CIDADE', P.Cidade);
    Adicionar('CEP', P.Cep);
    Adicionar('TELEFONE', P.Telefone);
    Adicionar('CODIBGECIDADE', IntToStr(P.CodIbgeCidade));
    Adicionar('— Caixa / NFC-e —', '');
    Adicionar('NUMCX', IntToStr(P.NumCx));
    Adicionar('NUMCXFISCAL', IntToStr(P.NumCxFiscal));
    Adicionar('AMBIENTE', P.AmbienteNFCe);
    Adicionar('TIPOIMPNFCE', P.TipoImpNFCe);
    Adicionar('REGIME', P.Regime);
    Adicionar('CANCELARITEM', P.CancelarItem);
    Adicionar('CANCELARVENDA', P.CancelarVenda);
    Adicionar('ULTIMOCUPOMTV8', P.UltimoCupomTV8);
    Adicionar('USAVENDAASSISTIDA', BoolToStr(P.UsaVendaAssistida, True));
    Adicionar('— Payment Hub (rotina 535) —', '');
    Adicionar('UTILIZAPAYMENTHUB', BoolToStr(P.UtilizaPaymentHub, True));
    Adicionar('HUBBASEURL', P.HubBaseUrl);
    Adicionar('HUBUSERNAME', P.HubUserName);
    Adicionar('HUBCLIENTID', P.HubClientId);
    Adicionar('HUBAPI', P.HubApi);
    Adicionar('HUBTOKEN', IfThen(Trim(P.HubToken) <> '', '(preenchido)', ''));
    Adicionar('HUBPASSWORD', IfThen(Trim(P.HubPassword) <> '', '(preenchido)', ''));
    Adicionar('HUBCLIENTSECRET', IfThen(Trim(P.HubClientSecret) <> '', '(preenchido)', ''));
    Adicionar('VINCULAPAGTONFE', BoolToStr(P.VinculaPagtoNFe, True));
    Adicionar('— NFC-e (rotina 535) —', '');
    Adicionar('CERTIFICADOA1', IfThen(Length(P.CertificadoA1) > 0,
      Format('%d bytes', [Length(P.CertificadoA1)]), '(vazio)'));
    Adicionar('IDTOKENCERTIFICADOA1', P.IdTokenCertificadoA1);
    Adicionar('TOKENCERTIFICADOA1', IfThen(Trim(P.TokenCertificadoA1) <> '', '(preenchido)', ''));
    Adicionar('SENHACERTIFICADO', IfThen(Trim(P.SenhaCertificado) <> '', '(preenchido)', ''));
    Adicionar('Certificado535Pronto', BoolToStr(P.Certificado535Pronto, True));
    Adicionar('— .ini [NFCe] —', '');
    Adicionar('Habilitado', BoolToStr(FConfig.NFCe.Habilitado, True));
    Adicionar('Ambiente (.ini)', FConfig.NFCe.Ambiente);
    Adicionar('PathSchemas', FConfig.NFCe.PathSchemas);
    if not FMem.IsEmpty then
      FMem.First;
  finally
    FMem.EnableControls;
  end;
end;

procedure TFrmParametros.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift <> [] then
    Exit;
  case Key of
    VK_ESCAPE:
      begin
        Key := 0;
        ModalResult := mrCancel;
      end;
    VK_F4:
      begin
        Key := 0;
        TFrmConfigNFCe.Executar(FConfig, FContexto);
        CarregarGrade;
      end;
  end;
end;

end.
