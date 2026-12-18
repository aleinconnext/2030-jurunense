unit uApi.Contingencia;

(* NFC-e emitida e assinada no smart POS: o servidor só fala com a SEFAZ.

   On-line o POS assina a nota normal (tpEmis 1) e o servidor transmite (/nfce/autorizar). Se a SEFAZ
   não responder, o POS emite a mesma venda em contingência off-line (tpEmis 9), imprime e manda depois.
   Antes de transmitir uma contingência, o servidor consulta a chave normal que não teve resposta e, se
   ela foi autorizada mesmo assim, cancela essa chave (não pode haver duas notas da mesma venda).

   O POS monta, assina (certificado A1 da rotina 535, guardado no Android Keystore) e imprime a NFC-e
   sozinho quando não alcança o servidor. Quando a rede volta, ele manda o XML assinado e o servidor
   transmite esse XML como está: NotasFiscais.LoadFromString + WebServices.Envia, sem o
   TACBrNFe.Enviar, que regera e reassina o XML (e mudaria o DigestValue impresso no QR Code).

   O mesmo ACBr do PDV (uPDV.Servico.NFCe) é configurado aqui com as mesmas regras: certificado e CSC da
   rotina 535, ambiente do .ini ou do PARAMETRO. Este unit não muda nada em src/. *)

{$WARN SYMBOL_DEPRECATED OFF}
{$WARN IMPLICIT_STRING_CAST_LOSS OFF}

interface

uses
  System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.NetEncoding, System.DateUtils,
  uPDV.Config, uPDV.Tipos, uPDV.Venda,
  ACBrBase, ACBrDFe, ACBrNFe, ACBrDFeSSL, ACBrDFeUtil, ACBrDFe.Conversao,
  ACBrUtil.Strings, ACBrUtil.Base, ACBrNFeNotasFiscais, ACBrNFe.Classes, pcnConversaoNFe;

{ Dados fiscais que o POS precisa para emitir em contingência: emitente, ambiente, série, CSC,
  certificado (PFX em base64 + senha), URLs da SEFAZ e um caso de teste do QR Code calculado pelo ACBr
  (o app confere o próprio cálculo com ele). }
function ContextoFiscalJson(AConfig: TPDVConfig; const AContexto: TContextoPDV): TJSONObject;
{ Transmite o XML já assinado pelo POS. Autorizada (100/150) ou duplicidade da mesma nota (204)
  contam como autorizada. }
function TransmitirContingencia(AConfig: TPDVConfig; const AContexto: TContextoPDV;
  const AXml: string): TResultadoNFCe;
function AmbienteNFCe(AConfig: TPDVConfig; const AContexto: TContextoPDV): TACBrTipoAmbiente;

type
  { Resposta da SEFAZ. Comunicou = a SEFAZ respondeu (autorizou ou rejeitou); False = sem resposta
    (rede, timeout, SEFAZ fora): só nesse caso o POS pode ir para a contingência. }
  TRetornoSefaz = record
    Comunicou: Boolean;
    Autorizada: Boolean;
    Cancelada: Boolean;
    CStat: Integer;
    XMotivo: string;
    Chave: string;
    Protocolo: string;
    TpEmis: string;
    QRCode: string;
    function ToJSON: TJSONObject;
    function ComoResultado: TResultadoNFCe;
  end;

{ Transmite o XML assinado pelo POS como está (tpEmis 1 ou 9). }
function TransmitirXml(AConfig: TPDVConfig; const AContexto: TContextoPDV; const AXml: string): TRetornoSefaz;
{ NFeConsultaProtocolo da chave. 100/150 autorizada; 101/151/155 cancelada; 217 não consta. }
function ConsultarChave(AConfig: TPDVConfig; const AContexto: TContextoPDV; const AChave: string): TRetornoSefaz;
{ Evento de cancelamento (110111). 135/155 = registrado. }
function CancelarChave(AConfig: TPDVConfig; const AContexto: TContextoPDV;
  const AChave, AProtocolo, AJustificativa: string): TRetornoSefaz;

implementation

