unit uPDV.Servico.NFCe;

{ Emissão de NFC-e modelo 65 com ACBrNFe, no fechamento da venda de balcão.
  Espelha o papel do DocFiscal/ACBr na rotina 2030 (TIPOIMP = E): monta o XML,
  assina, transmite, grava chave/protocolo/QR e deixa o DANFE para configuração.

  Fonte do certificado: rotina 535 (PCFILIAL → PARAMETRO.CERTIFICADOA1 / CSC), igual ao BIN 39.
  O .ini [NFCe] fica só com PathSchemas/SSL/timeouts e um fallback legado; não é o processo
  operacional. Sem A1/CSC na 535 a emissão é pulada e a venda segue local + WinThor. }

{$WARN SYMBOL_DEPRECATED OFF}
{$WARN IMPLICIT_STRING_CAST_LOSS OFF}

interface

uses
  System.SysUtils, System.Math, System.DateUtils, System.Classes,
  uPDV.Config, uPDV.Tipos, uPDV.Venda,
  ACBrBase, ACBrDFe, ACBrNFe, ACBrDFeSSL, ACBrDFeUtil, ACBrDFe.Conversao,
  ACBrUtil.Strings, ACBrUtil.Base, ACBrNFeNotasFiscais, ACBrNFe.Classes,
  pcnConversaoNFe;

type
  TServicoNFCe = class
  private
    FConfig: TPDVConfig;
    procedure GarantirPastas;
    function MaterializarCertificado535(const AParametros: TParametrosPDV): string;
    function IdCSCEfetivo(const AParametros: TParametrosPDV): string;
    function CSCEfetivo(const AParametros: TParametrosPDV): string;
    function SenhaCertEfetiva(const AParametros: TParametrosPDV): string;
    function ArquivoCertEfetivo(const AParametros: TParametrosPDV): string;
    function ProntoParaEmitir(const AParametros: TParametrosPDV): Boolean;
    procedure ConfigurarComponente(AComponente: TACBrNFe; const AContexto: TContextoPDV);
    procedure MontarNota(AComponente: TACBrNFe; const AContexto: TContextoPDV;
      const AVenda: TVendaBalcao; ANumNota: Integer);
    function MapearCST(const ASitTribut: string): TCSTIcms;
    function MapearFormaPagto(const ACodCob, ACodCobSefaz: string;
      ACarteiraDigital, AVinculaPagtoNFe: Boolean; const ANsuDigital: string): TpcnFormaPagamento;
    function SoNumeros(const AValor: string): string;
    function AmbienteEfetivo(const AContexto: TContextoPDV): TACBrTipoAmbiente;
    function SerieEfetiva(const AContexto: TContextoPDV): Integer;
  public
    constructor Create(AConfig: TPDVConfig);
    { Status legível para a tela de configurações / F4 (fonte 535 ou fallback .ini). }
    function StatusConfiguracao(const AParametros: TParametrosPDV): string; overload;
    function StatusConfiguracao: string; overload;
    { Emite a NFC-e da venda já numerada. Não grava no banco — o chamador persiste o resultado. }
    function Emitir(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
      ANumNota: Integer): TResultadoNFCe;
    { Evento de cancelamento (teCancelamento). Exige A1+CSC da 535 (ou fallback .ini). }
    function Cancelar(const AContexto: TContextoPDV; const AChave, AProtocolo,
      AJustificativa: string): TResultadoNFCe;
    { Inutilização de faixa de numeração. }
    function Inutilizar(const AContexto: TContextoPDV; ASerie, ANumIni, ANumFim: Integer;
      const AJustificativa: string): TResultadoNFCe;
  end;

implementation

constructor TServicoNFCe.Create(AConfig: TPDVConfig);
begin
  inherited Create;
  FConfig := AConfig;
end;

