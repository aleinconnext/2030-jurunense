# Gera esqueleto de uPDV.UI.Danfe.pas a partir do .dfm extraído (declarações dos campos).
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'conversor-dfm'))
import dfmparse

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..'))
DFM = os.path.join(ROOT, 'src', 'ui', 'uPDV.UI.Danfe.dfm')
OUT = os.path.join(ROOT, 'src', 'ui', 'uPDV.UI.Danfe.pas')

def decls(o, out):
    if o.name:
        out.append((o.name, o.cls))
    for c in o.children:
        decls(c, out)

CAB = r"""unit uPDV.UI.Danfe;

{ DANFE NFC-e via ReportBuilder — reports ppDanfe_NFCe_Bobina / A4 / Cancelamento
  extraídos de docs/Rotina2030_v36-main/uFrmDanfe.dfm (sem MFe/SAT e sem TBarcode2D).
  QR Code: ACBrDelphiZXingQRCode → ImagemQrCode → ppImage do report.
  Preenchimento a partir do XML autorizado (ACBr) + dados do caixa. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Variants, Data.DB,
  Datasnap.DBClient, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls,
  ppComm, ppRelatv, ppDB, ppDBPipe, ppProd, ppClass, ppReport, ppCtrls, ppPrnabl,
  ppBands, ppCache, ppDesignLayer, ppParameter, ppStrtch, ppMemo, ppRegion,
  ppSubRpt, ppBarCod, myChkBox,
  uPDV.Tipos, uPDV.Venda, uPDV.Config;

type
  TFrmDanfe = class(TForm)
"""

