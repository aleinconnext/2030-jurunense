unit uApi.Danfe;

(* DANFE NFC-e em formato de impressão para a térmica do smart POS.

  O servidor não imprime: monta as linhas (32 colunas, bobina de 58 mm) e o texto do QR Code, e o app
  manda para a impressora do POS (PosDigital da Getnet). Conteúdo na mesma ordem do DANFE de bobina do
  PDV Windows (uPDV.UI.Danfe) e do leiaute do Manual de Padrões Técnicos do DANFE NFC-e.

  Formato:
  { "colunas": 32,
    "linhas": [ {"tipo":"texto","texto":"...","alinhamento":"centro|esquerda|direita","tamanho":"normal|pequeno|grande"},
                {"tipo":"linha"},
                {"tipo":"qrcode","texto":"<conteúdo do QR>","modulos":["0011..","1100.."]} ] }
  "modulos" é a matriz do QR Code já calculada aqui (ACBrDelphiZXingQRCode, o mesmo do DANFE Windows):
  uma string por linha, '1' = módulo preto. O app só desenha os quadrados, sem biblioteca de QR. *)

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.IOUtils, System.Math,
  ACBrDelphiZXingQRCode,
  uPDV.Tipos, uPDV.Venda;

const
  COLUNAS_BOBINA = 32;

type
  TDanfeBuilder = class
  private
    FLinhas: TJSONArray;
    procedure Texto(const ATexto: string; const AAlinhamento: string = 'esquerda';
      const ATamanho: string = 'normal');
    procedure Centro(const ATexto: string);
    procedure Par(const AEsquerda, ADireita: string);
    procedure Linha;
    procedure QrCode(const ATexto: string);
    class function Valor(AValor: Currency): string; static;
    class function UrlConsultaDoXml(const AXmlPath: string): string; static;
    class function ChaveFormatada(const AChave: string): string; static;
  public
    { Monta o DANFE da venda já finalizada. ANumNota = NFSAID.NUMNOTA (= número da NFC-e). }
    class function Montar(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
      ANumNota: Integer; const ANFCe: TResultadoNFCe; ATroco: Currency): TJSONObject; static;
    { Comprovante não fiscal (sangria, suprimento, fim do dia, venda assistida). }
    class function Comprovante(const AContexto: TContextoPDV; const ATitulo: string;
      const ALinhas: array of string): TJSONObject; static;
  end;

implementation

procedure TDanfeBuilder.Texto(const ATexto, AAlinhamento, ATamanho: string);
var
  O: TJSONObject;
begin
  O := TJSONObject.Create;
  O.AddPair('tipo', 'texto');
  O.AddPair('texto', ATexto);
  O.AddPair('alinhamento', AAlinhamento);
  O.AddPair('tamanho', ATamanho);
  FLinhas.AddElement(O);
end;

procedure TDanfeBuilder.Centro(const ATexto: string);
begin
  Texto(ATexto, 'centro');
end;

procedure TDanfeBuilder.Par(const AEsquerda, ADireita: string);
var
  Esq: string;
  Espacos: Integer;
begin
  Esq := Copy(AEsquerda, 1, Max(1, COLUNAS_BOBINA - Length(ADireita) - 1));
  Espacos := Max(1, COLUNAS_BOBINA - Length(Esq) - Length(ADireita));
  Texto(Esq + StringOfChar(' ', Espacos) + ADireita);
end;

procedure TDanfeBuilder.Linha;
var
  O: TJSONObject;
begin
  O := TJSONObject.Create;
  O.AddPair('tipo', 'linha');
  FLinhas.AddElement(O);
end;

procedure TDanfeBuilder.QrCode(const ATexto: string);
var
  O: TJSONObject;
  Mods: TJSONArray;
  QR: TDelphiZXingQRCode;
  R, C: Integer;
  Linha: string;
