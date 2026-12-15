unit uPDV.UI.ReportsNFCe;

{ Relatórios gerenciais NFC-e (ppRelatoriosNFCE / ppRelatoriosA4NFCE) extraídos de
  docs/Rotina2030_v36-main/Unt00001.dfm. No 2030 saem do fluxo de emissão/controle NFC-e
  (MODELOIMPRESSAONFCE). Aqui ficam disponíveis para o Controle NFC-e / reimpressão. }

interface

uses
  System.SysUtils, System.Classes, Data.DB, Vcl.Controls, Vcl.Forms,
  ppComm, ppRelatv, ppDB, ppDBPipe, ppProd, ppClass, ppReport, ppCtrls, ppPrnabl,
  ppBands, ppCache, ppDesignLayer, ppParameter, ppStrtch, ppMemo, ppRegion;

type
  TFrmReportsNFCe = class(TForm)
    ppRelatoriosNFCE: TppReport;
    ppRelatoriosA4NFCE: TppReport;
  public
    { Imprime o report bobina ou A4 ligado a um DataSource já aberto (CRECEBER/NFSAID). }
    class procedure ImprimirBobina(ADataSource: TDataSource);
    class procedure ImprimirA4(ADataSource: TDataSource);
  end;

implementation

{$R *.dfm}

uses
  ppTypes;

class procedure TFrmReportsNFCe.ImprimirBobina(ADataSource: TDataSource);
var
  F: TFrmReportsNFCe;
  Pipe: TppDBPipeline;
begin
  if (ADataSource = nil) or (ADataSource.DataSet = nil) or not ADataSource.DataSet.Active then
    raise Exception.Create('Não há dados para o relatório NFC-e.');
  F := TFrmReportsNFCe.Create(nil);
  Pipe := TppDBPipeline.Create(F);
  try
    Pipe.DataSource := ADataSource;
    F.ppRelatoriosNFCE.DataPipeline := Pipe;
    F.ppRelatoriosNFCE.ShowPrintDialog := False;
    F.ppRelatoriosNFCE.DeviceType := dtScreen;
    F.ppRelatoriosNFCE.Print;
  finally
    F.Free;
  end;
end;

class procedure TFrmReportsNFCe.ImprimirA4(ADataSource: TDataSource);
var
  F: TFrmReportsNFCe;
  Pipe: TppDBPipeline;
begin
  if (ADataSource = nil) or (ADataSource.DataSet = nil) or not ADataSource.DataSet.Active then
    raise Exception.Create('Não há dados para o relatório NFC-e.');
  F := TFrmReportsNFCe.Create(nil);
  Pipe := TppDBPipeline.Create(F);
  try
    Pipe.DataSource := ADataSource;
    F.ppRelatoriosA4NFCE.DataPipeline := Pipe;
    F.ppRelatoriosA4NFCE.ShowPrintDialog := False;
    F.ppRelatoriosA4NFCE.DeviceType := dtScreen;
    F.ppRelatoriosA4NFCE.Print;
  finally
    F.Free;
  end;
end;

end.