ROD = r"""  private
    procedure LimparDatasets;
    procedure GerarQrCode(const ATexto: string);
    procedure CopiarQrParaReports;
    procedure PreencherDoXml(const AXmlPath: string; const AContexto: TContextoPDV;
      const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
    procedure ImprimirReport(AReport: TppReport);
  public
    class procedure ImprimirBobina(AConfig: TPDVConfig; const AContexto: TContextoPDV;
      const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
    class procedure ImprimirA4(AConfig: TPDVConfig; const AContexto: TContextoPDV;
      const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
    class procedure ImprimirCancelamento(AConfig: TPDVConfig; const AContexto: TContextoPDV;
      const AXmlVenda, AXmlCancelamento: string);
  end;

implementation

{$R *.dfm}

uses
  ACBrNFe, ACBrNFe.Classes, pcnConversao, pcnConversaoNFe, ACBrDelphiZXingQRCode,
  ppTypes;

function SoDigitos(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    if CharInSet(C, ['0'..'9']) then
      Result := Result + C;
end;

procedure BitmapDoQr(ABmp: TBitmap; const ATexto: string; AEscala: Integer = 3);
var
  QR: TDelphiZXingQRCode;
  R, C, X, Y: Integer;
begin
  QR := TDelphiZXingQRCode.Create;
  try
    QR.Data := ATexto;
    QR.Encoding := qrUTF8BOM;
    QR.QuietZone := 2;
    QR.Update;
    ABmp.SetSize(QR.Columns * AEscala, QR.Rows * AEscala);
    ABmp.Canvas.Brush.Color := clWhite;
    ABmp.Canvas.FillRect(Rect(0, 0, ABmp.Width, ABmp.Height));
    ABmp.Canvas.Brush.Color := clBlack;
    for R := 0 to QR.Rows - 1 do
      for C := 0 to QR.Columns - 1 do
        if QR.IsBlack[R, C] then
          for Y := 0 to AEscala - 1 do
            for X := 0 to AEscala - 1 do
              ABmp.Canvas.Pixels[C * AEscala + X, R * AEscala + Y] := clBlack;
  finally
    QR.Free;
  end;
end;

class procedure TFrmDanfe.ImprimirBobina(AConfig: TPDVConfig; const AContexto: TContextoPDV;
  const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
var
  F: TFrmDanfe;
begin
  if (Trim(ADados.XmlPath) = '') or not FileExists(ADados.XmlPath) then
    raise Exception.Create('XML da NFC-e não encontrado para imprimir o DANFE.');
  F := TFrmDanfe.Create(nil);
  try
    F.PreencherDoXml(ADados.XmlPath, AContexto, AVenda, ADados);
    F.ImprimirReport(F.ppDanfe_NFCe_Bobina);
  finally
    F.Free;
  end;
end;

class procedure TFrmDanfe.ImprimirA4(AConfig: TPDVConfig; const AContexto: TContextoPDV;
  const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
var
  F: TFrmDanfe;
begin
  if (Trim(ADados.XmlPath) = '') or not FileExists(ADados.XmlPath) then
    raise Exception.Create('XML da NFC-e não encontrado para imprimir o DANFE.');
  F := TFrmDanfe.Create(nil);
  try
    F.PreencherDoXml(ADados.XmlPath, AContexto, AVenda, ADados);
    F.ImprimirReport(F.ppDanfe_NFCe_A4);
  finally
    F.Free;
  end;
end;

class procedure TFrmDanfe.ImprimirCancelamento(AConfig: TPDVConfig; const AContexto: TContextoPDV;
  const AXmlVenda, AXmlCancelamento: string);
begin
  { Cancelamento completo: preencher cds_infEvento/cds_protNFe a partir dos XMLs. }
  raise Exception.Create('Reimpressão de cancelamento DANFE ainda não ligada nesta versão.');
end;

procedure TFrmDanfe.LimparDatasets;
begin
  if cds_pag.Active then begin cds_pag.EmptyDataSet; end else cds_pag.CreateDataSet;
  if cds_det.Active then begin cds_det.EmptyDataSet; end else cds_det.CreateDataSet;
  if cds_ide.Active then begin cds_ide.EmptyDataSet; end else cds_ide.CreateDataSet;
  if cds_total.Active then begin cds_total.EmptyDataSet; end else cds_total.CreateDataSet;
  if cds_dest.Active then begin cds_dest.EmptyDataSet; end else cds_dest.CreateDataSet;
  if cds_infEvento.Active then begin cds_infEvento.EmptyDataSet; end else cds_infEvento.CreateDataSet;
  if cds_protNFe.Active then begin cds_protNFe.EmptyDataSet; end else cds_protNFe.CreateDataSet;
end;

procedure TFrmDanfe.GerarQrCode(const ATexto: string);
var
  Bmp: TBitmap;
begin
  if Trim(ATexto) = '' then
    Exit;
  Bmp := TBitmap.Create;
  try
    BitmapDoQr(Bmp, ATexto, 3);
    ImagemQrCode.Picture.Assign(Bmp);
  finally
    Bmp.Free;
  end;
end;

procedure TFrmDanfe.CopiarQrParaReports;
  procedure Atribuir(AImg: TppImage);
  begin
    if (AImg <> nil) and (ImagemQrCode.Picture.Graphic <> nil) then
      AImg.Picture.Assign(ImagemQrCode.Picture);
  end;
var
  C: TComponent;
begin
  C := FindComponent('ppImageQrCode_Bobina');
  if C is TppImage then
    Atribuir(TppImage(C));
  C := FindComponent('ppImageQrCode_A4');
  if C is TppImage then
    Atribuir(TppImage(C));
end;

procedure TFrmDanfe.ImprimirReport(AReport: TppReport);
begin
  if AReport = nil then
    Exit;
  AReport.ShowPrintDialog := False;
  AReport.DeviceType := dtPrinter;
  AReport.Print;
end;

procedure TFrmDanfe.PreencherDoXml(const AXmlPath: string; const AContexto: TContextoPDV;
  const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
var
  NFe: TACBrNFe;
  Nota: NotaFiscal;
  Ide: IdeNFe;
  Emit: Emit;
  Dest: Dest;
  Det: DetCollectionItem;
  Pag: TpagCollectionItem;
  I: Integer;
  Endereco: string;
  TotProd, TotDesc, TotOutro, TotNota: Currency;
begin
  LimparDatasets;
  NFe := TACBrNFe.Create(nil);
  try
    NFe.NotasFiscais.Clear;
    NFe.NotasFiscais.LoadFromFile(AXmlPath, False);
    if NFe.NotasFiscais.Count = 0 then
      raise Exception.Create('Não foi possível ler o XML da NFC-e.');
    Nota := NFe.NotasFiscais.Items[0];
    Ide := Nota.NFe.Ide;
    Emit := Nota.NFe.Emit;
    Dest := Nota.NFe.Dest;

    Endereco := Format('%s, %s, %s, %s-%s',
      [Emit.EnderEmit.xLgr, Emit.EnderEmit.nro, Emit.EnderEmit.xBairro,
       Emit.EnderEmit.xMun, Emit.EnderEmit.UF]);

    cds_ide.Append;
    if Assigned(cds_ide.FindField('emit_CNPJ')) then
      cds_ide.FieldByName('emit_CNPJ').AsString := SoDigitos(Emit.CNPJCPF);
    if Assigned(cds_ide.FindField('emit_xNome')) then
      cds_ide.FieldByName('emit_xNome').AsString := Emit.xNome;
    if Assigned(cds_ide.FindField('emit_xFant')) then
      cds_ide.FieldByName('emit_xFant').AsString := Emit.xFant;
    if Assigned(cds_ide.FindField('emit_endereco')) then
      cds_ide.FieldByName('emit_endereco').AsString := Endereco;
    if Assigned(cds_ide.FindField('emit_fone')) then
      cds_ide.FieldByName('emit_fone').AsString := Emit.EnderEmit.fone;
    if Assigned(cds_ide.FindField('emit_IE')) then
      cds_ide.FieldByName('emit_IE').AsString := Emit.IE;
    if Assigned(cds_ide.FindField('infNFeSupl_qrCode')) then
      cds_ide.FieldByName('infNFeSupl_qrCode').AsString := Nota.NFe.infNFeSupl.qrCode;
    if Assigned(cds_ide.FindField('infNFe_ID')) then
      cds_ide.FieldByName('infNFe_ID').AsString := ADados.Chave;
    if Assigned(cds_ide.FindField('nNF')) then
      cds_ide.FieldByName('nNF').AsString := IntToStr(Ide.nNF);
    if Assigned(cds_ide.FindField('serie')) then
      cds_ide.FieldByName('serie').AsString := IntToStr(Ide.serie);
    if Assigned(cds_ide.FindField('dEmi')) then
      cds_ide.FieldByName('dEmi').AsDateTime := Ide.dEmi;
    if Assigned(cds_ide.FindField('numero')) then
      cds_ide.FieldByName('numero').AsString :=
        Format('NFC-e nº %d Série %d', [Ide.nNF, Ide.serie]);
    if Assigned(cds_ide.FindField('procNFe_nProt')) then
      cds_ide.FieldByName('procNFe_nProt').AsString := ADados.Protocolo;
    if Assigned(cds_ide.FindField('Montado_Protocolo')) then
      cds_ide.FieldByName('Montado_Protocolo').AsString :=
        'Protocolo de autorização ' + ADados.Protocolo;
    if Assigned(cds_ide.FindField('Montado_DhAutorizacao')) then
      cds_ide.FieldByName('Montado_DhAutorizacao').AsString :=
        'Data autorização ' + FormatDateTime('dd/mm/yyyy hh:nn:ss', Now);
    if Assigned(cds_ide.FindField('Montado_Ambiente')) then
    begin
      if Ide.tpAmb = taHomologacao then
        cds_ide.FieldByName('Montado_Ambiente').AsString :=
          'EMITIDA EM AMBIENTE DE HOMOLOGAÇÃO – SEM VALOR FISCAL'
      else
        cds_ide.FieldByName('Montado_Ambiente').AsString := '';
    end;
    if Assigned(cds_ide.FindField('pag_vTroco')) then
      cds_ide.FieldByName('pag_vTroco').AsFloat := AVenda.Troco;
    if Assigned(cds_ide.FindField('dadosconsumidor')) then
    begin
      if Trim(Dest.xNome) = '' then
        cds_ide.FieldByName('dadosconsumidor').AsString := 'CONSUMIDOR NÃO IDENTIFICADO'
      else
        cds_ide.FieldByName('dadosconsumidor').AsString :=
          Format('CONSUMIDOR - %s %s', [Dest.CNPJCPF, Dest.xNome]);
    end;
    if Assigned(cds_ide.FindField('Dest_CNPJCPF')) then
      cds_ide.FieldByName('Dest_CNPJCPF').AsString := Dest.CNPJCPF;
    if Assigned(cds_ide.FindField('Dest_xNome')) then
      cds_ide.FieldByName('Dest_xNome').AsString := Dest.xNome;
    if Assigned(cds_ide.FindField('infAdic_infCpl')) then
      cds_ide.FieldByName('infAdic_infCpl').AsString := Trim(AVenda.Obs);
    if Assigned(cds_ide.FindField('InfContribuinte')) then
      cds_ide.FieldByName('InfContribuinte').AsString :=
        Format('Cx: %d Op: %s', [AContexto.Parametros.NumCx, AContexto.Operador.Nome]);
    cds_ide.Post;

    TotProd := 0;
    TotDesc := 0;
    TotOutro := 0;
    for I := 0 to Nota.NFe.Det.Count - 1 do
    begin
      Det := Nota.NFe.Det.Items[I];
      cds_det.Append;
      if Assigned(cds_det.FindField('prod_cProd')) then
        cds_det.FieldByName('prod_cProd').AsString := Det.Prod.cProd;
      if Assigned(cds_det.FindField('prod_cEAN')) then
        cds_det.FieldByName('prod_cEAN').AsString := Det.Prod.cEAN;
      if Assigned(cds_det.FindField('prod_xProd')) then
        cds_det.FieldByName('prod_xProd').AsString := Det.Prod.xProd;
      if Assigned(cds_det.FindField('prod_uCom')) then
        cds_det.FieldByName('prod_uCom').AsString := Det.Prod.uCom;
      if Assigned(cds_det.FindField('prod_qCom')) then
        cds_det.FieldByName('prod_qCom').AsFloat := Det.Prod.qCom;
      if Assigned(cds_det.FindField('prod_vUnCom')) then
        cds_det.FieldByName('prod_vUnCom').AsFloat := Det.Prod.vUnCom;
      if Assigned(cds_det.FindField('prod_vProd')) then
        cds_det.FieldByName('prod_vProd').AsFloat := Det.Prod.vProd;
      if Assigned(cds_det.FindField('vDesc')) then
        cds_det.FieldByName('vDesc').AsFloat := Det.Prod.vDesc;
      if Assigned(cds_det.FindField('vOutro')) then
        cds_det.FieldByName('vOutro').AsFloat := Det.Prod.vOutro;
      if Assigned(cds_det.FindField('prod_nItem')) then
        cds_det.FieldByName('prod_nItem').AsInteger := Det.Prod.nItem;
      if Assigned(cds_det.FindField('prod_item')) then
        cds_det.FieldByName('prod_item').AsString := IntToStr(Det.Prod.nItem);
      cds_det.Post;
      TotProd := TotProd + Det.Prod.vProd;
      TotDesc := TotDesc + Det.Prod.vDesc;
      TotOutro := TotOutro + Det.Prod.vOutro;
    end;

    for I := 0 to Nota.NFe.pag.Count - 1 do
    begin
      Pag := Nota.NFe.pag.Items[I];
      cds_pag.Append;
      if Assigned(cds_pag.FindField('tPag')) then
        cds_pag.FieldByName('tPag').AsString := FormaPagamentoToStr(Pag.tPag);
      if Assigned(cds_pag.FindField('vPag')) then
        cds_pag.FieldByName('vPag').AsFloat := Pag.vPag;
      cds_pag.Post;
    end;

    TotNota := Nota.NFe.Total.ICMSTot.vNF;
    cds_total.Append;
    if Assigned(cds_total.FindField('vProd')) then
      cds_total.FieldByName('vProd').AsFloat := TotProd;
    if Assigned(cds_total.FindField('vDesc')) then
      cds_total.FieldByName('vDesc').AsFloat := TotDesc;
    if Assigned(cds_total.FindField('vOutro')) then
      cds_total.FieldByName('vOutro').AsFloat := TotOutro;
    if Assigned(cds_total.FindField('vNF')) then
      cds_total.FieldByName('vNF').AsFloat := TotNota;
    cds_total.Post;

    GerarQrCode(Nota.NFe.infNFeSupl.qrCode);
    if Trim(Nota.NFe.infNFeSupl.qrCode) = '' then
      GerarQrCode(ADados.QRCode);
    CopiarQrParaReports;
  finally
    NFe.Free;
  end;
end;

end.
"""

def main():
    raiz = dfmparse.parse(open(DFM, encoding='latin-1').read())
    campos = []
    decls(raiz, campos)
    # só campos de 1º nível do form + fields dos CDS (já vêm no walk)
    linhas = []
    vistos = set()
    for nome, cls in campos:
        if nome in vistos or nome == 'FrmDanfe':
            continue
        vistos.add(nome)
        linhas.append(f'    {nome}: {cls};')
    # ppImage usados via FindComponent — ok
    body = CAB + '\n'.join(linhas) + '\n' + ROD
    # UTF-8 BOM
    open(OUT, 'w', encoding='utf-8-sig', newline='\n').write(body)
    print('gravou', OUT, 'decls', len(linhas))

if __name__ == '__main__':
    main()
