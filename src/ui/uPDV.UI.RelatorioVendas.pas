unit uPDV.UI.RelatorioVendas;

{ Relatório de Vendas do caixa (menu "Vendas do caixa" / Vendas1 do frm00001).
  .dfm gerado de docs/Rotina2030_v36-main/ufrmRelatorioVendas.dfm (tools/extrair-relatorio-vendas.py):
  UI Jurunense + reports ReportBuilder (ppReport1/2/3 e ppTermico). Consultas Oracle via FireDAC
  (SQL reconstruído de 2030-eng-reversa\fontes\untRelatorioVendas.pas). Só SELECT. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, System.Variants,
  Data.DB, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Vcl.Buttons, Vcl.Grids,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error,
  FireDAC.DatS, FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Stan.Async, FireDAC.DApt,
  FireDAC.Comp.DataSet, FireDAC.Comp.Client, RxDBCtrl,
  ppComm, ppRelatv, ppDB, ppDBPipe, ppProd, ppClass, ppReport, ppCtrls, ppPrnabl,
  ppBands, ppCache, ppDesignLayer, ppParameter, ppStrtch, ppSubRpt, ppRegion, ppMemo,
  uPDV.Tipos, uPDV.Conexoes, uPDV.Servico.Login, uPDV.UI.Tema, uPDV.UI.Autorizacao;

type
  TFrmRelatorioVendas = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    Label3: TLabel;
    PageControl1: TPageControl;
    TabSheet1: TTabSheet;
    TabSheet2: TTabSheet;
    Label6: TLabel;
    edtDataIni: TDateTimePicker;
    edtDataFin: TDateTimePicker;
    btnLocalizar: TBitBtn;
    cxButton2: TBitBtn;
    DBGrid1: TRxDBGrid;
    Label1: TLabel;
    Label2: TLabel;
    edtDataIniPREST: TDateTimePicker;
    edtDataFinPREST: TDateTimePicker;
    btnLocalizarPREST: TBitBtn;
    cxButton3: TBitBtn;
    DBGrid3: TRxDBGrid;
    rdgTipoImp: TRadioGroup;
    DBLookupComboBox1: TComboBox;
    fnpCodFunc: TEdit;
    edtFuncionario: TEdit;
    dtsVendas: TDataSource;
    dtsPREST: TDataSource;
    dtsPRESTTotal: TDataSource;
    dtsCOBRANCA: TDataSource;
    ppDBPipeline1: TppDBPipeline;
    ppDBPipeline2: TppDBPipeline;
    ppDBPipeline3: TppDBPipeline;
    ppReport1: TppReport;
    ppReport2: TppReport;
    ppReport3: TppReport;
    ppTermico: TppReport;
    ppPeriodo: TppLabel;
    ppPeriodoPREST: TppLabel;
    ppLabel33: TppLabel;
  private
    FConexoes: TConexoes;
    FLogin: TServicoLogin;
    FContexto: TContextoPDV;
    FQryVendas: TFDQuery;
    FQryPREST: TFDQuery;
    FQryPRESTTotal: TFDQuery;
    FQryCobranca: TFDQuery;
    FCodigosCob: TStringList;
    procedure Preparar;
    procedure CriarQueries;
    function CodFuncInformado: Integer;
    function CodCobSelecionado: string;
    function TextoPeriodo(AIni, AFin: TDateTime): string;
    procedure PreencherCabecalhoTermico;
    procedure AtribuirLabel(const ANome, ATexto: string);
    procedure LocalizarVendas;
    procedure LocalizarPREST;
    procedure ImprimirVendas;
    procedure ImprimirPREST;
    procedure BuscarEmpregado;
    procedure CarregarCobrancas;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnFecharRotinaClick(Sender: TObject);
    procedure btnLocalizarClick(Sender: TObject);
    procedure cxButton2Click(Sender: TObject);
    procedure btnLocalizarPRESTClick(Sender: TObject);
    procedure cxButton3Click(Sender: TObject);
    procedure fnpCodFuncExit(Sender: TObject);
    procedure fnpCodFuncKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    destructor Destroy; override;
    class procedure Executar(AConexoes: TConexoes; ALogin: TServicoLogin;
      const AContexto: TContextoPDV);
  end;

implementation

{$R *.dfm}

uses
  ppTypes;

class procedure TFrmRelatorioVendas.Executar(AConexoes: TConexoes; ALogin: TServicoLogin;
  const AContexto: TContextoPDV);
var
  F: TFrmRelatorioVendas;
begin
  if not AConexoes.WinThorDisponivel then
  begin
    MensagemInforma('Não é possível abrir este relatório com a rotina trabalhando off-line.');
    Exit;
  end;
  F := TFrmRelatorioVendas.Create(Application);
  try
    F.FConexoes := AConexoes;
    F.FLogin := ALogin;
    F.FContexto := AContexto;
    F.Preparar;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmRelatorioVendas.CriarQueries;
begin
  FQryVendas := FConexoes.NovaQueryWinThor;
  FQryVendas.Name := 'qryVendas';
  FQryPREST := FConexoes.NovaQueryWinThor;
  FQryPREST.Name := 'qryPREST';
  FQryPRESTTotal := FConexoes.NovaQueryWinThor;
  FQryPRESTTotal.Name := 'qryPRESTTotal';
  FQryCobranca := FConexoes.NovaQueryWinThor;
  FQryCobranca.Name := 'qryCOBRANCA';

  dtsVendas.DataSet := FQryVendas;
  dtsPREST.DataSet := FQryPREST;
  dtsPRESTTotal.DataSet := FQryPRESTTotal;
  dtsCOBRANCA.DataSet := FQryCobranca;

  DBGrid1.DataSource := dtsVendas;
  DBGrid3.DataSource := dtsPREST;
  ppDBPipeline1.DataSource := dtsVendas;
  ppDBPipeline2.DataSource := dtsPREST;
  ppDBPipeline3.DataSource := dtsPRESTTotal;
end;

procedure TFrmRelatorioVendas.Preparar;
begin
  FCodigosCob := TStringList.Create;
  KeyPreview := True;
  OnKeyDown := FormKeyDown;
  btnFecharRotina.OnClick := btnFecharRotinaClick;
  btnLocalizar.OnClick := btnLocalizarClick;
  cxButton2.OnClick := cxButton2Click;
  btnLocalizarPREST.OnClick := btnLocalizarPRESTClick;
  cxButton3.OnClick := cxButton3Click;
  fnpCodFunc.OnExit := fnpCodFuncExit;
  fnpCodFunc.OnKeyDown := fnpCodFuncKeyDown;

  Color := JURU_AZUL;
  if pnTituloRotina <> nil then
    pnTituloRotina.Color := JURU_AZUL;

  CriarQueries;

  edtDataIni.Date := Date;
  edtDataFin.Date := Date;
  edtDataIniPREST.Date := Date;
  edtDataFinPREST.Date := Date;
  PageControl1.ActivePage := TabSheet1;

  fnpCodFunc.Text := IntToStr(FContexto.Operador.CodFunc);
  edtFuncionario.Text := FContexto.Operador.Nome;

  CarregarCobrancas;
  ActiveControl := fnpCodFunc;
end;

destructor TFrmRelatorioVendas.Destroy;
begin
  FCodigosCob.Free;
  FQryVendas.Free;
  FQryPREST.Free;
  FQryPRESTTotal.Free;
  FQryCobranca.Free;
  inherited;
end;

procedure TFrmRelatorioVendas.CarregarCobrancas;
begin
  { No 2030 qryCOBRANCA lê a tabela local COBRANCA (Firebird). }
  FCodigosCob.Clear;
  DBLookupComboBox1.Items.BeginUpdate;
  try
    DBLookupComboBox1.Items.Clear;
    DBLookupComboBox1.Items.Add('TODAS');
    FCodigosCob.Add('');
    FQryCobranca.Close;
    FQryCobranca.Connection := FConexoes.Local;
    FQryCobranca.SQL.Text :=
      'SELECT CODCOB, CODCOB || '' - '' || DESCRICAO AS DESCRICAO FROM COBRANCA ORDER BY 1';
    FQryCobranca.Open;
    while not FQryCobranca.Eof do
    begin
      DBLookupComboBox1.Items.Add(FQryCobranca.FieldByName('DESCRICAO').AsString);
      FCodigosCob.Add(FQryCobranca.FieldByName('CODCOB').AsString);
      FQryCobranca.Next;
    end;
  finally
    DBLookupComboBox1.Items.EndUpdate;
  end;
  if DBLookupComboBox1.Items.Count > 0 then
    DBLookupComboBox1.ItemIndex := 0;
end;

function TFrmRelatorioVendas.CodFuncInformado: Integer;
begin
  Result := StrToIntDef(Trim(fnpCodFunc.Text), 0);
end;

function TFrmRelatorioVendas.CodCobSelecionado: string;
begin
  Result := '';
  if (DBLookupComboBox1.ItemIndex >= 0) and (DBLookupComboBox1.ItemIndex < FCodigosCob.Count) then
    Result := FCodigosCob[DBLookupComboBox1.ItemIndex];
end;

function TFrmRelatorioVendas.TextoPeriodo(AIni, AFin: TDateTime): string;
begin
  Result := Format('Filial: %s - Cx: %d - Func.: %d - %s - Período: %s a %s',
    [FContexto.Parametros.CodFilial, FContexto.Parametros.NumCx, CodFuncInformado,
     edtFuncionario.Text, FormatDateTime('dd/mm/yy', AIni), FormatDateTime('dd/mm/yy', AFin)]);
end;

function AcharComponente(ADono: TComponent; const ANome: string): TComponent;
var
  I: Integer;
begin
  Result := ADono.FindComponent(ANome);
  if Result <> nil then
    Exit;
  for I := 0 to ADono.ComponentCount - 1 do
  begin
    Result := AcharComponente(ADono.Components[I], ANome);
    if Result <> nil then
      Exit;
  end;
end;

procedure TFrmRelatorioVendas.AtribuirLabel(const ANome, ATexto: string);
var
  C: TComponent;
begin
  C := AcharComponente(Self, ANome);
  if C is TppLabel then
    TppLabel(C).Caption := ATexto;
end;

procedure TFrmRelatorioVendas.PreencherCabecalhoTermico;
begin
  if ppLabel33 <> nil then
    ppLabel33.Caption := TextoPeriodo(edtDataIniPREST.Date, edtDataFinPREST.Date);
  AtribuirLabel('pplFilial', FContexto.Parametros.CodFilial);
  AtribuirLabel('pplOperador', edtFuncionario.Text);
  AtribuirLabel('pplCaixa', IntToStr(FContexto.Parametros.NumCx));
  AtribuirLabel('pplPeriodo',
    FormatDateTime('dd/mm/yyyy', edtDataIniPREST.Date) + ' a ' +
    FormatDateTime('dd/mm/yyyy', edtDataFinPREST.Date));
end;

procedure TFrmRelatorioVendas.BuscarEmpregado;
var
  Q: TFDQuery;
  Mat: Integer;
begin
  Mat := CodFuncInformado;
  if Mat <= 0 then
  begin
    edtFuncionario.Text := '';
    Exit;
  end;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text :=
      'SELECT NOME FROM PCEMPR ' +
      ' WHERE MATRICULA = :MATRICULA ' +
      '   AND NVL(SITUACAO, ''A'') = ''A'' ' +
      '   AND (CODSETOR = (SELECT CODSETOROPERCX FROM PCCONSUM) ' +
      '     OR CODSETOR = (SELECT CODSETORFISCALCX FROM PCCONSUM))';
    Q.ParamByName('MATRICULA').AsInteger := Mat;
    Q.Open;
    if Q.IsEmpty then
    begin
      MensagemInforma('Empregado não encontrado.');
      fnpCodFunc.Text := '';
      edtFuncionario.Text := '';
      if fnpCodFunc.CanFocus then
        fnpCodFunc.SetFocus;
    end
    else
      edtFuncionario.Text := Q.FieldByName('NOME').AsString;
  finally
    Q.Free;
  end;
end;

procedure TFrmRelatorioVendas.LocalizarVendas;
begin
  if CodFuncInformado <= 0 then
  begin
    MensagemInforma('Favor informar o empregado.');
    if fnpCodFunc.CanFocus then
      fnpCodFunc.SetFocus;
    Exit;
  end;
  FQryVendas.Close;
  FQryVendas.SQL.Text :=
    'SELECT N.NUMNOTA, N.NUMTRANSVENDA, N.DTSAIDA, N.ESPECIE, N.SERIE, N.VLTOTAL, N.CODCLI, ' +
    '       C.CLIENTE, N.CONDVENDA, N.VENDAASSISTIDA, N.PROTOCOLONFE, ' +
    '       DECODE(N.DOCEMISSAO, ''CE'', N.CHAVENFE, ''SF'', N.CHAVESAT, ''MF'', N.CHAVESAT, N.CHAVENFE) CHAVE, ' +
    '       N.SITUACAONFE, N.DOCEMISSAO, N.NUMITENS, TRUNC(N.DTCANCEL) DTCANCEL, ' +
    '       N.DTDEVOL, N.CODEMITENTE, N.CODFILIAL, N.CAIXA ' +
    '  FROM PCNFSAID N, PCCLIENT C ' +
    ' WHERE N.CODCLI = C.CODCLI ' +
    '   AND N.CODEMITENTE = :CODEMITENTE ' +
    '   AND N.CAIXA = :CAIXA ' +
    '   AND N.CODFILIAL = :CODFILIAL ' +
    '   AND N.SERIE <> ''OS'' ' +
    '   AND N.ESPECIE <> ''NE'' ' +
    '   AND N.DTCANCEL IS NULL ' +
    '   AND N.DTSAIDA BETWEEN TRUNC(:DTINI) AND TRUNC(:DTFIN) ' +
    ' ORDER BY N.DTSAIDA, N.NUMNOTA';
  FQryVendas.ParamByName('CODEMITENTE').AsInteger := CodFuncInformado;
  FQryVendas.ParamByName('CAIXA').AsInteger := FContexto.Parametros.NumCx;
  FQryVendas.ParamByName('CODFILIAL').AsString := FContexto.Parametros.CodFilial;
  FQryVendas.ParamByName('DTINI').AsDate := Trunc(edtDataIni.Date);
  FQryVendas.ParamByName('DTFIN').AsDate := Trunc(edtDataFin.Date);
  FQryVendas.Open;
end;

procedure TFrmRelatorioVendas.LocalizarPREST;
var
  CodCob: string;
begin
  if CodFuncInformado <= 0 then
  begin
    MensagemInforma('Favor informar o empregado.');
    if fnpCodFunc.CanFocus then
      fnpCodFunc.SetFocus;
    Exit;
  end;
  CodCob := CodCobSelecionado;
  FQryPREST.Close;
  FQryPREST.SQL.Clear;
  FQryPREST.SQL.Add('SELECT P.DUPLIC, P.PREST, P.NUMTRANSVENDA, P.DTEMISSAO,');
  FQryPREST.SQL.Add('       NVL(P.VPAGO, P.VALOR) VALOR, N.VLTOTAL, C.CODCLI, C.CLIENTE,');
  FQryPREST.SQL.Add('       N.CONDVENDA, N.VENDAASSISTIDA, N.PROTOCOLONFE, N.ESPECIE, N.SERIE,');
  FQryPREST.SQL.Add('       N.CHAVENFE, N.SITUACAONFE, N.DOCEMISSAO, N.NUMITENS,');
  FQryPREST.SQL.Add('       TRUNC(N.DTCANCEL) DTCANCEL, N.DTDEVOL, P.NUMCHECKOUT,');
  FQryPREST.SQL.Add('       P.CODFUNCCHECKOUT, P.CODFILIAL, P.CODCOB, O.COBRANCA, P.DTVENC, P.DTFECHA');
  FQryPREST.SQL.Add('  FROM PCPREST P, PCNFSAID N, PCCLIENT C, PCCOB O');
  FQryPREST.SQL.Add(' WHERE P.NUMTRANSVENDA = N.NUMTRANSVENDA(+)');
  FQryPREST.SQL.Add('   AND P.CODCLI = C.CODCLI');
  FQryPREST.SQL.Add('   AND P.CODCOB = O.CODCOB');
  FQryPREST.SQL.Add('   AND P.CODFUNCCHECKOUT = :CODFUNCCHECKOUT');
  FQryPREST.SQL.Add('   AND P.NUMCHECKOUT = :NUMCHECKOUT');
  FQryPREST.SQL.Add('   AND P.CODCOB NOT IN (''DESD'', ''CANC'')');
  FQryPREST.SQL.Add('   AND N.DTCANCEL IS NULL');
  if CodCob <> '' then
  begin
    FQryPREST.SQL.Add('   AND P.CODCOB = :CODCOB');
  end;
  FQryPREST.SQL.Add('   AND NVL(P.DTEMISSAOORIG, P.DTEMISSAO) BETWEEN :DTINI AND :DTFIN');
  FQryPREST.SQL.Add(' ORDER BY P.DTEMISSAO, P.DUPLIC');
  FQryPREST.ParamByName('CODFUNCCHECKOUT').AsInteger := CodFuncInformado;
  FQryPREST.ParamByName('NUMCHECKOUT').AsInteger := FContexto.Parametros.NumCx;
  FQryPREST.ParamByName('DTINI').AsDate := Trunc(edtDataIniPREST.Date);
  FQryPREST.ParamByName('DTFIN').AsDate := Trunc(edtDataFinPREST.Date);
  if CodCob <> '' then
    FQryPREST.ParamByName('CODCOB').AsString := CodCob;
  FQryPREST.Open;

  FQryPRESTTotal.Close;
  FQryPRESTTotal.SQL.Clear;
  FQryPRESTTotal.SQL.Add('SELECT SUM(NVL(P.VPAGO, P.VALOR)) VALOR, O.CODCOB, O.COBRANCA');
  FQryPRESTTotal.SQL.Add('  FROM PCPREST P, PCCOB O, PCNFSAID');
  FQryPRESTTotal.SQL.Add(' WHERE P.CODCOB = O.CODCOB');
  FQryPRESTTotal.SQL.Add('   AND P.CODFUNCCHECKOUT = :CODFUNCCHECKOUT');
  FQryPRESTTotal.SQL.Add('   AND P.NUMCHECKOUT = :NUMCHECKOUT');
  FQryPRESTTotal.SQL.Add('   AND P.CODCOB NOT IN (''DESD'', ''CANC'')');
  FQryPRESTTotal.SQL.Add('   AND P.NUMTRANSVENDA = PCNFSAID.NUMTRANSVENDA(+)');
  FQryPRESTTotal.SQL.Add('   AND PCNFSAID.DTCANCEL IS NULL');
  if CodCob <> '' then
    FQryPRESTTotal.SQL.Add('   AND P.CODCOB = :CODCOB');
  FQryPRESTTotal.SQL.Add('   AND NVL(P.DTEMISSAOORIG, P.DTEMISSAO) BETWEEN :DTINI AND :DTFIN');
  FQryPRESTTotal.SQL.Add(' GROUP BY O.CODCOB, O.COBRANCA');
  FQryPRESTTotal.SQL.Add(' ORDER BY O.COBRANCA');
  FQryPRESTTotal.ParamByName('CODFUNCCHECKOUT').AsInteger := CodFuncInformado;
  FQryPRESTTotal.ParamByName('NUMCHECKOUT').AsInteger := FContexto.Parametros.NumCx;
  FQryPRESTTotal.ParamByName('DTINI').AsDate := Trunc(edtDataIniPREST.Date);
  FQryPRESTTotal.ParamByName('DTFIN').AsDate := Trunc(edtDataFinPREST.Date);
  if CodCob <> '' then
    FQryPRESTTotal.ParamByName('CODCOB').AsString := CodCob;
  FQryPRESTTotal.Open;
end;

procedure TFrmRelatorioVendas.ImprimirVendas;
begin
  if not TFrmAutorizacao.SolicitarPermissao(FLogin, 'Imprimir relatório de vendas') then
    Exit;
  if (FQryVendas = nil) or not FQryVendas.Active then
  begin
    MensagemInforma('Favor realizar a busca para impressão do relatório.');
    Exit;
  end;
  if ppPeriodo <> nil then
    ppPeriodo.Caption := TextoPeriodo(edtDataIni.Date, edtDataFin.Date);
  ppReport1.ShowPrintDialog := False;
  ppReport1.DeviceType := dtScreen;
  ppReport1.Print;
end;

procedure TFrmRelatorioVendas.ImprimirPREST;
var
  Regiao: TppRegion;
begin
  if not TFrmAutorizacao.SolicitarPermissao(FLogin, 'Imprimir relatório de contas receber') then
    Exit;
  if (FQryPREST = nil) or not FQryPREST.Active then
  begin
    MensagemInforma('Favor realizar a busca para impressão do relatório.');
    Exit;
  end;
  PreencherCabecalhoTermico;
  if ppPeriodoPREST <> nil then
    ppPeriodoPREST.Caption := TextoPeriodo(edtDataIniPREST.Date, edtDataFinPREST.Date);

  if rdgTipoImp.ItemIndex = 1 then
  begin
    Regiao := AcharComponente(Self, 'ppRegionSemVendasBobina1') as TppRegion;
    if Regiao <> nil then
      Regiao.Visible := FQryPREST.IsEmpty;
    ppTermico.ShowPrintDialog := False;
    ppTermico.DeviceType := dtScreen;
    ppTermico.Print;
  end
  else
  begin
    ppReport2.ShowPrintDialog := False;
    ppReport2.DeviceType := dtScreen;
    ppReport2.Print;
  end;
end;

procedure TFrmRelatorioVendas.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

procedure TFrmRelatorioVendas.btnFecharRotinaClick(Sender: TObject);
begin
  Close;
end;

procedure TFrmRelatorioVendas.btnLocalizarClick(Sender: TObject);
begin
  LocalizarVendas;
end;

procedure TFrmRelatorioVendas.cxButton2Click(Sender: TObject);
begin
  ImprimirVendas;
end;

procedure TFrmRelatorioVendas.btnLocalizarPRESTClick(Sender: TObject);
begin
  LocalizarPREST;
end;

procedure TFrmRelatorioVendas.cxButton3Click(Sender: TObject);
begin
  ImprimirPREST;
end;

procedure TFrmRelatorioVendas.fnpCodFuncExit(Sender: TObject);
begin
  BuscarEmpregado;
end;

procedure TFrmRelatorioVendas.fnpCodFuncKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    BuscarEmpregado;
  end;
end;

end.
