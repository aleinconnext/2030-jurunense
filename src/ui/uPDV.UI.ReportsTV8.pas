unit uPDV.UI.ReportsTV8;

{ Relatórios TV8 (ppRelatorioTV8 / ppRelatorioTV8A4) extraídos de
  docs/Rotina2030_v36-main/fVendaAssistida.dfm. Usados na reimpressão da venda assistida. }

interface

uses
  System.SysUtils, System.Classes, Data.DB, Vcl.Controls, Vcl.Forms,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  ppComm, ppRelatv, ppDB, ppDBPipe, ppProd, ppClass, ppReport, ppCtrls, ppPrnabl,
  ppBands, ppCache, ppDesignLayer, ppParameter, ppStrtch, ppSubRpt, ppMemo, ppRegion,
  uPDV.Conexoes;

type
  TFrmReportsTV8 = class(TForm)
    ppDBPipeline1: TppDBPipeline;
    ppDBPipeline2: TppDBPipeline;
    dtsRelPedidoTV8: TDataSource;
    dtsItensTV8: TDataSource;
    ppRelatorioTV8: TppReport;
    ppRelatorioTV8A4: TppReport;
  public
    { Imprime o relatório do pedido TV8 (bobina). A4 fica disponível para extensão. }
    class procedure ImprimirBobina(AConexoes: TConexoes; ANumPed: Int64);
  end;

implementation

{$R *.dfm}

uses
  ppTypes;

class procedure TFrmReportsTV8.ImprimirBobina(AConexoes: TConexoes; ANumPed: Int64);
var
  F: TFrmReportsTV8;
  QCab, QItens: TFDQuery;
begin
  if not AConexoes.WinThorDisponivel then
    raise Exception.Create('Não é possível imprimir o relatório TV8 off-line.');
  F := TFrmReportsTV8.Create(nil);
  QCab := AConexoes.NovaQueryWinThor;
  QItens := AConexoes.NovaQueryWinThor;
  try
    QCab.SQL.Text :=
      'SELECT DISTINCT PCPEDC.NUMPED NUMPED, PCPEDC.DATA DATA, PCPEDC.CODUSUR CODUSUR, ' +
      '       PCPEDC.VLTOTAL VLTOTAL, NVL(PCPEDC.VLFRETE, 0) VLFRETE, ' +
      '       NVL(PCPEDC.VLOUTRASDESP, 0) VLOUTRASDESP, PCPEDC.CODCLI CODCLI, ' +
      '       PCPEDC.CODCOB, PCPLPAG.DESCRICAO, PCPEDC.CODFILIAL CODFILIAL, ' +
      '       PCPEDC.NUMCAR, PCPEDC.NUMPEDBNF, PCCLIENT.CLIENTE, PCUSUARI.NOME RCA, ' +
      '       SYSDATE DATAHORAEMISSAO ' +
      '  FROM PCPEDC, PCPEDI, PCCLIENT, PCUSUARI, PCPLPAG ' +
      ' WHERE PCPEDC.NUMPEDENTFUT = :NUMPED ' +
      '   AND PCPEDC.NUMPED = PCPEDI.NUMPED ' +
      '   AND PCPEDC.CODPLPAG = PCPLPAG.CODPLPAG ' +
      '   AND PCPEDC.CODCLI = PCCLIENT.CODCLI ' +
      '   AND PCPEDC.CODUSUR = PCUSUARI.CODUSUR ' +
      '   AND PCPEDI.TIPOENTREGA <> ''RI''';
    QCab.ParamByName('NUMPED').AsLargeInt := ANumPed;
    QCab.Open;
    if QCab.IsEmpty then
      raise Exception.Create('Pedido TV8 não localizado para o relatório.');

    QItens.SQL.Text :=
      'SELECT I.CODPROD, P.DESCRICAO, ' +
      '       (I.QT / DECODE(NVL(I.QTUNITEMB, 0), 0, 1, I.QTUNITEMB)) QT ' +
      '  FROM PCPEDI I, PCPRODUT P ' +
      ' WHERE I.CODPROD = P.CODPROD ' +
      '   AND I.NUMPED = :NUMPED';
    { Itens do TV8: no original AfterScroll do cabeçalho abre itens do NUMPED da linha. }
    QItens.ParamByName('NUMPED').AsLargeInt := QCab.FieldByName('NUMPED').AsLargeInt;
    QItens.Open;

    F.dtsRelPedidoTV8.DataSet := QCab;
    F.dtsItensTV8.DataSet := QItens;
    F.ppDBPipeline1.DataSource := F.dtsRelPedidoTV8;
    F.ppDBPipeline2.DataSource := F.dtsItensTV8;
    F.ppRelatorioTV8.ShowPrintDialog := False;
    F.ppRelatorioTV8.DeviceType := dtScreen;
    F.ppRelatorioTV8.Print;
  finally
    QItens.Free;
    QCab.Free;
    F.Free;
  end;
end;

end.