function SoNumeros(const AValor: string): string;
var
  C: Char;
begin
  Result := '';
  for C in AValor do
    if CharInSet(C, ['0'..'9']) then
      Result := Result + C;
end;

function AmbienteNFCe(AConfig: TPDVConfig; const AContexto: TContextoPDV): TACBrTipoAmbiente;
var
  Amb: string;
begin
  { Mesma regra de TServicoNFCe.AmbienteEfetivo. }
  Amb := UpperCase(Trim(AConfig.NFCe.Ambiente));
  if Amb = '' then
    Amb := UpperCase(Copy(Trim(AContexto.Parametros.AmbienteNFCe), 1, 1));
  if Amb = 'P' then
    Result := TACBrTipoAmbiente.taProducao
  else
    Result := TACBrTipoAmbiente.taHomologacao;
end;

function SerieNFCe(const AContexto: TContextoPDV): Integer;
begin
  { No servidor a série é sempre a do caixa (NUMCXFISCAL), ver TSessaoTerminal. }
  Result := AContexto.Parametros.NumCxFiscal;
  if Result <= 0 then
    Result := 1;
end;

function IdCSC(AConfig: TPDVConfig; const AContexto: TContextoPDV): string;
begin
  Result := Trim(AContexto.Parametros.IdTokenCertificadoA1);
  if Result = '' then
    Result := Trim(AConfig.NFCe.IdCSC);
end;

function CSC(AConfig: TPDVConfig; const AContexto: TContextoPDV): string;
begin
  Result := Trim(AContexto.Parametros.TokenCertificadoA1);
  if Result = '' then
    Result := Trim(AConfig.NFCe.CSC);
end;

function SenhaCert(AConfig: TPDVConfig; const AContexto: TContextoPDV): string;
begin
  Result := AContexto.Parametros.SenhaCertificado;
  if Trim(Result) = '' then
    Result := AConfig.NFCe.SenhaCertificado;
end;

function BytesCertificado(AConfig: TPDVConfig; const AContexto: TContextoPDV): TBytes;
begin
  Result := AContexto.Parametros.CertificadoA1;
  if (Length(Result) = 0) and (Trim(AConfig.NFCe.Certificado) <> '') and FileExists(AConfig.NFCe.Certificado) then
    Result := TFile.ReadAllBytes(AConfig.NFCe.Certificado);
end;

function ArquivoCertificado(AConfig: TPDVConfig; const AContexto: TContextoPDV): string;
var
  Pasta: string;
  B: TBytes;
begin
  B := AContexto.Parametros.CertificadoA1;
  if Length(B) = 0 then
    Exit(Trim(AConfig.NFCe.Certificado));
  { Mesmo padrão do PDV: Certificado\<CNPJ>_A1.pfx ao lado do exe. }
  Pasta := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + 'Certificado');
  ForceDirectories(Pasta);
  Result := Pasta + SoNumeros(AContexto.Parametros.CpfCnpj) + '_A1.pfx';
  TFile.WriteAllBytes(Result, B);
end;

procedure ConfigurarNFe(ANFe: TACBrNFe; AConfig: TPDVConfig; const AContexto: TContextoPDV;
  AComCertificado: Boolean);
begin
  ForceDirectories(AConfig.NFCe.PathXML);
  with ANFe.Configuracoes do
  begin
    Geral.ModeloDF := moNFCe;
    Geral.VersaoDF := ve400;
    Geral.IdCSC := IdCSC(AConfig, AContexto);
    Geral.CSC := CSC(AConfig, AContexto);
    Geral.Salvar := True;
    Geral.ExibirErroSchema := True;
    Geral.FormaEmissao := teOffLine;

    WebServices.UF := AContexto.Parametros.Estado;
    WebServices.Ambiente := AmbienteNFCe(AConfig, AContexto);
    WebServices.AjustaAguardaConsultaRet := True;
    WebServices.AguardarConsultaRet := AConfig.NFCe.Timeout;
    WebServices.TimeOut := AConfig.NFCe.Timeout;
    WebServices.Visualizar := False;

    if AComCertificado then
    begin
      Certificados.ArquivoPFX := ArquivoCertificado(AConfig, AContexto);
      Certificados.Senha := SenhaCert(AConfig, AContexto);
    end;

    Arquivos.PathSalvar := IncludeTrailingPathDelimiter(AConfig.NFCe.PathXML) + 'contingencia-pos';
    Arquivos.PathSchemas := AConfig.NFCe.PathSchemas;
    Arquivos.SepararPorMes := True;
    Arquivos.SepararPorCNPJ := True;
    Arquivos.AdicionarLiteral := True;
    Arquivos.Salvar := True;

    Geral.SSLLib := TSSLLib(AConfig.NFCe.SSLLib);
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