function TServicoNFCe.SoNumeros(const AValor: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(AValor) do
    if CharInSet(AValor[I], ['0'..'9']) then
      Result := Result + AValor[I];
end;

function TServicoNFCe.StatusConfiguracao: string;
begin
  Result := StatusConfiguracao(Default(TParametrosPDV));
end;

function TServicoNFCe.StatusConfiguracao(const AParametros: TParametrosPDV): string;
begin
  if Trim(FConfig.NFCe.PathSchemas) = '' then
    Exit('Informe PathSchemas no .ini (pasta dos XSD da NFe do ACBr).');
  if not DirectoryExists(FConfig.NFCe.PathSchemas) then
    Exit('PathSchemas inválido: ' + FConfig.NFCe.PathSchemas);
  if AParametros.Certificado535Pronto then
    Exit('Pronto para emitir NFC-e com certificado da rotina 535.');
  if Length(AParametros.CertificadoA1) = 0 then
    Exit('Certificado A1 não informado na rotina 535.');
  if (Trim(AParametros.IdTokenCertificadoA1) = '') or (Trim(AParametros.TokenCertificadoA1) = '') then
    Exit('Token/IdToken CSC não informado na rotina 535.');
  if Trim(AParametros.SenhaCertificado) = '' then
    Exit('Senha do certificado A1 não informada na rotina 535.');
  if FConfig.NFCe.ProntoParaEmitir then
    Exit('Pronto para emitir NFC-e (fallback .ini; prefira configurar na rotina 535).');
  Result := 'Certificado Digital não configurado e/ou não encontrado na rotina 535. Por favor, verifique.';
end;

procedure TServicoNFCe.GarantirPastas;
begin
  ForceDirectories(FConfig.NFCe.PathXML);
  ForceDirectories(FConfig.NFCe.PathPDF);
  ForceDirectories(ExtractFilePath(ParamStr(0)) + 'Certificado');
end;

function TServicoNFCe.MaterializarCertificado535(const AParametros: TParametrosPDV): string;
var
  Pasta, Cnpj: string;
  FS: TFileStream;
begin
  Result := '';
  if Length(AParametros.CertificadoA1) = 0 then
    Exit;
  Cnpj := SoNumeros(AParametros.CpfCnpj);
  if Cnpj = '' then
    Cnpj := 'CERT';
  Pasta := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + 'Certificado');
  ForceDirectories(Pasta);
  { Mesmo padrão do BIN 39: Certificado\<CNPJ>_A1.pfx }
  Result := Pasta + Cnpj + '_A1.pfx';
  FS := TFileStream.Create(Result, fmCreate);
  try
    FS.WriteBuffer(AParametros.CertificadoA1[0], Length(AParametros.CertificadoA1));
  finally
    FS.Free;
  end;
end;

function TServicoNFCe.IdCSCEfetivo(const AParametros: TParametrosPDV): string;
begin
  Result := Trim(AParametros.IdTokenCertificadoA1);
  if Result = '' then
    Result := Trim(FConfig.NFCe.IdCSC);
end;

function TServicoNFCe.CSCEfetivo(const AParametros: TParametrosPDV): string;
begin
  Result := Trim(AParametros.TokenCertificadoA1);
  if Result = '' then
    Result := Trim(FConfig.NFCe.CSC);
end;

function TServicoNFCe.SenhaCertEfetiva(const AParametros: TParametrosPDV): string;
begin
  Result := AParametros.SenhaCertificado;
  if Trim(Result) = '' then
    Result := FConfig.NFCe.SenhaCertificado;
end;

function TServicoNFCe.ArquivoCertEfetivo(const AParametros: TParametrosPDV): string;
begin
  if Length(AParametros.CertificadoA1) > 0 then
    Result := MaterializarCertificado535(AParametros)
  else
    Result := Trim(FConfig.NFCe.Certificado);
end;

function TServicoNFCe.ProntoParaEmitir(const AParametros: TParametrosPDV): Boolean;
begin
  Result := (Trim(FConfig.NFCe.PathSchemas) <> '') and DirectoryExists(FConfig.NFCe.PathSchemas) and
    (AParametros.Certificado535Pronto or FConfig.NFCe.ProntoParaEmitir);
end;

function TServicoNFCe.AmbienteEfetivo(const AContexto: TContextoPDV): TACBrTipoAmbiente;
var
  Amb: string;
begin
  Amb := UpperCase(Trim(FConfig.NFCe.Ambiente));
  if Amb = '' then
    Amb := UpperCase(Copy(Trim(AContexto.Parametros.AmbienteNFCe), 1, 1));
  if Amb = 'P' then
    Result := TACBrTipoAmbiente.taProducao
  else
    Result := TACBrTipoAmbiente.taHomologacao;
end;

