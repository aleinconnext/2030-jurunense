unit uPDV.Repo.Produtos;

{ Consultas de produto do banco local (Firebird) usadas pelas telas de pesquisa:
  - P  Localizar Produto (frm00102 do 2030): SQL montada no Edit1KeyDown/edDESCRICAOKeyDown do Tfrm00102,
       com a tributação por UF (PCTABTRIB) quando PARAMETRO.USATRIBUTACAOPORUF = 'S' ou pela região (TABPR).
  - C  pesquisa de preço (frm00100): SQL do Tfrm00001.prc_BuscaPrecoEncontrado (qryBuscaPreco), primeiro
       pelo código de barras e depois pelo código do produto.
  Preço mostrado = oferta vigente (EMBALAGEM.POFERTA entre DTOFERTAINI e DTOFERTAFIM) ou EMBALAGEM.PVENDA,
  como os OnCalcFields das duas telas. A promoção de PCPRECOPROM (TPCPrecoProm_FB_BLL) ainda não entra,
  igual à tela de venda. }

interface

uses
  System.SysUtils, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client, uPDV.Conexoes;

type
  { Linha da grade do Localizar Produto (colunas do DBGrid1 do frm00102). }
  TProdutoPesquisa = record
    CodProd: Integer;
    CodBarra: Double;
    Descricao: string;
    Embalagem: string;
    Unidade: string;
    PVenda: Currency;
    Marca: string;
    QtUnitCx: Double;
    Aliquota: string;
  end;
  TProdutosPesquisa = TArray<TProdutoPesquisa>;

  { Parâmetros do PARAMETRO usados pela pesquisa. }
  TFiltroLocalizarProduto = record
    CodFilial: string;
    UsaTributacaoPorUF: Boolean; // PARAMETRO.USATRIBUTACAOPORUF
    UFDestino: string;           // PARAMETRO.ESTADO (caixa NFC-e)
    NumRegiao: Integer;          // fnpRegiao da tela
    Descricao: string;           // edDESCRICAO
    CodProd: string;             // Edit1
  end;

  { Campos do qryBuscaPreco do frm00001, mostrados no frm00100. }
  TPrecoProduto = record
    CodProd: Integer;
    Descricao: string;
    Embalagem: string;
    Unidade: string;
    QtUnitCx: Double;
    PVenda: Currency;
    DirFotoProd: string;
  end;

  TParametrosPesquisa = record
    PesquisaProduto: string;       // PARAMETRO.PESQUISAPRODUTO ('N' bloqueia a tecla P)
    PermitePesquisaPreco: string;  // PARAMETRO.PERMITIPESQUISAPRECO ('N' bloqueia a tecla C)
    UsaTributacaoPorUF: Boolean;
    NumRegiaoTributacao: Integer;
  end;

  TRepoProdutos = class
  private
    FConexoes: TConexoes;
  public
    constructor Create(AConexoes: TConexoes);
    function ParametrosPesquisa: TParametrosPesquisa;
    function Localizar(const AFiltro: TFiltroLocalizarProduto): TProdutosPesquisa;
    function BuscarPreco(const ACodigo, ACodFilial: string; out APreco: TPrecoProduto): Boolean;
  end;

implementation