begin
  O := TJSONObject.Create;
  O.AddPair('tipo', 'qrcode');
  O.AddPair('texto', ATexto);
  Mods := TJSONArray.Create;
  O.AddPair('modulos', Mods);
  QR := TDelphiZXingQRCode.Create;
  try
    { Encoding/QuietZone antes de Data: senão Clear zera o conteúdo e o QR sai vazio. }
    QR.Encoding := qrUTF8BOM;
    QR.QuietZone := 2;
    QR.Data := ATexto;
    QR.Update;
    for R := 0 to QR.Rows - 1 do
    begin
      Linha := '';
      for C := 0 to QR.Columns - 1 do
        if QR.IsBlack[R, C] then
          Linha := Linha + '1'
        else
          Linha := Linha + '0';
      Mods.Add(Linha);
    end;
  finally
    QR.Free;
  end;
  FLinhas.AddElement(O);
end;

class function TDanfeBuilder.Valor(AValor: Currency): string;
begin
  Result := FormatFloat('#,##0.00', AValor);
end;

class function TDanfeBuilder.ChaveFormatada(const AChave: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(AChave) do
  begin
    Result := Result + AChave[I];
    if (I mod 4 = 0) and (I < Length(AChave)) then
      Result := Result + ' ';
  end;
end;

class function TDanfeBuilder.UrlConsultaDoXml(const AXmlPath: string): string;
var
  Xml: string;
  Ini, Fim: Integer;
begin
  { <infNFeSupl><qrCode>..</qrCode><urlChave>..</urlChave></infNFeSupl> do XML autorizado. }
  Result := '';
  if (AXmlPath = '') or not TFile.Exists(AXmlPath) then
    Exit;
  Xml := TFile.ReadAllText(AXmlPath, TEncoding.UTF8);
  Ini := Pos('<urlChave>', Xml);
  if Ini = 0 then
    Exit;
  Inc(Ini, Length('<urlChave>'));
  Fim := Pos('</urlChave>', Xml, Ini);
  if Fim > Ini then
    Result := Trim(Copy(Xml, Ini, Fim - Ini));
end;

class function TDanfeBuilder.Montar(const AContexto: TContextoPDV; const AVenda: TVendaBalcao;
  ANumNota: Integer; const ANFCe: TResultadoNFCe; ATroco: Currency): TJSONObject;
var
  B: TDanfeBuilder;
  P: TParametrosPDV;
  It: TItemVenda;
  Pg: TPagamentoVenda;
  Seq: Integer;
  QtTotal: Double;
  Tributos: Currency;
  Url: string;
begin
  P := AContexto.Parametros;
  B := TDanfeBuilder.Create;
  try
    B.FLinhas := TJSONArray.Create;
    try
      { Divisão I: emitente. }
      B.Centro(P.Empresa);
      B.Centro('CNPJ ' + P.CpfCnpj + '  IE ' + P.IE);
      B.Centro(Trim(P.Endereco + ', ' + P.Numero));
      B.Centro(Trim(P.Bairro + ' - ' + P.Cidade + ' - ' + P.Estado));
      B.Linha;
      { Divisão II: identificação do DANFE. }
      B.Centro('DANFE NFC-e - Documento Auxiliar');
      B.Centro('da Nota Fiscal de Consumidor');
      B.Centro('Eletrônica');
      if ANFCe.Contingencia then
      begin
        B.Linha;
        B.Texto('EMITIDA EM CONTINGÊNCIA', 'centro', 'grande');
        B.Centro('Pendente de autorização');
      end;
      B.Linha;
      { Divisão III: itens. }
      B.Texto('#  CÓDIGO  DESCRIÇÃO', 'esquerda', 'pequeno');
      B.Texto('QTD UN x VL UNIT          VL TOTAL', 'esquerda', 'pequeno');
      Seq := 0;
      QtTotal := 0;
      Tributos := 0;
      for It in AVenda.Itens do
      begin
        Inc(Seq);
        QtTotal := QtTotal + It.Qtde;
        Tributos := Tributos + It.VlTributos;
        B.Texto(Format('%.3d %d %s', [Seq, It.Produto.CodProd, It.Produto.Descricao]));
        B.Par(Format('%s %s x %s', [FormatFloat('0.###', It.Qtde), It.Produto.Unidade,
          Valor(It.Produto.PVenda)]), Valor(It.Total));
      end;
      B.Linha;
      { Divisão IV: totais e pagamento. }
      B.Par('Qtde. total de itens', FormatFloat('0.###', QtTotal));
      B.Par('Valor total R$', Valor(AVenda.SubtotalItens));
      if AVenda.VlDesconto > 0 then
        B.Par('Desconto R$', '-' + Valor(AVenda.VlDesconto));
      if AVenda.VlFrete > 0 then
        B.Par('Frete R$', Valor(AVenda.VlFrete));
      if AVenda.VlDespesas > 0 then
        B.Par('Outras despesas R$', Valor(AVenda.VlDespesas));
      B.Par('Valor a pagar R$', Valor(AVenda.Total));
      B.Par('FORMA PAGAMENTO', 'VALOR PAGO R$');
      for Pg in AVenda.Pagamentos do
        B.Par(Pg.Descricao, Valor(Pg.ValorEntregue));
      if ATroco > 0 then
        B.Par('Troco R$', Valor(ATroco));
      B.Linha;
      { Divisão V: consulta. }
      B.Centro('Consulte pela Chave de Acesso em');
      Url := UrlConsultaDoXml(ANFCe.XmlPath);
      if Url = '' then
        Url := 'portal da SEFAZ-PA';
      B.Centro(Url);
      B.Texto(ChaveFormatada(ANFCe.Chave), 'centro', 'pequeno');
      B.Linha;
      { Divisão VI: consumidor. }
      if AVenda.Consumidor.Informado and (AVenda.Consumidor.CgcEnt <> '') then
        B.Centro('CONSUMIDOR - CPF ' + AVenda.Consumidor.CgcEnt)
      else
        B.Centro('CONSUMIDOR NÃO IDENTIFICADO');
      { Divisão VII: identificação da NFC-e. }
      B.Centro(Format('NFC-e nº %d  Série %s', [ANumNota, P.Serie]));
      B.Centro(FormatDateTime('dd/mm/yyyy hh:nn:ss', Now));
      if not ANFCe.Contingencia and (ANFCe.Protocolo <> '') then
        B.Centro('Protocolo de autorização ' + ANFCe.Protocolo);
      { Divisão VIII: QR Code. }
      if ANFCe.QRCode <> '' then
        B.QrCode(ANFCe.QRCode);
      { Lei 12.741 (tributos aproximados). }
      B.Centro('Tributos totais incidentes');
      B.Centro('(Lei 12.741/2012) R$ ' + Valor(Tributos));
      B.Centro(Format('Caixa %d - Operador %d', [P.NumCx, AContexto.Operador.CodFunc]));

      Result := TJSONObject.Create;
      Result.AddPair('colunas', TJSONNumber.Create(COLUNAS_BOBINA));
      Result.AddPair('linhas', B.FLinhas);
      B.FLinhas := nil;
    except
      B.FLinhas.Free;
      raise;
    end;
  finally
    B.Free;
  end;
end;

class function TDanfeBuilder.Comprovante(const AContexto: TContextoPDV; const ATitulo: string;
  const ALinhas: array of string): TJSONObject;
var
  B: TDanfeBuilder;
  S: string;
begin
  B := TDanfeBuilder.Create;
  try
    B.FLinhas := TJSONArray.Create;
    B.Centro(AContexto.Parametros.Empresa);
    B.Centro('COMPROVANTE NÃO FISCAL');
    B.Texto(ATitulo, 'centro', 'grande');
    B.Linha;
    for S in ALinhas do
      B.Texto(S);
    B.Linha;
    B.Centro(FormatDateTime('dd/mm/yyyy hh:nn:ss', Now));
    B.Centro(Format('Caixa %d - Operador %d', [AContexto.Parametros.NumCx, AContexto.Operador.CodFunc]));
    Result := TJSONObject.Create;
    Result.AddPair('colunas', TJSONNumber.Create(COLUNAS_BOBINA));
    Result.AddPair('linhas', B.FLinhas);
    B.FLinhas := nil;
  finally
    B.FLinhas.Free;
    B.Free;
  end;
end;

end.