function TServicoNFCe.SerieEfetiva(const AContexto: TContextoPDV): Integer;
begin
  if FConfig.NFCe.Serie > 0 then
    Result := FConfig.NFCe.Serie
  else
    Result := AContexto.Parametros.NumCxFiscal;
  if Result <= 0 then
    Result := 1;
end;

function TServicoNFCe.MapearCST(const ASitTribut: string): TCSTIcms;
begin
  Result := StrToCSTICMS(Trim(ASitTribut));
end;

function TServicoNFCe.MapearFormaPagto(const ACodCob, ACodCobSefaz: string;
  ACarteiraDigital, AVinculaPagtoNFe: Boolean; const ANsuDigital: string): TpcnFormaPagamento;
var
  C, S: string;
begin
  { BIN 39: com VINCULAPAGTONFE=S e NSU digital, tag SEFAZ 99. }
  if AVinculaPagtoNFe and ACarteiraDigital and (Trim(ANsuDigital) <> '') then
    Exit(fpOutro);

  C := UpperCase(Trim(ACodCob));
  S := Trim(ACodCobSefaz);
  if S = '01' then Exit(fpDinheiro);
  if S = '02' then Exit(fpCheque);
  if S = '03' then Exit(fpCartaoCredito);
  if S = '04' then Exit(fpCartaoDebito);
  if S = '05' then Exit(fpCreditoLoja);
  if S = '10' then Exit(fpValeAlimentacao);
  if S = '11' then Exit(fpValeRefeicao);
  if S = '12' then Exit(fpValePresente);
  if S = '13' then Exit(fpValeCombustivel);
  if S = '15' then Exit(fpBoletoBancario);
  if S = '17' then Exit(fpPagamentoInstantaneo);
  if S = '18' then Exit(fpSemPagamento);
  if S = '99' then Exit(fpOutro);
  if ACarteiraDigital or (C = 'PIX') then
    Exit(fpPagamentoInstantaneo);
  if C = 'D' then
    Result := fpDinheiro
  else if (C = 'CAR') or (C = 'CARTAO') or (C = 'CC') then
    Result := fpCartaoCredito
  else if (C = 'CD') or (C = 'DEB') then
    Result := fpCartaoDebito
  else
    Result := fpOutro;
end;

procedure TServicoNFCe.ConfigurarComponente(AComponente: TACBrNFe; const AContexto: TContextoPDV);
var
  ArqCert: string;
begin
  GarantirPastas;
  ArqCert := ArquivoCertEfetivo(AContexto.Parametros);
  with AComponente.Configuracoes do
  begin
    Geral.ModeloDF := moNFCe;
    Geral.VersaoDF := ve400;
    Geral.IdCSC := IdCSCEfetivo(AContexto.Parametros);
    Geral.CSC := CSCEfetivo(AContexto.Parametros);
    Geral.Salvar := True;
    Geral.ExibirErroSchema := True;
    Geral.FormatoAlerta := 'TAG:%TAGNIVEL% ID:%ID%/%TAG%(%DESCRICAO%) - %MSG%.';
    Geral.FormaEmissao := teNormal;

    WebServices.UF := AContexto.Parametros.Estado;
    WebServices.Ambiente := AmbienteEfetivo(AContexto);
    WebServices.AjustaAguardaConsultaRet := True;
    WebServices.AguardarConsultaRet := FConfig.NFCe.Timeout;
    WebServices.TimeOut := FConfig.NFCe.Timeout;
    WebServices.Visualizar := False;

    Certificados.ArquivoPFX := ArqCert;
    Certificados.Senha := SenhaCertEfetiva(AContexto.Parametros);

    Arquivos.PathSalvar := FConfig.NFCe.PathXML;
    Arquivos.PathSchemas := FConfig.NFCe.PathSchemas;
    Arquivos.SepararPorMes := True;
    Arquivos.SepararPorCNPJ := True;
    Arquivos.AdicionarLiteral := True;
    Arquivos.Salvar := True;

    Geral.SSLLib := TSSLLib(FConfig.NFCe.SSLLib);
    if Geral.SSLLib = libOpenSSL then
    begin
      Geral.SSLCryptLib := cryOpenSSL;
      Geral.SSLHttpLib := httpOpenSSL;
      Geral.SSLXmlSignLib := xsLibXml2;
    end
    else
    begin
      Geral.SSLLib := libWinCrypt;
      Geral.SSLCryptLib := cryWinCrypt;
      Geral.SSLHttpLib := httpWinHttp;
      Geral.SSLXmlSignLib := xsLibXml2;
    end;
  end;