const
  SQL_PARAMETROS =
    'SELECT PESQUISAPRODUTO, PERMITIPESQUISAPRECO, USATRIBUTACAOPORUF, NUMREGIAOTRIBUTACAO FROM PARAMETRO';

  { Tfrm00102.Edit1KeyDown (fontes\analise\Unt00102.asm.txt, 0x2C7EBC4). }
  SQL_LOCALIZAR_INICIO =
    'SELECT EMBALAGEM.CODBARRA, PRODUTO.CODPROD ' +
    '     , CASE  ' +
    '         WHEN COALESCE(PRODUTO.INFORMACOESTECNICAS, '''') = '''' THEN PRODUTO.DESCRICAO ' +
    '         ELSE PRODUTO.DESCRICAO || '' - '' ||  PRODUTO.INFORMACOESTECNICAS ' +
    '       END DESCRICAO ' +
    '     , EMBALAGEM.EMBALAGEM, EMBALAGEM.UNIDADE, EMBALAGEM.POFERTA, EMBALAGEM.DTOFERTAINI, EMBALAGEM.DTOFERTAFIM,' +
    '       TRIBUTACAO.CODTRIBUT CODST,' +
    '       EMBALAGEM.PVENDA PVENDALOJA, ESTOQUE.QTESTGER, PRODUTO.QTUNITCX, TRIBUTACAO.OBSTRIBUT ALIQUOTA, PRODUTO.MARCA,' +
    '       PRODUTO.NBM, ' +
    'PRODUTO.CODCEST, PRODUTO.CODMSGCEST, PRODUTO.MSGCEST ' +
    '   , PRODUTO.CODPRODPRINC ' +
    'FROM PRODUTO, ESTOQUE, EMBALAGEM, TRIBUTACAO ';

  { Tfrm00001.prc_BuscaPrecoEncontrado (0x2DAADB0): por código de barras e, se não achar, pelo código. }
  SQL_PRECO =
    'SELECT PRODUTO.CODPROD, PRODUTO.DESCRICAO, EMBALAGEM.EMBALAGEM, PRODUTO.CODPRODPRINC,' +
    'EMBALAGEM.POFERTA, EMBALAGEM.DTOFERTAINI, EMBALAGEM.DTOFERTAFIM,' +
    'EMBALAGEM.PRECOREVISTA, EMBALAGEM.DTVALPREVISTA,' +
    'EMBALAGEM.UNIDADE, EMBALAGEM.PVENDA PVENDALOJA, PRODUTO.QTUNITCX, ' +
    'PRODUTO.DIRFOTOPROD ' +
    'FROM PRODUTO, ESTOQUE, EMBALAGEM ' +
    'WHERE PRODUTO.CODPROD = ESTOQUE.CODPROD' +
    '  AND PRODUTO.DTEXCLUSAO IS NULL' +
    '  AND ESTOQUE.CODFILIAL = :CODFILIAL' +
    '  AND PRODUTO.CODPROD = EMBALAGEM.CODPROD';
  PRECO_POR_BARRA = '  AND EMBALAGEM.CODBARRA = :CODBARRA';
  PRECO_POR_CODIGO = '  AND EMBALAGEM.CODPROD = :CODBARRA';

{ OnCalcFields (qryPRODUTOCalcFields / qryBuscaPrecoCalcFields): oferta vigente ou preço da embalagem. }
function PrecoVigente(Q: TFDQuery): Currency;
var
  Hoje: TDateTime;
begin
  Result := Q.FieldByName('PVENDALOJA').AsCurrency;
  Hoje := Date;
  if (Q.FieldByName('POFERTA').AsCurrency > 0) and (not Q.FieldByName('DTOFERTAINI').IsNull)
    and (not Q.FieldByName('DTOFERTAFIM').IsNull)
    and (Trunc(Q.FieldByName('DTOFERTAINI').AsDateTime) <= Hoje)
    and (Trunc(Q.FieldByName('DTOFERTAFIM').AsDateTime) >= Hoje) then
    Result := Q.FieldByName('POFERTA').AsCurrency;
end;

constructor TRepoProdutos.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

function TRepoProdutos.ParametrosPesquisa: TParametrosPesquisa;
var
  Q: TFDQuery;
begin
  Result := Default(TParametrosPesquisa);
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_PARAMETROS;
    Q.Open;
    if Q.IsEmpty then
      Exit;
    Result.PesquisaProduto := UpperCase(Trim(Q.FieldByName('PESQUISAPRODUTO').AsString));
    Result.PermitePesquisaPreco := UpperCase(Trim(Q.FieldByName('PERMITIPESQUISAPRECO').AsString));
    Result.UsaTributacaoPorUF := UpperCase(Trim(Q.FieldByName('USATRIBUTACAOPORUF').AsString)) = 'S';
    Result.NumRegiaoTributacao := Q.FieldByName('NUMREGIAOTRIBUTACAO').AsInteger;
  finally
    Q.Free;
  end;
end;

function TRepoProdutos.Localizar(const AFiltro: TFiltroLocalizarProduto): TProdutosPesquisa;
var
  Q: TFDQuery;
  S: TStringBuilder;
  P: TProdutoPesquisa;
  CodProd: Int64;
