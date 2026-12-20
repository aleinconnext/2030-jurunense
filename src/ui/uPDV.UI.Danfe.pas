unit uPDV.UI.Danfe;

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
    ImagemQrCode: TImage;
    cds_pag: TClientDataSet;
    cds_pagvPag: TFloatField;
    cds_pagtPag: TStringField;
    cds_det: TClientDataSet;
    cds_detprod_cProd: TLargeintField;
    cds_detprod_cEAN: TStringField;
    cds_detprod_xProd: TStringField;
    cds_detprod_NCM: TLargeintField;
    cds_detprod_CEST: TStringField;
    cds_detprod_indEscala: TStringField;
    cds_detprod_CFOP: TIntegerField;
    cds_detprod_uCom: TStringField;
    cds_detprod_qCom: TFloatField;
    cds_detprod_vUnCom: TFloatField;
    cds_detprod_vProd: TFloatField;
    cds_detprod_cEANTrib: TStringField;
    cds_detprod_uTrib: TStringField;
    cds_detprod_qTrib: TFloatField;
    cds_detprod_vUnTrib: TFloatField;
    cds_detprod_item: TStringField;
    cds_detprod_nItem: TIntegerField;
    cds_detvOutro: TFloatField;
    cds_detvDesc: TFloatField;
    cds_detVALOR_LEI_12741: TFloatField;
    cds_ide: TClientDataSet;
    cds_ideemit_CNPJ: TStringField;
    cds_ideemit_xNome: TStringField;
    cds_ideemit_xFant: TStringField;
    cds_ideemit_xLgr: TStringField;
    cds_ideemit_nro: TStringField;
    cds_ideemit_xCpl: TStringField;
    cds_ideemit_xBairro: TStringField;
    cds_ideemit_cMun: TLargeintField;
    cds_ideemit_xMun: TStringField;
    cds_ideemit_UF: TStringField;
    cds_ideemit_CEP: TLargeintField;
    cds_ideemit_cPais: TLargeintField;
    cds_ideemit_xPais: TStringField;
    cds_ideemit_fone: TStringField;
    cds_ideemit_IE: TStringField;
    cds_ideemit_endereco: TStringField;
    cds_ideinfNFeSupl_qrCode: TStringField;
    cds_ideinfNFe_ID: TStringField;
    cds_ideDest_CNPJCPF: TStringField;
    cds_ideDest_xNome: TStringField;
    cds_ideDest_EnderDest_xBairro: TStringField;
    cds_ideDest_EnderDest_cMun: TLargeintField;
    cds_ideDest_EnderDest_xMun: TStringField;
    cds_ideDest_EnderDest_Uf: TStringField;
    cds_ideDest_EnderDest_cPais: TLargeintField;
    cds_ideDest_EnderDest_xPais: TStringField;
    cds_ideDest_EnderDest_xCpl: TStringField;
    cds_ideDest_Email: TStringField;
    cds_ideDest_EnderDest_xLgr: TStringField;
    cds_ideDest_EnderDest_nro: TStringField;
    cds_idedadosconsumidor: TStringField;
    cds_ideDest_EnderDest_CEP: TLargeintField;
    cds_idenumero: TStringField;
    cds_ideprocNFe_nProt: TStringField;
    cds_ideprocNFe_dhRecbto: TDateTimeField;
    cds_ideMontado_Protocolo: TStringField;
    cds_ideMontado_DhAutorizacao: TStringField;
    cds_ideMontado_Ambiente: TStringField;
    cds_ideMontado_Emissao: TStringField;
    cds_ideinfAdic_infCpl: TStringField;
    cds_idepag_vTroco: TFloatField;
    cds_ideinfNFeSupl_urlChave: TStringField;
    cds_idenNF: TLargeintField;
    cds_ideserie: TStringField;
    cds_idedEmi: TDateTimeField;
    cds_ideInfContribuinte: TMemoField;
    ds_ide: TDataSource;
    ds_pag: TDataSource;
    ds_det: TDataSource;
    ppl_pag: TppDBPipeline;
    ppl_pagppField1: TppField;
    ppl_pagppField2: TppField;
    ppDanfe_NFCe_Bobina: TppReport;
    ppTitleBand10: TppTitleBand;
    ppMemoBobinaTitulo: TppMemo;
    imgLogoEmpresa_Bobina: TppImage;
    ppRegionLegendaProdutoBobina: TppRegion;
    ppLine36: TppLine;
    ppLine30: TppLine;
    ppMemo14: TppMemo;
    ppmEndereco: TppDBMemo;
    ppRegionContingenciaBobina: TppRegion;
    ppLabel3: TppLabel;
    ppLabel4: TppLabel;
    ppMemoFantasiaBobina: TppDBMemo;
    ppMemoEmitenteEnderecoBobina: TppDBMemo;
    ppMemoEmitenteTelefone_Bobina: TppDBMemo;
    ppMemoEmitenteTelefoneTitulo_Bobina: TppMemo;
    ppMemo13: TppMemo;
    ppDBMemo18: TppDBMemo;
    pphBandaCabecalho: TppHeaderBand;
    ppDetalhes_Item_Bobina: TppDetailBand;
    ppMemoDescricao: TppDBMemo;
    ppRegionQuantidadeBobina: TppRegion;
    ppMemo1: TppMemo;
    ppDBText4: TppDBText;
    ppDBText5: TppDBText;
    ppDBText6: TppDBText;
    ppDBText7: TppDBText;
    ppRegionDescontoAcrescimoBobina: TppRegion;
    ppLabel32: TppLabel;
    ppDBText36: TppDBText;
    ppDBText37: TppDBText;
    ppRegion_vOutro_Bobina: TppRegion;
    ppLabel30: TppLabel;
    ppDBText34: TppDBText;
    ppDBText35: TppDBText;
    ppSummaryBand6: TppSummaryBand;
    ppRegionAreaQrCodeConsumidorBobina: TppRegion;
    ppLine23: TppLine;
    ppMemo_Cabecalho_Bobina_3: TppMemo;
    ppmBobinaConsumidor: TppDBMemo;
    ppmBobinaNumero: TppDBMemo;
    ppmBobinaPenderAutorizacao: TppMemo;
    ppmBobinaProtocolo: TppDBMemo;
    ppmBobinaDataRecibo: TppDBMemo;
    ppmBobinaDtHAutorizacao: TppDBMemo;
    ppmBobinaAmbiente: TppDBMemo;
    ppImageQrCode_Bobina: TppImage;
    ppMemo_NFCe_protNFe_xMsg_Bobina: TppDBMemo;
    ppSubReport_Divisao_IV: TppSubReport;
    ppChildReport11: TppChildReport;
    ppTitleBand2: TppTitleBand;
    ppLabel31: TppLabel;
    ppLabel6: TppLabel;
    ppLine77: TppLine;
    ppHeaderBand1: TppHeaderBand;
    ppLine82: TppLine;
    ppDetailBand19: TppDetailBand;
    ppDBText9: TppDBText;
    ppDBText10: TppDBText;
    ppSummaryBand1: TppSummaryBand;
    ppLine4: TppLine;
    ppDesignLayers6: TppDesignLayers;
    ppDesignLayer6: TppDesignLayer;
    ppLine22: TppLine;
    ppLabel34: TppLabel;
    ppDBCalc1: TppDBCalc;
    ppRegionTrocoBobina: TppRegion;
    ppLabel38: TppLabel;
    ppDBText13: TppDBText;
    ppRegionVlrTotalItensBobina: TppRegion;
    pplLabelVlrTotalBobina: TppLabel;
    ppDBText8: TppDBText;
    ppRegionDescontoBobina: TppRegion;
    ppLabel48: TppLabel;
    ppDBText11: TppDBText;
    ppRegionFreteBobina: TppRegion;
    ppDBText41: TppDBText;
    ppLabel29: TppLabel;
    ppRegionAcrescimoBobina: TppRegion;
    ppLabel26: TppLabel;
    ppDBText33: TppDBText;
    ppRegionVlrPagarBobina: TppRegion;
    ppLabel25: TppLabel;
    ppDBText12: TppDBText;
    ppRegionTributosBobina: TppRegion;
    ppLine1: TppLine;
    ppmBobinaTribTotaisRed: TppMemo;
    ppRegionInfAdic_InfCplBobina: TppRegion;
    ppLine2: TppLine;
    ppmInfAdic_InfCpl: TppDBMemo;
    ppRegion2044Bobina: TppRegion;
    ppLine3: TppLine;
    ppMemo8: TppMemo;
    ppRegionSiteBobina: TppRegion;
    ppInfoConsulta: TppLabel;
    ppSiteNFCERed: TppDBMemo;
    ppDBMemo2: TppDBMemo;
    ppDesignLayers11: TppDesignLayers;
    ppDesignLayer11: TppDesignLayer;
    ppParameterList22: TppParameterList;
    ppl_det: TppDBPipeline;
    ppl_detppField1: TppField;
    ppl_detppField2: TppField;
    ppl_detppField3: TppField;
    ppl_detppField4: TppField;
    ppl_detppField5: TppField;
    ppl_detppField6: TppField;
    ppl_detppField7: TppField;
    ppl_detppField8: TppField;
    ppl_detppField9: TppField;
    ppl_detppField10: TppField;
    ppl_detppField11: TppField;
    ppl_detppField12: TppField;
    ppl_detppField13: TppField;
    ppl_detppField14: TppField;
    ppl_detppField15: TppField;
    ppl_detppField16: TppField;
    ppl_detppField17: TppField;
    ppl_detppField18: TppField;
    ppl_detppField19: TppField;
    ppl_detppField20: TppField;
    ppl_ide: TppDBPipeline;
    ppl_ideppField1: TppField;
    ppl_ideppField2: TppField;
    ppl_ideppField3: TppField;
    ppl_ideppField4: TppField;
    ppl_ideppField5: TppField;
    ppl_ideppField6: TppField;
    ppl_ideppField7: TppField;
    ppl_ideppField8: TppField;
    ppl_ideppField9: TppField;
    ppl_ideppField10: TppField;
    ppl_ideppField11: TppField;
    ppl_ideppField12: TppField;
    ppl_ideppField13: TppField;
    ppl_ideppField14: TppField;
    ppl_ideppField15: TppField;
    ppl_ideppField16: TppField;
    ppl_ideppField17: TppField;
    ppl_ideppField18: TppField;
    ppl_ideppField19: TppField;
    ppl_ideppField20: TppField;
    ppl_ideppField21: TppField;
    ppl_ideppField22: TppField;
    ppl_ideppField23: TppField;
    ppl_ideppField24: TppField;
    ppl_ideppField25: TppField;
    ppl_ideppField26: TppField;
    ppl_ideppField27: TppField;
    ppl_ideppField28: TppField;
    ppl_ideppField29: TppField;
    ppl_ideppField30: TppField;
    ppl_ideppField31: TppField;
    ppl_ideppField32: TppField;
    ppl_ideppField33: TppField;
    ppl_ideppField34: TppField;
    ppl_ideppField35: TppField;
    ppl_ideppField36: TppField;
    ppl_ideppField37: TppField;
    ppl_ideppField38: TppField;
    ppl_ideppField39: TppField;
    ppl_ideppField40: TppField;
    ppl_ideppField41: TppField;
    ppl_ideppField42: TppField;
    ppl_ideppField43: TppField;
    ppl_ideppField44: TppField;
    ppl_ideppField45: TppField;
    ppl_ideppField46: TppField;
    cds_total: TClientDataSet;
    cds_totalvProd: TFloatField;
    cds_totalvNF: TFloatField;
    cds_totalvBC: TFloatField;
    cds_totalvICMS: TFloatField;
    cds_totalvICMSDeson: TFloatField;
    cds_totalvFCP: TFloatField;
    cds_totalvST: TFloatField;
    cds_totalvFCPST: TFloatField;
    cds_totalvFCPSTRet: TFloatField;
    cds_totalvFrete: TFloatField;
    cds_totalvSeg: TFloatField;
    cds_totalvDesc: TFloatField;
    cds_totalvII: TFloatField;
    cds_totalvIPI: TFloatField;
    cds_totalvIPIDevol: TFloatField;
    cds_totalvPIS: TFloatField;
    cds_totalvCOFINS: TFloatField;
    cds_totalvOutro: TFloatField;
    ds_total: TDataSource;
    pipeline_total: TppDBPipeline;
    pipeline_totalppField1: TppField;
    pipeline_totalppField2: TppField;
    pipeline_totalppField3: TppField;
    pipeline_totalppField4: TppField;
    pipeline_totalppField5: TppField;
    pipeline_totalppField6: TppField;
    pipeline_totalppField7: TppField;
    pipeline_totalppField8: TppField;
    pipeline_totalppField9: TppField;
    pipeline_totalppField10: TppField;
    pipeline_totalppField11: TppField;
    pipeline_totalppField12: TppField;
    pipeline_totalppField13: TppField;
    pipeline_totalppField14: TppField;
    pipeline_totalppField15: TppField;
    pipeline_totalppField16: TppField;
    pipeline_totalppField17: TppField;
    pipeline_totalppField18: TppField;
    ppDanfe_NFCe_A4: TppReport;
    ppTitleBand1: TppTitleBand;
    ppMemoBobinaTitulo_A4: TppMemo;
    ppRegionLegendaProduto_A4: TppRegion;
    ppLine5: TppLine;
    ppLine6: TppLine;
    ppLabel1: TppLabel;
    ppRegionContingenciaBobinaA4: TppRegion;
    ppLabel2: TppLabel;
    ppLabel5: TppLabel;
    ppRegionEmitente_A4: TppRegion;
    imgLogoEmpresa_A4: TppImage;
    ppDBMemo1: TppDBMemo;
    ppDBMemo3: TppDBMemo;
    ppDBMemo4: TppDBMemo;
    ppDBMemo5: TppDBMemo;
    ppMemoEmitenteTelefoneTitulo_A4: TppMemo;
    ppMemoEmitenteTelefone_A4: TppDBMemo;
    ppHeaderBand2: TppHeaderBand;
    ppDetalhes_Item_A4: TppDetailBand;
    ppMemoDescricao_A4: TppDBMemo;
    ppRegion_QuantidadeBobina_A4: TppRegion;
    ppMemo3: TppMemo;
    ppDBText1: TppDBText;
    ppDBText2: TppDBText;
    ppDBText3: TppDBText;
    ppDBText14: TppDBText;
    ppRegion_vDescA4: TppRegion;
    ppLabel33: TppLabel;
    ppDBText15: TppDBText;
    ppDBText40: TppDBText;
    ppRegion_vOutro_A4: TppRegion;
    ppLabel35: TppLabel;
    ppDBText38: TppDBText;
    ppDBText39: TppDBText;
    ppSummaryBand2: TppSummaryBand;
    ppRegion5: TppRegion;
    ppLine7: TppLine;
    ppMemo4: TppMemo;
    ppDBMemo7: TppDBMemo;
    ppDBMemo8: TppDBMemo;
    ppmBobinaPenderAutorizacao_A4: TppMemo;
    ppmBobinaProtocolo_A4: TppDBMemo;
    ppmBobinaDataRecibo_A4: TppDBMemo;
    ppmBobinaDtHAutorizacao_A4: TppDBMemo;
    ppmBobinaAmbiente_A4: TppDBMemo;
    ppImageQrCode_A4: TppImage;
    ppMemo_NFCe_protNFe_xMsg_A4: TppDBMemo;
    ppSubReport1: TppSubReport;
    ppChildReport1: TppChildReport;
    ppTitleBand3: TppTitleBand;
    ppLabel7: TppLabel;
    ppLabel8: TppLabel;
    ppLine8: TppLine;
    ppHeaderBand3: TppHeaderBand;
    ppLine9: TppLine;
    ppDetailBand2: TppDetailBand;
    ppDBText16: TppDBText;
    ppDBText17: TppDBText;
    ppSummaryBand3: TppSummaryBand;
    ppLine10: TppLine;
    ppDesignLayers1: TppDesignLayers;
    ppDesignLayer1: TppDesignLayer;
    ppLine11: TppLine;
    ppLabel9: TppLabel;
    ppDBCalc2: TppDBCalc;
    ppRegionTroco_A4: TppRegion;
    ppLabel10: TppLabel;
    ppDBText18: TppDBText;
    ppRegion7: TppRegion;
    ppLabel11: TppLabel;
    ppDBText19: TppDBText;
    ppRegionDesconto_A4: TppRegion;
    ppLabel12: TppLabel;
    ppDBText20: TppDBText;
    ppRegionFrete_A4: TppRegion;
    ppLabel13: TppLabel;
    ppLabel14: TppLabel;
    ppRegionAcrescimo_A4: TppRegion;
    ppLabel15: TppLabel;
    ppLabel16: TppLabel;
    ppRegionVlrPagar_A4: TppRegion;
    ppLabel17: TppLabel;
    ppDBText21: TppDBText;
    ppRegionTributosBobina_A4: TppRegion;
    ppLine12: TppLine;
    ppMemo6: TppMemo;
    ppRegionInfAdic_InfCplBobina_A4: TppRegion;
    ppLine13: TppLine;
    ppDBMemo13: TppDBMemo;
    ppRegion2044Bobina_A4: TppRegion;
    ppLine14: TppLine;
    ppMemo7: TppMemo;
    ppRegionSiteBobina_A4: TppRegion;
    ppLabel18: TppLabel;
    ppDBMemo14: TppDBMemo;
    ppDBMemo15: TppDBMemo;
    ppDesignLayers2: TppDesignLayers;
    ppDesignLayer2: TppDesignLayer;
    ppParameterList1: TppParameterList;
    ppDanfe_NFCe_Cancelamento_Bobina: TppReport;
    ppTitleBand4: TppTitleBand;
    ppRegionLegendaProduto_NFCe_Cancelamento: TppRegion;
    ppLabel19: TppLabel;
    ppLine15: TppLine;
    ppLine16: TppLine;
    ppRegionEmitente_NFCe_Cancelamento_Bobina: TppRegion;
    imgLogoEmpresa_Bobina_Cancelamento: TppImage;
    ppMemo_NFCe_Cancelamento_Emitente_Endereco_Bobina: TppDBMemo;
    ppMemo_NFCe_Cancelamento_Emitente_xFant_Bobina: TppDBMemo;
    ppMemo_NFCe_Cancelamento_Emitente_CNPJ_Bobina: TppDBMemo;
    ppMemo_NFCe_Cancelamento_Emitente_xNome_Bobina: TppDBMemo;
    ppMemo_NFCe_Cancelamento_EmitenteTelefoneTitulo_Bobina: TppMemo;
    ppMemo_NFCe_Cancelamento_EmitenteTelefone_Bobina: TppDBMemo;
    ppHeaderBand4: TppHeaderBand;
    ppDetalhes_Item_NFCe_Bobina: TppDetailBand;
    ppDBMemo12: TppDBMemo;
    ppRegion4: TppRegion;
    ppMemo5: TppMemo;
    ppDBText22: TppDBText;
    ppDBText23: TppDBText;
    ppDBText24: TppDBText;
    ppDBText25: TppDBText;
    ppRegion6: TppRegion;
    ppDBText26: TppDBText;
    ppSummaryBand4: TppSummaryBand;
    ppDBText27: TppDBText;
    ppLabel20: TppLabel;
    ppLabel21: TppLabel;
    ppLabel22: TppLabel;
    ppDBText28: TppDBText;
    ppDBText30: TppDBText;
    ppLabel23: TppLabel;
    ppLine46: TppLine;
    ppDBText31: TppDBText;
    ppLabel24: TppLabel;
    ppLabel27: TppLabel;
    ppDBText29: TppDBText;
    ppDBText32: TppDBText;
    ppLabel28: TppLabel;
    ppMemo2: TppMemo;
    ppDesignLayers4: TppDesignLayers;
    ppDesignLayer4: TppDesignLayer;
    ppParameterList2: TppParameterList;
    cds_infEvento: TClientDataSet;
    cds_infEventodhRegEvento: TDateTimeField;
    cds_infEventonProt: TStringField;
    cds_infEventoNUMCUPOM: TLargeintField;
    cds_infEventoNUMEROSERIE: TStringField;
    cds_infEventoQRCODE: TStringField;
    cds_infEventoCHAVEACESSO: TStringField;
    ds_infEvento: TDataSource;
    ppl_infEvento: TppDBPipeline;
    ppl_infEventoppField1: TppField;
    ppl_infEventoppField2: TppField;
    ppl_infEventoppField3: TppField;
    ppl_infEventoppField4: TppField;
    ppl_infEventoppField5: TppField;
    ppl_infEventoppField6: TppField;
    ppl_infEventoppField7: TppField;
    cds_protNFe: TClientDataSet;
    cds_protNFexMsg: TStringField;
    cds_protNFecMsg: TLargeintField;
    ds_protNFe: TDataSource;
    ppl_protNFe: TppDBPipeline;
    ppl_protNFeppField1: TppField;
    ppl_protNFeppField2: TppField;
    cds_dest: TClientDataSet;
    cds_destCNPJCPF: TStringField;
    cds_destxNome: TStringField;
    cds_destxBairro: TStringField;
    cds_destxMun: TStringField;
    cds_destUf: TStringField;
    cds_destxCpl: TStringField;
    cds_destxLgr: TStringField;
    cds_destnro: TStringField;
    cds_destmontagem_endereco: TStringField;
    ds_dest: TDataSource;
    ppl_dest: TppDBPipeline;
    ppl_destppField1: TppField;
    ppl_destppField2: TppField;
    ppl_destppField3: TppField;
    ppl_destppField4: TppField;
    ppl_destppField5: TppField;
    ppl_destppField6: TppField;
    ppl_destppField7: TppField;
    ppl_destppField8: TppField;
    ppl_destppField9: TppField;
  private
    procedure LimparDatasets;
    procedure GerarQrCode(const ATexto: string);
    procedure CopiarQrParaReports;
    procedure PreencherDoXml(const AXmlPath: string; const AContexto: TContextoPDV;
      const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
    procedure PreencherSimulado(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
      ANumNota: Integer);
    procedure PrepararBobinaParaTermica(const AVenda: TVendaBalcao);
    procedure AjustarImagensBobina;
    procedure ImprimirReport(AReport: TppReport; const AImpressora: string = '');
  public
    class procedure ImprimirBobina(AConfig: TPDVConfig; const AContexto: TContextoPDV;
      const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
    class procedure ImprimirA4(AConfig: TPDVConfig; const AContexto: TContextoPDV;
      const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
    class procedure ImprimirCancelamento(AConfig: TPDVConfig; const AContexto: TContextoPDV;
      const AXmlVenda, AXmlCancelamento: string);
    { Simula DANFE bobina sem SEFAZ (homologação visual na impressora térmica). }
    class procedure ImprimirSimuladoBobina(AConfig: TPDVConfig; const AContexto: TContextoPDV;
      const AVenda: TVendaBalcao; ANumNota: Integer; const AImpressora: string = '');
  end;

implementation

{$R *.dfm}

uses
  ACBrBase, ACBrNFe, ACBrNFeNotasFiscais, ACBrNFe.Classes, ACBrDFe.Conversao,
  pcnConversaoNFe, ACBrDelphiZXingQRCode, ppTypes;

function SoDigitos(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    if CharInSet(C, ['0'..'9']) then
      Result := Result + C;
end;

procedure BitmapDoQr(ABmp: TBitmap; const ATexto: string; AEscala: Integer = 2);
var
  QR: TDelphiZXingQRCode;
  R, C, X, Y: Integer;
  Mono: TBitmap;
begin
  QR := TDelphiZXingQRCode.Create;
  try
    { Encoding/QuietZone antes de Data: senão Clear zera o conteúdo e o QR sai vazio. }
    QR.Encoding := qrUTF8BOM;
    QR.QuietZone := 2;
    QR.Data := ATexto;
    QR.Update;
    ABmp.PixelFormat := pf24bit;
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
    { 1 bit: térmicas (Tanca/EPSON) pintam blocos pretos com bitmap colorido/vazio. }
    Mono := TBitmap.Create;
    try
      Mono.Assign(ABmp);
      Mono.PixelFormat := pf1bit;
      ABmp.Assign(Mono);
    finally
      Mono.Free;
    end;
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
    F.PrepararBobinaParaTermica(AVenda);
    F.ImprimirReport(F.ppDanfe_NFCe_Bobina);
  finally
    F.Free;
  end;
end;

class procedure TFrmDanfe.ImprimirSimuladoBobina(AConfig: TPDVConfig; const AContexto: TContextoPDV;
  const AVenda: TVendaBalcao; ANumNota: Integer; const AImpressora: string);
var
  F: TFrmDanfe;
begin
  F := TFrmDanfe.Create(nil);
  try
    F.PreencherSimulado(AContexto, AVenda, ANumNota);
    F.PrepararBobinaParaTermica(AVenda);
    F.ImprimirReport(F.ppDanfe_NFCe_Bobina, AImpressora);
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
    if AImg = nil then
      Exit;
    if (ImagemQrCode.Picture.Graphic <> nil) then
    begin
      AImg.Picture.Assign(ImagemQrCode.Picture);
      AImg.Visible := True;
      AImg.MaintainAspectRatio := True;
      AImg.Stretch := True;
      AImg.Transparent := True;
    end
    else
    begin
      AImg.Picture.Assign(nil);
      AImg.Visible := False;
    end;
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

procedure TFrmDanfe.AjustarImagensBobina;
  procedure AjustarLogo(AImg: TppImage);
  begin
    if AImg = nil then
      Exit;
    { Logo vazio com Stretch na térmica vira retângulo preto. }
    if (AImg.Picture.Graphic = nil) or AImg.Picture.Graphic.Empty then
    begin
      AImg.Picture.Assign(nil);
      AImg.Visible := False;
    end
    else
    begin
      AImg.Visible := True;
      AImg.MaintainAspectRatio := True;
      AImg.Transparent := True;
    end;
  end;
begin
  AjustarLogo(imgLogoEmpresa_Bobina);
end;

procedure TFrmDanfe.PrepararBobinaParaTermica(const AVenda: TVendaBalcao);
  procedure LimparRegiao(AReg: TppRegion);
  begin
    if AReg = nil then
      Exit;
    AReg.Brush.Style := bsClear;
    AReg.Pen.Mode := pmCopy;
    if AReg.Pen.Style = psDot then
      AReg.Pen.Style := psClear;
  end;
var
  I: Integer;
  TemDesc, TemOutro, TemFrete, TemTroco: Boolean;
begin
  AjustarImagensBobina;

  { Contingência fora na emissão normal/simulada — evita faixa preta e desloca o título. }
  if ppRegionContingenciaBobina <> nil then
    ppRegionContingenciaBobina.Visible := False;
  if ppMemoBobinaTitulo <> nil then
    ppMemoBobinaTitulo.ShiftRelativeTo := nil;

  TemDesc := AVenda.VlDesconto > 0;
  TemFrete := AVenda.VlFrete > 0;
  TemOutro := AVenda.VlDespesas > 0;
  TemTroco := False;
  for I := 0 to High(AVenda.Pagamentos) do
    if AVenda.Pagamentos[I].Troco > 0 then
      TemTroco := True;

  if ppRegionDescontoBobina <> nil then
    ppRegionDescontoBobina.Visible := TemDesc;
  if ppRegionFreteBobina <> nil then
    ppRegionFreteBobina.Visible := TemFrete;
  if ppRegionAcrescimoBobina <> nil then
    ppRegionAcrescimoBobina.Visible := TemOutro;
  if ppRegionTrocoBobina <> nil then
    ppRegionTrocoBobina.Visible := TemTroco;
  if ppRegionDescontoAcrescimoBobina <> nil then
    ppRegionDescontoAcrescimoBobina.Visible := False;
  if ppRegion_vOutro_Bobina <> nil then
    ppRegion_vOutro_Bobina.Visible := False;

  LimparRegiao(ppRegionLegendaProdutoBobina);
  LimparRegiao(ppRegionContingenciaBobina);
  LimparRegiao(ppRegionQuantidadeBobina);
  LimparRegiao(ppRegionDescontoAcrescimoBobina);
  LimparRegiao(ppRegion_vOutro_Bobina);
  LimparRegiao(ppRegionTrocoBobina);
  LimparRegiao(ppRegionDescontoBobina);
  LimparRegiao(ppRegionFreteBobina);
  LimparRegiao(ppRegionAcrescimoBobina);
  if FindComponent('ppRegionAreaQrCodeConsumidorBobina') is TppRegion then
    LimparRegiao(TppRegion(FindComponent('ppRegionAreaQrCodeConsumidorBobina')));
  if FindComponent('ppRegionVlrTotalItensBobina') is TppRegion then
    LimparRegiao(TppRegion(FindComponent('ppRegionVlrTotalItensBobina')));
  if FindComponent('ppRegionVlrPagarBobina') is TppRegion then
    LimparRegiao(TppRegion(FindComponent('ppRegionVlrPagarBobina')));
  if FindComponent('ppRegionSiteBobina') is TppRegion then
    LimparRegiao(TppRegion(FindComponent('ppRegionSiteBobina')));

  { Margens em mm (Units do report = utMillimeters). }
  ppDanfe_NFCe_Bobina.PrinterSetup.MarginLeft := 0.5;
  ppDanfe_NFCe_Bobina.PrinterSetup.MarginRight := 0.5;
  ppDanfe_NFCe_Bobina.PrinterSetup.PaperWidth := 72;
end;

procedure TFrmDanfe.ImprimirReport(AReport: TppReport; const AImpressora: string);
begin
  if AReport = nil then
    Exit;
  AReport.ShowPrintDialog := False;
  AReport.DeviceType := dtPrinter;
  if Trim(AImpressora) <> '' then
    AReport.PrinterSetup.PrinterName := AImpressora;
  AReport.Print;
end;

procedure TFrmDanfe.PreencherSimulado(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
  ANumNota: Integer);
var
  I: Integer;
  Endereco: string;
  TotProd, TotDesc, TotOutro, VlTroco: Currency;
  Item: TItemVenda;
  Pg: TPagamentoVenda;
  QrFake: string;
begin
  LimparDatasets;
  Endereco := Format('%s, %s, %s-%s',
    [AContexto.Parametros.Endereco, AContexto.Parametros.Numero,
     AContexto.Parametros.Cidade, AContexto.Parametros.Estado]);
  TotProd := 0;
  TotDesc := AVenda.VlDesconto;
  TotOutro := AVenda.VlFrete + AVenda.VlDespesas;
  VlTroco := 0;
  for I := 0 to High(AVenda.Pagamentos) do
    VlTroco := VlTroco + AVenda.Pagamentos[I].Troco;

  cds_ide.Append;
  if Assigned(cds_ide.FindField('emit_CNPJ')) then
    cds_ide.FieldByName('emit_CNPJ').AsString := SoDigitos(AContexto.Parametros.CpfCnpj);
  if Assigned(cds_ide.FindField('emit_xNome')) then
    cds_ide.FieldByName('emit_xNome').AsString := AContexto.Parametros.Empresa;
  if Assigned(cds_ide.FindField('emit_xFant')) then
    cds_ide.FieldByName('emit_xFant').AsString := AContexto.Parametros.Empresa;
  if Assigned(cds_ide.FindField('emit_endereco')) then
    cds_ide.FieldByName('emit_endereco').AsString := Endereco;
  if Assigned(cds_ide.FindField('emit_fone')) then
    cds_ide.FieldByName('emit_fone').AsString := SoDigitos(AContexto.Parametros.Telefone);
  if Assigned(cds_ide.FindField('emit_IE')) then
    cds_ide.FieldByName('emit_IE').AsString := SoDigitos(AContexto.Parametros.IE);
  if Assigned(cds_ide.FindField('nNF')) then
    cds_ide.FieldByName('nNF').AsString := IntToStr(ANumNota);
  if Assigned(cds_ide.FindField('serie')) then
    cds_ide.FieldByName('serie').AsString := IntToStr(AContexto.Parametros.NumCxFiscal);
  if Assigned(cds_ide.FindField('dEmi')) then
    cds_ide.FieldByName('dEmi').AsDateTime := Now;
  if Assigned(cds_ide.FindField('numero')) then
    cds_ide.FieldByName('numero').AsString :=
      Format('NFC-e nº %d Série %d (SIMULADO)', [ANumNota, AContexto.Parametros.NumCxFiscal]);
  if Assigned(cds_ide.FindField('Montado_Ambiente')) then
    cds_ide.FieldByName('Montado_Ambiente').AsString :=
      'SIMULAÇÃO DE DANFE — SEM VALOR FISCAL / SEM TRANSMISSÃO SEFAZ';
  if Assigned(cds_ide.FindField('Montado_Protocolo')) then
    cds_ide.FieldByName('Montado_Protocolo').AsString := 'Protocolo simulado (homologação PDV)';
  if Assigned(cds_ide.FindField('Montado_DhAutorizacao')) then
    cds_ide.FieldByName('Montado_DhAutorizacao').AsString :=
      'Data ' + FormatDateTime('dd/mm/yyyy hh:nn:ss', Now);
  if Assigned(cds_ide.FindField('pag_vTroco')) then
    cds_ide.FieldByName('pag_vTroco').AsFloat := VlTroco;
  if Assigned(cds_ide.FindField('dadosconsumidor')) then
  begin
    if AVenda.Consumidor.Informado then
      cds_ide.FieldByName('dadosconsumidor').AsString :=
        Format('CONSUMIDOR - %s %s', [AVenda.Consumidor.CgcEnt, AVenda.Consumidor.Cliente])
    else
      cds_ide.FieldByName('dadosconsumidor').AsString := 'CONSUMIDOR NÃO IDENTIFICADO';
  end;
  if Assigned(cds_ide.FindField('InfContribuinte')) then
    cds_ide.FieldByName('InfContribuinte').AsString :=
      Format('Cx: %d Op: %s', [AContexto.Parametros.NumCx, AContexto.Operador.Nome]);
  if Assigned(cds_ide.FindField('infAdic_infCpl')) then
    cds_ide.FieldByName('infAdic_infCpl').AsString := Trim(AVenda.Obs);
  cds_ide.Post;

  for I := 0 to High(AVenda.Itens) do
  begin
    Item := AVenda.Itens[I];
    cds_det.Append;
    if Assigned(cds_det.FindField('prod_cProd')) then
      cds_det.FieldByName('prod_cProd').AsString := IntToStr(Item.Produto.CodProd);
    if Assigned(cds_det.FindField('prod_cEAN')) then
      cds_det.FieldByName('prod_cEAN').AsString := Item.Produto.CodBarra;
    if Assigned(cds_det.FindField('prod_xProd')) then
      cds_det.FieldByName('prod_xProd').AsString := Item.Produto.Descricao;
    if Assigned(cds_det.FindField('prod_uCom')) then
      cds_det.FieldByName('prod_uCom').AsString := Item.Produto.Embalagem;
    if Assigned(cds_det.FindField('prod_qCom')) then
      cds_det.FieldByName('prod_qCom').AsFloat := Item.Qtde;
    if Assigned(cds_det.FindField('prod_vUnCom')) then
      cds_det.FieldByName('prod_vUnCom').AsFloat := Item.Produto.PVenda;
    if Assigned(cds_det.FindField('prod_vProd')) then
      cds_det.FieldByName('prod_vProd').AsFloat := Item.Total;
    if Assigned(cds_det.FindField('prod_nItem')) then
      cds_det.FieldByName('prod_nItem').AsInteger := I + 1;
    if Assigned(cds_det.FindField('prod_item')) then
      cds_det.FieldByName('prod_item').AsString := IntToStr(I + 1);
    cds_det.Post;
    TotProd := TotProd + Item.Total;
  end;

  for I := 0 to High(AVenda.Pagamentos) do
  begin
    Pg := AVenda.Pagamentos[I];
    cds_pag.Append;
    if Assigned(cds_pag.FindField('tPag')) then
      cds_pag.FieldByName('tPag').AsString := Pg.Descricao;
    if Assigned(cds_pag.FindField('vPag')) then
      cds_pag.FieldByName('vPag').AsFloat := Pg.ValorEntregue;
    cds_pag.Post;
  end;

  cds_total.Append;
  if Assigned(cds_total.FindField('vProd')) then
    cds_total.FieldByName('vProd').AsFloat := TotProd;
  if Assigned(cds_total.FindField('vDesc')) then
    cds_total.FieldByName('vDesc').AsFloat := TotDesc;
  if Assigned(cds_total.FindField('vOutro')) then
    cds_total.FieldByName('vOutro').AsFloat := TotOutro;
  if Assigned(cds_total.FindField('vNF')) then
    cds_total.FieldByName('vNF').AsFloat := AVenda.Total;
  cds_total.Post;

  QrFake := Format('SIMULADO|NFCe|%d|%s|%s',
    [ANumNota, AContexto.Parametros.CodFilial, FormatFloat('0.00', AVenda.Total)]);
  GerarQrCode(QrFake);
  CopiarQrParaReports;
end;

procedure TFrmDanfe.PreencherDoXml(const AXmlPath: string; const AContexto: TContextoPDV;
  const AVenda: TVendaBalcao; const ADados: TResultadoNFCe);
var
  NFeComp: TACBrNFe;
  Nota: NotaFiscal;
  ItemDet: TDetCollectionItem;
  ItemPag: TpagCollectionItem;
  I: Integer;
  Endereco: string;
  TotProd, TotDesc, TotOutro, TotNota, VlTroco: Currency;
begin
  LimparDatasets;
  VlTroco := 0;
  for I := 0 to High(AVenda.Pagamentos) do
    VlTroco := VlTroco + AVenda.Pagamentos[I].Troco;

  NFeComp := TACBrNFe.Create(nil);
  try
    NFeComp.NotasFiscais.Clear;
    NFeComp.NotasFiscais.LoadFromFile(AXmlPath, False);
    if NFeComp.NotasFiscais.Count = 0 then
      raise Exception.Create('Não foi possível ler o XML da NFC-e.');
    Nota := NFeComp.NotasFiscais.Items[0];

    with Nota.NFe do
    begin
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
        cds_ide.FieldByName('infNFeSupl_qrCode').AsString := infNFeSupl.qrCode;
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
        cds_ide.FieldByName('pag_vTroco').AsFloat := VlTroco;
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
      for I := 0 to Det.Count - 1 do
      begin
        ItemDet := Det.Items[I];
        cds_det.Append;
        if Assigned(cds_det.FindField('prod_cProd')) then
          cds_det.FieldByName('prod_cProd').AsString := ItemDet.Prod.cProd;
        if Assigned(cds_det.FindField('prod_cEAN')) then
          cds_det.FieldByName('prod_cEAN').AsString := ItemDet.Prod.cEAN;
        if Assigned(cds_det.FindField('prod_xProd')) then
          cds_det.FieldByName('prod_xProd').AsString := ItemDet.Prod.xProd;
        if Assigned(cds_det.FindField('prod_uCom')) then
          cds_det.FieldByName('prod_uCom').AsString := ItemDet.Prod.uCom;
        if Assigned(cds_det.FindField('prod_qCom')) then
          cds_det.FieldByName('prod_qCom').AsFloat := ItemDet.Prod.qCom;
        if Assigned(cds_det.FindField('prod_vUnCom')) then
          cds_det.FieldByName('prod_vUnCom').AsFloat := ItemDet.Prod.vUnCom;
        if Assigned(cds_det.FindField('prod_vProd')) then
          cds_det.FieldByName('prod_vProd').AsFloat := ItemDet.Prod.vProd;
        if Assigned(cds_det.FindField('vDesc')) then
          cds_det.FieldByName('vDesc').AsFloat := ItemDet.Prod.vDesc;
        if Assigned(cds_det.FindField('vOutro')) then
          cds_det.FieldByName('vOutro').AsFloat := ItemDet.Prod.vOutro;
        if Assigned(cds_det.FindField('prod_nItem')) then
          cds_det.FieldByName('prod_nItem').AsInteger := I + 1;
        if Assigned(cds_det.FindField('prod_item')) then
          cds_det.FieldByName('prod_item').AsString := IntToStr(I + 1);
        cds_det.Post;
        TotProd := TotProd + ItemDet.Prod.vProd;
        TotDesc := TotDesc + ItemDet.Prod.vDesc;
        TotOutro := TotOutro + ItemDet.Prod.vOutro;
      end;

      for I := 0 to pag.Count - 1 do
      begin
        ItemPag := pag.Items[I];
        cds_pag.Append;
        if Assigned(cds_pag.FindField('tPag')) then
          cds_pag.FieldByName('tPag').AsString := FormaPagamentoToDescricao(ItemPag.tPag, '');
        if Assigned(cds_pag.FindField('vPag')) then
          cds_pag.FieldByName('vPag').AsFloat := ItemPag.vPag;
        cds_pag.Post;
      end;

      TotNota := Total.ICMSTot.vNF;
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

      GerarQrCode(infNFeSupl.qrCode);
      if Trim(infNFeSupl.qrCode) = '' then
        GerarQrCode(ADados.QRCode);
    end;
    CopiarQrParaReports;
  finally
    NFeComp.Free;
  end;
end;

end.