end;

procedure TServicoNFCe.MontarNota(AComponente: TACBrNFe; const AContexto: TContextoPDV;
  const AVenda: TVendaBalcao; ANumNota: Integer);
var
  Nota: NotaFiscal;
  I: Integer;
  Item: TItemVenda;
  Pg: TPagamentoVenda;
  TotProd, TotDesc, TotFrete, TotOutro, TotBC, TotICMS, TotTrib: Currency;
  Ean: string;
  CpfCnpjDest: string;
begin
  AComponente.NotasFiscais.Clear;
  Nota := AComponente.NotasFiscais.Add;
  with Nota.NFe do
  begin
    Ide.natOp := 'VENDA';
    Ide.indPag := ipVista;
    Ide.modelo := 65;
    Ide.serie := SerieEfetiva(AContexto);
    Ide.nNF := ANumNota;
    Ide.cNF := GerarCodigoDFe(Ide.nNF);
    Ide.dEmi := Now;
    Ide.dSaiEnt := Now;
    Ide.hSaiEnt := Now;
    Ide.tpNF := tnSaida;
    Ide.tpEmis := teNormal;
    Ide.tpAmb := AmbienteEfetivo(AContexto);
    Ide.cUF := UFparaCodigoUF(AContexto.Parametros.Estado);
    Ide.cMunFG := AContexto.Parametros.CodIbgeCidade;
    Ide.finNFe := fnNormal;
    Ide.tpImp := tiNFCe;
    Ide.indFinal := cfConsumidorFinal;
    Ide.indPres := pcPresencial;
    Ide.procEmi := peAplicativoContribuinte;
    Ide.verProc := Copy(FConfig.VersaoRotina, 1, 20);

    Emit.CNPJCPF := SoNumeros(AContexto.Parametros.CpfCnpj);
    Emit.IE := SoNumeros(AContexto.Parametros.IE);
    Emit.xNome := AContexto.Parametros.Empresa;
    Emit.xFant := AContexto.Parametros.Empresa;
    Emit.EnderEmit.fone := SoNumeros(AContexto.Parametros.Telefone);
    Emit.EnderEmit.CEP := StrToIntDef(SoNumeros(AContexto.Parametros.Cep), 0);
    Emit.EnderEmit.xLgr := AContexto.Parametros.Endereco;
    if Trim(AContexto.Parametros.Numero) <> '' then
      Emit.EnderEmit.nro := AContexto.Parametros.Numero
    else
      Emit.EnderEmit.nro := 'S/N';
    Emit.EnderEmit.xBairro := AContexto.Parametros.Bairro;
    Emit.EnderEmit.cMun := AContexto.Parametros.CodIbgeCidade;
    Emit.EnderEmit.xMun := AContexto.Parametros.Cidade;
    Emit.EnderEmit.UF := AContexto.Parametros.Estado;
    Emit.EnderEmit.cPais := 1058;
    Emit.EnderEmit.xPais := 'BRASIL';
    { REGIME N no PARAMETRO da Jurunense = Regime Normal. }
    if (AContexto.Parametros.Regime = '1') or (AContexto.Parametros.Regime = 'S') then
      Emit.CRT := crtSimplesNacional
    else
      Emit.CRT := crtRegimeNormal;

    if AVenda.Consumidor.Informado then
    begin
      CpfCnpjDest := SoNumeros(AVenda.Consumidor.CgcEnt);
      if CpfCnpjDest <> '' then
      begin
        Dest.CNPJCPF := CpfCnpjDest;
        Dest.xNome := Copy(Trim(AVenda.Consumidor.Cliente), 1, 60);
        Dest.indIEDest := inNaoContribuinte;
        if Trim(AVenda.Consumidor.EnderecoEnt) <> '' then
        begin
          Dest.EnderDest.xLgr := AVenda.Consumidor.EnderecoEnt;
          Dest.EnderDest.nro := 'S/N';
          Dest.EnderDest.xBairro := AVenda.Consumidor.BairroEnt;
          Dest.EnderDest.xMun := AVenda.Consumidor.MunicipioEnt;
          Dest.EnderDest.UF := AVenda.Consumidor.EstEnt;
          Dest.EnderDest.cPais := 1058;
          Dest.EnderDest.xPais := 'BRASIL';
        end;
      end;
    end;

    TotProd := 0;
    TotDesc := 0;
    TotFrete := 0;
    TotOutro := 0;
    TotBC := 0;
    TotICMS := 0;
    TotTrib := 0;

    for I := 0 to High(AVenda.Itens) do
    begin
      Item := AVenda.Itens[I];
      with Det.New do
      begin
        Prod.nItem := I + 1;
        Prod.cProd := IntToStr(Item.Produto.CodProd);
        Ean := SoNumeros(Item.Produto.CodBarra);
        if (Length(Ean) in [8, 12, 13, 14]) then
        begin
          Prod.cEAN := Ean;
          Prod.cEANTrib := Ean;
        end
        else
        begin
          Prod.cEAN := 'SEM GTIN';
          Prod.cEANTrib := 'SEM GTIN';
        end;
        Prod.xProd := Copy(Item.Produto.Descricao, 1, 120);
        if Ide.tpAmb = taHomologacao then
          Prod.xProd := 'NOTA FISCAL EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL';
        Prod.NCM := SoNumeros(Item.Produto.Ncm);
        if Prod.NCM = '' then
          Prod.NCM := '00000000';
        Prod.CFOP := IntToStr(Item.Produto.CodFiscal);
        if Prod.CFOP = '0' then
          Prod.CFOP := '5102';
        Prod.uCom := Copy(Item.Produto.Unidade, 1, 6);
        if Prod.uCom = '' then
          Prod.uCom := 'UN';
        Prod.qCom := Item.Qtde;
        Prod.vUnCom := Item.Produto.PVenda;
        Prod.vProd := Item.Total;
        Prod.uTrib := Prod.uCom;
        Prod.qTrib := Item.Qtde;
        Prod.vUnTrib := Item.Produto.PVenda;
        Prod.vFrete := Item.VlFrete;
        Prod.vOutro := Item.VlOutras;
        Prod.vDesc := Item.VlDescRodape;
        if Trim(Item.Produto.CodCest) <> '' then
          Prod.CEST := SoNumeros(Item.Produto.CodCest);

        Imposto.vTotTrib := Item.VlTributos;
        with Imposto.ICMS do
        begin
          CST := MapearCST(Item.Produto.SitTribut);
          orig := oeNacional;
          modBC := dbiValorOperacao;
          if CST = cst60 then
          begin
            vBCSTRet := 0;
            vICMSSTRet := 0;
            pST := 0;
          end
          else if CST in [cst40, cst41, cst50] then
          begin
            vBC := 0;
            pICMS := 0;
            vICMS := 0;
          end
          else
          begin
            vBC := Item.BaseIcms;
            pICMS := Item.Produto.PerIcm;
            vICMS := Item.VlIcms;
          end;
        end;

        with Imposto.PIS do
        begin
          CST := pis01;
          vBC := Item.BasePisCofins;
          pPIS := Item.Produto.PerPis;
          vPIS := SimpleRoundTo(Item.BasePisCofins * Item.Produto.PerPis / 100, -2);
        end;
        with Imposto.COFINS do
        begin
          CST := cof01;
          vBC := Item.BasePisCofins;
          pCOFINS := Item.Produto.PerCofins;
          vCOFINS := SimpleRoundTo(Item.BasePisCofins * Item.Produto.PerCofins / 100, -2);
        end;
      end;
      TotProd := TotProd + Item.Total;
      TotDesc := TotDesc + Item.VlDescRodape;
      TotFrete := TotFrete + Item.VlFrete;
      TotOutro := TotOutro + Item.VlOutras;
      TotBC := TotBC + Item.BaseIcms;
      TotICMS := TotICMS + Item.VlIcms;
      TotTrib := TotTrib + Item.VlTributos;
    end;

    Total.ICMSTot.vBC := TotBC;
    Total.ICMSTot.vICMS := TotICMS;
    Total.ICMSTot.vICMSDeson := 0;
    Total.ICMSTot.vBCST := 0;
    Total.ICMSTot.vST := 0;
    Total.ICMSTot.vProd := TotProd;
    Total.ICMSTot.vFrete := TotFrete;
    Total.ICMSTot.vSeg := 0;
    Total.ICMSTot.vDesc := TotDesc;
    Total.ICMSTot.vII := 0;
    Total.ICMSTot.vIPI := 0;
    Total.ICMSTot.vPIS := 0;
    Total.ICMSTot.vCOFINS := 0;
    Total.ICMSTot.vOutro := TotOutro;
    Total.ICMSTot.vNF := AVenda.Total;
    Total.ICMSTot.vTotTrib := TotTrib;

    Transp.modFrete := mfSemFrete;

    pag.Clear;
    for Pg in AVenda.Pagamentos do
    begin
      with pag.New do
      begin
        tPag := MapearFormaPagto(Pg.CodCob, Pg.CodCobSefaz, Pg.CarteiraDigital,
          AContexto.Parametros.VinculaPagtoNFe, Pg.NsuPagDigital);
        vPag := Pg.Valor;
        { VINCULAPAGTONFE: NSU do pagamento digital na descrição (BIN 39 → tag 99). }
        if AContexto.Parametros.VinculaPagtoNFe and Pg.CarteiraDigital and
          (Trim(Pg.NsuPagDigital) <> '') then
          xPag := Copy('PIX NSU ' + Pg.NsuPagDigital, 1, 60);
      end;
    end;
    if Length(AVenda.Pagamentos) = 0 then
      with pag.New do
      begin
        tPag := fpDinheiro;
        vPag := AVenda.Total;
      end;

    InfAdic.infCpl := Trim(AVenda.Obs);
  end;