begin
  Result := nil;
  Q := FConexoes.NovaQueryLocal;
  S := TStringBuilder.Create(SQL_LOCALIZAR_INICIO);
  try
    if AFiltro.UsaTributacaoPorUF then
      S.Append(',PCTABTRIB ')
    else
      S.Append(',TABPR ');
    S.Append('WHERE (PRODUTO.CODPROD = ESTOQUE.CODPROD)');
    S.Append('  AND (ESTOQUE.CODFILIAL = :CODFILIAL)');
    S.Append('  AND (PRODUTO.DTEXCLUSAO IS NULL)');
    if AFiltro.UsaTributacaoPorUF then
    begin
      S.Append(' AND (PCTABTRIB.CODST = TRIBUTACAO.CODTRIBUT)');
      S.Append(' AND (PCTABTRIB.CODPROD = PRODUTO.CODPROD) ');
      S.Append(' AND (PCTABTRIB.CODFILIALNF = :CODFILIALNF) ');
      S.Append(' AND (PCTABTRIB.UFDESTINO = :UFDESTINO)');
    end
    else
    begin
      S.Append('  AND (PRODUTO.CODPROD = TABPR.CODPROD)');
      S.Append('  AND (TABPR.NUMREGIAO = :NUMREGIAO)');
      S.Append('  AND (TABPR.CODST = TRIBUTACAO.CODTRIBUT)');
    end;
    S.Append('  AND (PRODUTO.CODPROD = EMBALAGEM.CODPROD)');
    if AFiltro.Descricao <> '' then
      S.Append('  AND UPPER(PRODUTO.DESCRICAO || '' - ''|| COALESCE(PRODUTO.INFORMACOESTECNICAS, '''')) ' +
        'LIKE UPPER(:DESCRICAO)');
    if TryStrToInt64(Trim(AFiltro.CodProd), CodProd) then
      S.Append('  AND PRODUTO.CODPROD =:CODPROD');
    S.Append(' ORDER BY PRODUTO.DESCRICAO');

    Q.SQL.Text := S.ToString;
    Q.ParamByName('CODFILIAL').AsString := AFiltro.CodFilial;
    if AFiltro.UsaTributacaoPorUF then
    begin
      Q.ParamByName('CODFILIALNF').AsString := AFiltro.CodFilial;
      Q.ParamByName('UFDESTINO').AsString := AFiltro.UFDestino;
    end
    else
      Q.ParamByName('NUMREGIAO').AsInteger := AFiltro.NumRegiao;
    if AFiltro.Descricao <> '' then
      Q.ParamByName('DESCRICAO').AsString := AFiltro.Descricao + '%';
    if Q.FindParam('CODPROD') <> nil then
      Q.ParamByName('CODPROD').AsFloat := CodProd;
    Q.Open;
    while not Q.Eof do
    begin
      P.CodProd := Q.FieldByName('CODPROD').AsInteger;
      P.CodBarra := Q.FieldByName('CODBARRA').AsFloat;
      { qryPRODUTODESCRICAO tem Size = 150: a grade mostra só os 150 primeiros caracteres, em uma linha. }
      P.Descricao := Copy(Trim(StringReplace(StringReplace(Q.FieldByName('DESCRICAO').AsString, #13, ' ',
        [rfReplaceAll]), #10, ' ', [rfReplaceAll])), 1, 150);
      P.Embalagem := Trim(Q.FieldByName('EMBALAGEM').AsString);
      P.Unidade := Trim(Q.FieldByName('UNIDADE').AsString);
      P.PVenda := PrecoVigente(Q);
      P.Marca := Trim(Q.FieldByName('MARCA').AsString);
      P.QtUnitCx := Q.FieldByName('QTUNITCX').AsFloat;
      P.Aliquota := Trim(Q.FieldByName('ALIQUOTA').AsString);
      Result := Result + [P];
      Q.Next;
    end;
  finally
    S.Free;
    Q.Free;
  end;
end;

function TRepoProdutos.BuscarPreco(const ACodigo, ACodFilial: string; out APreco: TPrecoProduto): Boolean;

  function Abrir(Q: TFDQuery; const AFiltro: string; ACodigo: Double): Boolean;
  begin
    Q.Close;
    Q.SQL.Text := SQL_PRECO + AFiltro;
    Q.ParamByName('CODFILIAL').AsString := ACodFilial;
    Q.ParamByName('CODBARRA').AsFloat := ACodigo;
    Q.Open;
    Result := not Q.IsEmpty;
  end;

var
  Q: TFDQuery;
  Codigo: Int64;
begin
  APreco := Default(TPrecoProduto);
  Result := False;
  if not TryStrToInt64(Trim(ACodigo), Codigo) or (Codigo <= 0) then
    Exit;
  Q := FConexoes.NovaQueryLocal;
  try
    Result := Abrir(Q, PRECO_POR_BARRA, Codigo) or Abrir(Q, PRECO_POR_CODIGO, Codigo);
    if Result then
    begin
      APreco.CodProd := Q.FieldByName('CODPROD').AsInteger;
      APreco.Descricao := Trim(Q.FieldByName('DESCRICAO').AsString);
      APreco.Embalagem := Trim(Q.FieldByName('EMBALAGEM').AsString);
      APreco.Unidade := Trim(Q.FieldByName('UNIDADE').AsString);
      APreco.QtUnitCx := Q.FieldByName('QTUNITCX').AsFloat;
      APreco.PVenda := PrecoVigente(Q);
      APreco.DirFotoProd := Trim(Q.FieldByName('DIRFOTOPROD').AsString);
    end;
  finally
    Q.Free;
  end;
end;

end.