function DigitoChave(const A43: string): Integer;
var
  I, Peso, Soma: Integer;
begin
  Soma := 0;
  Peso := 2;
  for I := Length(A43) downto 1 do
  begin
    Soma := Soma + StrToInt(A43[I]) * Peso;
    Inc(Peso);
    if Peso > 9 then
      Peso := 2;
  end;
  Result := 11 - (Soma mod 11);
  if Result >= 10 then
    Result := 0;
end;

function ContextoFiscalJson(AConfig: TPDVConfig; const AContexto: TContextoPDV): TJSONObject;
var
  P: TParametrosPDV;
  NFe: TACBrNFe;
  Emit, Fiscal, Teste: TJSONObject;
  Amb: TACBrTipoAmbiente;
  CUF: Integer;
  Chave43, Chave, UrlQr, UrlChave, Digest: string;
  DataTeste: TDateTime;
  Cert: TBytes;
begin
  P := AContexto.Parametros;
  Amb := AmbienteNFCe(AConfig, AContexto);
  CUF := UFparaCodigoUF(P.Estado);

  Result := TJSONObject.Create;
  Emit := TJSONObject.Create;
  Emit.AddPair('cnpj', SoNumeros(P.CpfCnpj));
  Emit.AddPair('ie', SoNumeros(P.IE));
  Emit.AddPair('nome', P.Empresa);
  Emit.AddPair('endereco', P.Endereco);
  Emit.AddPair('numero', P.Numero);
  Emit.AddPair('bairro', P.Bairro);
  Emit.AddPair('cidade', P.Cidade);
  Emit.AddPair('codIbge', TJSONNumber.Create(P.CodIbgeCidade));
  Emit.AddPair('uf', P.Estado);
  Emit.AddPair('cUF', TJSONNumber.Create(CUF));
  Emit.AddPair('cep', SoNumeros(P.Cep));
  Emit.AddPair('fone', SoNumeros(P.Telefone));
  { REGIME N no PARAMETRO da Jurunense = Regime Normal (mesma regra do uPDV.Servico.NFCe). }
  if (P.Regime = '1') or (P.Regime = 'S') then
    Emit.AddPair('crt', '1')
  else
    Emit.AddPair('crt', '3');
  Result.AddPair('emitente', Emit);

  Fiscal := TJSONObject.Create;
  Fiscal.AddPair('tpAmb', TipoAmbienteToStr(Amb));
  Fiscal.AddPair('serie', TJSONNumber.Create(SerieNFCe(AContexto)));
  Fiscal.AddPair('verProc', Copy(AConfig.VersaoRotina, 1, 20));
  Fiscal.AddPair('idCSC', IdCSC(AConfig, AContexto));
  Fiscal.AddPair('csc', CSC(AConfig, AContexto));
  Fiscal.AddPair('vinculaPagtoNFe', TJSONBool.Create(P.VinculaPagtoNFe));
  Cert := BytesCertificado(AConfig, AContexto);
  if Length(Cert) > 0 then
    Fiscal.AddPair('pfxBase64', TNetEncoding.Base64.EncodeBytesToString(Cert).Replace(#13, '').Replace(#10, ''))
  else
    Fiscal.AddPair('pfxBase64', TJSONNull.Create);
  Fiscal.AddPair('senhaPfx', SenhaCert(AConfig, AContexto));

  NFe := TACBrNFe.Create(nil);
  try
    ConfigurarNFe(NFe, AConfig, AContexto, False);
    UrlChave := NFe.GetURLConsultaNFCe(CUF, Amb, 4.00);
    { Caso de teste: chave fictícia em contingência (tpEmis 9) e um DigestValue qualquer. }
    DataTeste := EncodeDateTime(2026, 12, 18, 10, 30, 0, 0);
    Chave43 := Format('%.2d', [CUF]) + '2612' + Copy(SoNumeros(P.CpfCnpj) + StringOfChar('0', 14), 1, 14) +
      '65' + Format('%.3d', [SerieNFCe(AContexto)]) + '000000123' + '9' + '12345678';
    Chave := Chave43 + IntToStr(DigitoChave(Chave43));
    Digest := 'qJ8mHk3Lr2Yw9Tz7Vb5Nc1Xd4Fs=';
    UrlQr := NFe.GetURLQRCode(CUF, Amb, Chave, '', DataTeste, 12.34, 0, Digest, 4.00);
  finally
    NFe.Free;
  end;
  Fiscal.AddPair('urlChave', UrlChave);
  if Pos('?p=', UrlQr) > 0 then
    Fiscal.AddPair('urlQrCode', Copy(UrlQr, 1, Pos('?p=', UrlQr) - 1))
  else
    Fiscal.AddPair('urlQrCode', UrlQr);
  Teste := TJSONObject.Create;
  Teste.AddPair('chave', Chave);
  Teste.AddPair('dhEmi', FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', DataTeste));
  Teste.AddPair('vNF', TJSONNumber.Create(12.34));
  Teste.AddPair('digestValue', Digest);
  Teste.AddPair('qrCode', UrlQr);
  Fiscal.AddPair('testeQrCode', Teste);
  Result.AddPair('nfce', Fiscal);
end;

function TransmitirContingencia(AConfig: TPDVConfig; const AContexto: TContextoPDV;
  const AXml: string): TResultadoNFCe;
var
  NFe: TACBrNFe;
  Nota: NotaFiscal;
  CStat: Integer;
begin
  Result := Default(TResultadoNFCe);
  Result.TipoEmissao := '9';
  Result.Contingencia := True;
  Result.TentouEmitir := True;
  NFe := TACBrNFe.Create(nil);
  try
    try
      ConfigurarNFe(NFe, AConfig, AContexto, True);
      NFe.NotasFiscais.Clear;
      NFe.NotasFiscais.LoadFromString(AXml);
      if NFe.NotasFiscais.Count = 0 then
        raise Exception.Create('XML da NFC-e inválido.');
      Nota := NFe.NotasFiscais.Items[0];
      Result.Chave := OnlyNumber(Nota.NFe.infNFe.ID);
      Result.QRCode := Nota.NFe.infNFeSupl.qrCode;
      { O XML carregado já está assinado (XMLAssinado = XML do POS); Envia manda ele como está. }
      NFe.WebServices.Envia(1, True);
      CStat := NFe.WebServices.Retorno.cStat;
      if CStat = 0 then
        CStat := NFe.WebServices.Enviar.cStat;
      Result.Protocolo := Nota.NFe.procNFe.nProt;
      if Result.Protocolo = '' then
        Result.Protocolo := NFe.WebServices.Retorno.Protocolo;
      if Result.Protocolo = '' then
        Result.Protocolo := NFe.WebServices.Enviar.Protocolo;
      Result.Situacao := IntToStr(CStat);
      { 204 = duplicidade: a SEFAZ já tem esta mesma chave (envio anterior que caiu antes da resposta). }
      Result.Autorizada := Nota.Confirmada or (CStat = 100) or (CStat = 150) or (CStat = 204) or
        (Nota.NFe.procNFe.cStat in [100, 150]);
      if Result.Autorizada and (CStat = 204) then
        CStat := 100;
      Result.Situacao := IntToStr(CStat);
      Result.Mensagem := Format('cStat=%d %s', [CStat, NFe.WebServices.Enviar.xMotivo]);
      if Result.Autorizada then
        Nota.GravarXML;
    except
      on E: Exception do
      begin
        Result.Autorizada := False;
        Result.Mensagem := 'Falha na transmissão da NFC-e em contingência: ' + E.Message;
      end;
    end;
  finally
    NFe.Free;
  end;
end;

{ TRetornoSefaz }

function TRetornoSefaz.ToJSON: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('comunicou', TJSONBool.Create(Comunicou));
  Result.AddPair('autorizada', TJSONBool.Create(Autorizada));
  Result.AddPair('cancelada', TJSONBool.Create(Cancelada));
  Result.AddPair('cStat', TJSONNumber.Create(CStat));
  Result.AddPair('xMotivo', XMotivo);
  Result.AddPair('chave', Chave);
  Result.AddPair('protocolo', Protocolo);
  Result.AddPair('tpEmis', TpEmis);
end;

function TRetornoSefaz.ComoResultado: TResultadoNFCe;
begin
  Result := Default(TResultadoNFCe);
  Result.TentouEmitir := True;
  Result.Autorizada := Autorizada;
  Result.Contingencia := TpEmis = '9';
  Result.Chave := Chave;
  Result.Protocolo := Protocolo;
  Result.QRCode := QRCode;
  Result.TipoEmissao := TpEmis;
  if Autorizada then
    Result.Situacao := '100'
  else if Result.Contingencia then
    Result.Situacao := 'CONT'
  else
    Result.Situacao := IntToStr(CStat);
  Result.Mensagem := Format('cStat=%d %s', [CStat, XMotivo]);
end;

function TransmitirXml(AConfig: TPDVConfig; const AContexto: TContextoPDV; const AXml: string): TRetornoSefaz;
var
  NFe: TACBrNFe;
  Nota: NotaFiscal;
begin
  Result := Default(TRetornoSefaz);
  NFe := TACBrNFe.Create(nil);
  try
    ConfigurarNFe(NFe, AConfig, AContexto, True);
    NFe.NotasFiscais.Clear;
    NFe.NotasFiscais.LoadFromString(AXml);
    if NFe.NotasFiscais.Count = 0 then
      raise EArgumentException.Create('XML da NFC-e inválido.');
    Nota := NFe.NotasFiscais.Items[0];
    Result.Chave := OnlyNumber(Nota.NFe.infNFe.ID);
    Result.QRCode := Nota.NFe.infNFeSupl.qrCode;
    Result.TpEmis := TipoEmissaoToStr(Nota.NFe.Ide.tpEmis);
    if Result.TpEmis = '1' then
      NFe.Configuracoes.Geral.FormaEmissao := teNormal;
    try
      { O XML carregado já está assinado pelo POS; Envia manda ele como está. }
      NFe.WebServices.Envia(1, True);
    except
      on E: Exception do
        Result.XMotivo := E.Message;
    end;
    Result.CStat := Nota.NFe.procNFe.cStat;
    if Result.CStat = 0 then
      Result.CStat := NFe.WebServices.Retorno.cStat;
    if (Result.CStat = 0) or (Result.CStat = 103) or (Result.CStat = 104) then
      if NFe.WebServices.Enviar.cStat > 0 then
        Result.CStat := NFe.WebServices.Enviar.cStat;
    Result.Comunicou := Result.CStat > 0;
    Result.Protocolo := Nota.NFe.procNFe.nProt;
    if Result.Protocolo = '' then
      Result.Protocolo := NFe.WebServices.Enviar.Protocolo;
    { 204 = duplicidade: a SEFAZ já tem esta chave (um envio anterior caiu antes da resposta). }
    Result.Autorizada := Nota.Confirmada or (Result.CStat in [100, 150, 204]);
    if Result.Autorizada and (Result.CStat = 204) then
    begin
      Result.CStat := 100;
      if Result.Protocolo = '' then
        Result.Protocolo := ConsultarChave(AConfig, AContexto, Result.Chave).Protocolo;
    end;
    if Result.XMotivo = '' then
      Result.XMotivo := Nota.NFe.procNFe.xMotivo;
    if Result.XMotivo = '' then
      Result.XMotivo := NFe.WebServices.Enviar.xMotivo;
    if Result.Autorizada then
      Nota.GravarXML;
  finally
    NFe.Free;
  end;
end;

function ConsultarChave(AConfig: TPDVConfig; const AContexto: TContextoPDV; const AChave: string): TRetornoSefaz;
var
  NFe: TACBrNFe;
begin
  Result := Default(TRetornoSefaz);
  Result.Chave := OnlyNumber(AChave);
  NFe := TACBrNFe.Create(nil);
  try
    ConfigurarNFe(NFe, AConfig, AContexto, True);
    NFe.Configuracoes.Geral.FormaEmissao := teNormal;
    try
      NFe.WebServices.Consulta.NFeChave := Result.Chave;
      NFe.WebServices.Consulta.Executar;
      Result.CStat := NFe.WebServices.Consulta.cStat;
      Result.XMotivo := NFe.WebServices.Consulta.XMotivo;
      Result.Protocolo := NFe.WebServices.Consulta.Protocolo;
    except
      on E: Exception do
      begin
        Result.CStat := NFe.WebServices.Consulta.cStat;
        Result.XMotivo := E.Message;
      end;
    end;
    Result.Comunicou := Result.CStat > 0;
    Result.Autorizada := Result.CStat in [100, 150];
    Result.Cancelada := Result.CStat in [101, 151, 155];
  finally
    NFe.Free;
  end;
end;

function CancelarChave(AConfig: TPDVConfig; const AContexto: TContextoPDV;
  const AChave, AProtocolo, AJustificativa: string): TRetornoSefaz;
var
  NFe: TACBrNFe;
  Just: string;
begin
  Result := Default(TRetornoSefaz);
  Result.Chave := OnlyNumber(AChave);
  Just := Trim(AJustificativa);
  if Length(Just) < 15 then
    Just := 'Cancelamento solicitado pelo PDV ' + Just;
  NFe := TACBrNFe.Create(nil);
  try
    ConfigurarNFe(NFe, AConfig, AContexto, True);
    NFe.Configuracoes.Geral.FormaEmissao := teNormal;
    try
      NFe.EventoNFe.Evento.Clear;
      with NFe.EventoNFe.Evento.New do
      begin
        InfEvento.chNFe := Result.Chave;
        InfEvento.CNPJ := SoNumeros(AContexto.Parametros.CpfCnpj);
        InfEvento.dhEvento := Now;
        InfEvento.tpEvento := teCancelamento;
        InfEvento.detEvento.xJust := Copy(Just, 1, 255);
        InfEvento.detEvento.nProt := Trim(AProtocolo);
      end;
      NFe.EnviarEvento(1);
      if NFe.WebServices.EnvEvento.EventoRetorno.retEvento.Count > 0 then
      begin
        Result.CStat := NFe.WebServices.EnvEvento.EventoRetorno.retEvento.Items[0].RetInfEvento.cStat;
        Result.XMotivo := NFe.WebServices.EnvEvento.EventoRetorno.retEvento.Items[0].RetInfEvento.xMotivo;
        Result.Protocolo := NFe.WebServices.EnvEvento.EventoRetorno.retEvento.Items[0].RetInfEvento.nProt;
      end
      else
      begin
        Result.CStat := NFe.WebServices.EnvEvento.cStat;
        Result.XMotivo := NFe.WebServices.EnvEvento.xMotivo;
      end;
    except
      on E: Exception do
      begin
        if Result.CStat = 0 then
          Result.CStat := NFe.WebServices.EnvEvento.cStat;
        Result.XMotivo := E.Message;
      end;
    end;
    Result.Comunicou := Result.CStat > 0;
    { 135 registrado; 155 fora do prazo, mas registrado; 573 duplicidade de evento = já cancelada. }
    { 573 > 255: nao cabe em set de Byte do operador "in". }
    Result.Cancelada := (Result.CStat = 135) or (Result.CStat = 155) or (Result.CStat = 573);
  finally
    NFe.Free;
  end;
end;

end.