end;

function TServicoNFCe.Emitir(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
  ANumNota: Integer): TResultadoNFCe;
var
  NFe: TACBrNFe;
  Nota: NotaFiscal;
begin
  Result := Default(TResultadoNFCe);
  Result.TipoEmissao := '1';

  { Desliga só se o .ini pedir explicitamente e não houver certificado da 535. }
  if (not FConfig.NFCe.Habilitado) and (not AContexto.Parametros.Certificado535Pronto) then
  begin
    Result.Mensagem := 'NFC-e desabilitada no .ini e sem certificado da rotina 535. Venda gravada sem SEFAZ.';
    Exit;
  end;

  if not ProntoParaEmitir(AContexto.Parametros) then
  begin
    Result.TentouEmitir := False;
    Result.Mensagem := StatusConfiguracao(AContexto.Parametros);
    Exit;
  end;

  Result.TentouEmitir := True;
  NFe := TACBrNFe.Create(nil);
  try
    try
      ConfigurarComponente(NFe, AContexto);
      MontarNota(NFe, AContexto, AVenda, ANumNota);
      { NFC-e: lote síncrono (Enviar com Imprimir=False). }
      NFe.Enviar(1, False, True);

      if NFe.NotasFiscais.Count > 0 then
      begin
        Nota := NFe.NotasFiscais.Items[0];
        Result.Chave := OnlyNumber(Nota.NumID);
        if Result.Chave = '' then
          Result.Chave := OnlyNumber(Nota.NFe.procNFe.chDFe);
        Result.Protocolo := Nota.NFe.procNFe.nProt;
        if Result.Protocolo = '' then
          Result.Protocolo := NFe.WebServices.Retorno.Protocolo;
        Result.QRCode := Nota.NFe.infNFeSupl.qrCode;
        Result.XmlPath := Nota.NomeArq;
        Result.Situacao := IntToStr(NFe.WebServices.Retorno.cStat);
        Result.Autorizada := Nota.Confirmada or
          (NFe.WebServices.Retorno.cStat = 100) or
          (NFe.WebServices.Retorno.cStat = 150);
        Result.Mensagem := Format('cStat=%d %s',
          [NFe.WebServices.Retorno.cStat, NFe.WebServices.Retorno.xMotivo]);
      end
      else
        Result.Mensagem := 'ACBr não retornou nota após o envio.';
    except
      on E: Exception do
      begin
        Result.Autorizada := False;
        Result.Mensagem := 'Falha na emissão da NFC-e: ' + E.Message;
      end;
    end;
  finally
    NFe.Free;
  end;
