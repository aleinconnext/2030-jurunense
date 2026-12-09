unit uPDV.UI.Parametros;

{ M / menu Rotinas → Abrir e Fechar Caixa / Parâmetros (uFrmParametro do 2030).
  No 2030: SolicitarPermissao('Parâmetros') e abre a grade DevExpress do PARAMETRO.
  Aqui: mesma senha; consulta (só SELECT) dos campos usados pelo PDV + atalho F4 para
  Configurações NFC-e (.ini). Edição completa do PARAMETRO Firebird fica para depois
  (precisa autorização explícita de escrita). }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.Grids,
  uPDV.Config, uPDV.Conexoes, uPDV.Tipos, uPDV.Servico.Login, uPDV.UI.Tema,
  uPDV.UI.Autorizacao, uPDV.UI.ConfigNFCe;

type
  TFrmParametros = class(TForm)
    lblTitulo: TLabel;
    Label1: TLabel;
    grdParametros: TStringGrid;
  private
    FConfig: TPDVConfig;
    FContexto: TContextoPDV;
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
  grdParametros.Cells[0, 0] := 'Campo';
  grdParametros.Cells[1, 0] := 'Valor';
  grdParametros.RowCount := 1;
end;

procedure TFrmParametros.Adicionar(const ANome, AValor: string);
var
  R: Integer;
begin
  R := grdParametros.RowCount;
  grdParametros.RowCount := R + 1;
  grdParametros.Cells[0, R] := ANome;
  grdParametros.Cells[1, R] := AValor;
end;

procedure TFrmParametros.CarregarGrade;
var
  P: TParametrosPDV;
begin
  P := FContexto.Parametros;
  grdParametros.RowCount := 1;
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
  Adicionar('— .ini [NFCe] —', '');
  Adicionar('Habilitado', BoolToStr(FConfig.NFCe.Habilitado, True));
  Adicionar('Ambiente (.ini)', FConfig.NFCe.Ambiente);
  Adicionar('Certificado', FConfig.NFCe.Certificado);
  Adicionar('IdCSC', FConfig.NFCe.IdCSC);
  Adicionar('Status', FConfig.NFCe.ResumoStatus);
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