end;

function TServicoNFCe.Cancelar(const AContexto: TContextoPDV; const AChave, AProtocolo,
  AJustificativa: string): TResultadoNFCe;
var
  NFe: TACBrNFe;
  Just: string;
begin
  Result := Default(TResultadoNFCe);
  if not ProntoParaEmitir(AContexto.Parametros) then
  begin
    Result.Mensagem := StatusConfiguracao(AContexto.Parametros);
    Exit;
  end;
  Just := Trim(AJustificativa);
  if Length(Just) < 15 then
  begin
    Result.Mensagem := 'Justificativa do cancelamento deve ter ao menos 15 caracteres.';
    Exit;
  end;
  if Trim(AChave) = '' then
  begin
    Result.Mensagem := 'Chave da NFC-e não informada.';
    Exit;
  end;

  Result.TentouEmitir := True;
  NFe := TACBrNFe.Create(nil);
  try
    try
      ConfigurarComponente(NFe, AContexto);
      NFe.EventoNFe.Evento.Clear;
      with NFe.EventoNFe.Evento.New do
      begin
        InfEvento.chNFe := OnlyNumber(AChave);
        InfEvento.CNPJ := SoNumeros(AContexto.Parametros.CpfCnpj);
        InfEvento.dhEvento := Now;
        InfEvento.tpEvento := teCancelamento;
        InfEvento.detEvento.xJust := Just;
        InfEvento.detEvento.nProt := Trim(AProtocolo);
      end;
      NFe.EnviarEvento(1);
      Result.Autorizada := (NFe.WebServices.EnvEvento.cStat = 128) or
        (NFe.WebServices.EnvEvento.EventoRetorno.retEvento.Count > 0);
      if NFe.WebServices.EnvEvento.EventoRetorno.retEvento.Count > 0 then
      begin
        Result.Protocolo := NFe.WebServices.EnvEvento.EventoRetorno.retEvento.Items[0].RetInfEvento.nProt;
        Result.Situacao := IntToStr(NFe.WebServices.EnvEvento.EventoRetorno.retEvento.Items[0].RetInfEvento.cStat);
        Result.Autorizada := NFe.WebServices.EnvEvento.EventoRetorno.retEvento.Items[0].RetInfEvento.cStat = 135;
      end;
      Result.Chave := OnlyNumber(AChave);
      Result.Mensagem := Format('Cancelamento: %s', [NFe.WebServices.EnvEvento.xMotivo]);
    except
      on E: Exception do
      begin
        Result.Autorizada := False;
        Result.Mensagem := 'Falha no cancelamento da NFC-e: ' + E.Message;
      end;
    end;
  finally
    NFe.Free;
  end;
end;

function TServicoNFCe.Inutilizar(const AContexto: TContextoPDV; ASerie, ANumIni, ANumFim: Integer;
  const AJustificativa: string): TResultadoNFCe;
var
  NFe: TACBrNFe;
  Just: string;
  Ano: Integer;
begin
  Result := Default(TResultadoNFCe);
  if not ProntoParaEmitir(AContexto.Parametros) then
  begin
    Result.Mensagem := StatusConfiguracao(AContexto.Parametros);
    Exit;
  end;
  Just := Trim(AJustificativa);
  if Length(Just) < 15 then
  begin
    Result.Mensagem := 'Justificativa da inutilização deve ter ao menos 15 caracteres.';
    Exit;
  end;
  if (ANumIni <= 0) or (ANumFim < ANumIni) then
  begin
    Result.Mensagem := 'Informe a faixa de numeração corretamente.';
    Exit;
  end;

  Result.TentouEmitir := True;
  Ano := YearOf(Date);
  NFe := TACBrNFe.Create(nil);
  try
    try
      ConfigurarComponente(NFe, AContexto);
      NFe.Inutilizar(SoNumeros(AContexto.Parametros.CpfCnpj), Just, Ano, ASerie, ANumIni, ANumFim);
      Result.Autorizada := NFe.WebServices.Inutilizacao.cStat = 102;
      Result.Protocolo := NFe.WebServices.Inutilizacao.Protocolo;
      Result.Situacao := IntToStr(NFe.WebServices.Inutilizacao.cStat);
      Result.Mensagem := Format('Inutilização cStat=%d %s',
        [NFe.WebServices.Inutilizacao.cStat, NFe.WebServices.Inutilizacao.xMotivo]);
    except
      on E: Exception do
      begin
        Result.Autorizada := False;
        Result.Mensagem := 'Falha na inutilização: ' + E.Message;
      end;
    end;
  finally
    NFe.Free;
  end;
end;

end.
