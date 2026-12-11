unit uPDV.Repo.Cadastros;

{ Cadastros do banco local (Firebird, TSD_DADOS.GDB) usados na tela de venda. Funciona sem o WinThor.

  SQLs copiadas do frm00001 do 2030 (qryPRODUTO, qryPLANOPAGTO, qryCLIENTE, qryRCA, qryCOBRANCA),
  reduzidas às colunas que a tela usa. }

interface

uses
  System.SysUtils, System.DateUtils, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Tipos, uPDV.Venda, uPDV.Conexoes;

type
  TPlanoPagto = record
    CodPlPag: Integer;
    Descricao: string;
    NumDias: Integer;
  end;
  TPlanosPagto = TArray<TPlanoPagto>;

  TClienteVenda = record
    CodCli: Integer;
    Cliente: string;
    CpfCnpj: string;
    VlDisp: Currency;
    CodPlPag: Integer;
    CodCob: string;
    CodVend: Integer;
    NumRegiao: Integer;
    CodPraca: Integer;
    Bloqueado: Boolean;
  end;

  TCobranca = record
    CodCob: string;
    Descricao: string;
    CodCobSefaz: string;
    Cartao: Boolean;
    CarteiraDigital: Boolean;
    NomeCarteiraDigital: string;
  end;
  TCobrancas = TArray<TCobranca>;

  TRepoCadastros = class
  private
    FConexoes: TConexoes;
    function LerProduto(Q: TFDQuery): TProdutoVenda;
  public
    constructor Create(AConexoes: TConexoes);
    { Busca pelo código de barras (numérico); se não achar e o texto for um número curto, tenta pelo código do produto. }
    function BuscarProduto(const ACodigo, ACodFilial: string; ANumRegiao: Integer;
      out AProduto: TProdutoVenda): Boolean;
    { Quando BuscarProduto=False: explica se o código existe mas falta estoque/TABPR/tributação. }
    function MotivoProdutoNaoEncontrado(const ACodigo, ACodFilial: string;
      ANumRegiao: Integer): string;
    function ListarPlanos: TPlanosPagto;
    function BuscarCliente(ACodCli: Integer; out ACliente: TClienteVenda): Boolean;
    function NomeVendedor(ACodVend: Integer): string;
    function DescricaoCobranca(const ACodCob: string): string;
    function BuscarCobranca(const ACodCob: string; out ACobranca: TCobranca): Boolean;
    function ListarCobrancas: TCobrancas;
    { Supervisor do vendedor (EMPREGADO.CODSUP), gravado em NFSAID.CODSUP e CRECEBER.CODSUP. }
    function SupervisorDoVendedor(ACodVend: Integer): Integer;
    { Região de preço padrão: PARAMETRO.NUMREGIAOTRIBUTACAO; se vazio, a menor região da TABPR. }
    function RegiaoPadrao: Integer;
  end;

implementation

const
  { Além do que a tela mostra, traz custos (ESTOQUE) e tributação (TABPR/TRIBUTACAO), que o 2030 grava em SAIDAI. }
  CAMPOS_PRODUTO =
    'SELECT PRODUTO.CODPROD, PRODUTO.DESCRICAO, EMBALAGEM.CODBARRA, EMBALAGEM.EMBALAGEM, ' +
    '       EMBALAGEM.UNIDADE, EMBALAGEM.QTUNIT, EMBALAGEM.PVENDA, EMBALAGEM.POFERTA, ' +
    '       EMBALAGEM.DTOFERTAINI, EMBALAGEM.DTOFERTAFIM, PRODUTO.ACEITAVENDAFRACAO, PRODUTO.PROIBIDAVENDA, ' +
    '       ESTOQUE.CUSTOCONT, ESTOQUE.CUSTOREAL, ESTOQUE.CUSTOFIN, ESTOQUE.CUSTOREP, ESTOQUE.CUSTOULTENT, ' +
    '       TABPR.CODST, TRIBUTACAO.SITTRIBUT, TRIBUTACAO.ALIQICMS, TRIBUTACAO.ALIQICMS1, TRIBUTACAO.ALIQICMS2, ' +
    '       TRIBUTACAO.PERBASERED, TRIBUTACAO.CODFISCALEST, TRIBUTACAO.CODICMTAB, TRIBUTACAO.PERCTRIBUTOS, ' +
    '       TRIBUTACAO.CODECFREDUZIDO, TRIBUTACAO.IVA, TRIBUTACAO.PAUTA, TRIBUTACAO.PERCBASEREDST, ' +
    '       TRIBUTACAO.PERDESCCUSTO, PRODUTO.PESO, PRODUTO.VOLUME, PRODUTO.NBM, PRODUTO.CODCEST, ' +
    '       PRODUTO.PERPIS, PRODUTO.PERCOFINS, PRODUTO.CODSITTRIBPISCOFINS, PRODUTO.PCOMREP1 ' +
    '  FROM PRODUTO, ESTOQUE, TRIBUTACAO, EMBALAGEM, TABPR ' +
    ' WHERE PRODUTO.CODPROD = ESTOQUE.CODPROD ' +
    '   AND ESTOQUE.CODFILIAL = :CODFILIAL ' +
    '   AND PRODUTO.DTEXCLUSAO IS NULL ' +
    '   AND PRODUTO.CODPROD = EMBALAGEM.CODPROD ' +
    '   AND PRODUTO.CODPROD = TABPR.CODPROD ' +
    '   AND TABPR.NUMREGIAO = :NUMREGIAO ' +
    '   AND TABPR.CODST = TRIBUTACAO.CODTRIBUT ' +
    '   AND COALESCE(EMBALAGEM.EXCLUIDO, ''N'') <> ''S'' ';

  SQL_PRODUTO_BARRA = CAMPOS_PRODUTO + '   AND EMBALAGEM.CODBARRA = :CODIGO ORDER BY EMBALAGEM.QTUNIT';
  SQL_PRODUTO_COD   = CAMPOS_PRODUTO + '   AND PRODUTO.CODPROD = :CODIGO ORDER BY EMBALAGEM.QTUNIT';

  SQL_PLANOS =
    'SELECT CODPLPAG, DESCRICAO, NUMDIAS FROM PLANOPAGTO ' +
    ' WHERE CODPLPAG <> -1 AND COALESCE(TIPOPRAZO, '''') <> ''G'' ORDER BY CODPLPAG';

  SQL_CLIENTE =
    'SELECT CODCLI, CLIENTE, CPFCNPJ, VLDISP, CODPLPAG, CODCOB, CODVEND, NUMREGIAO, CODPRACA, BLOQ ' +
    '  FROM CLIENTE WHERE CODCLI = :CODCLI';

  SQL_RCA =
    'SELECT NOME FROM EMPREGADO WHERE CODVEND = :CODVEND AND CODVEND > 0 ' +
    '   AND COALESCE(SITUACAO_RCA, ''A'') = ''A''';

  SQL_COBRANCA = 'SELECT DESCRICAO FROM COBRANCA WHERE CODCOB = :CODCOB';
  SQL_COBRANCA_DADOS =
    'SELECT CODCOB, DESCRICAO, CODCOBSEFAZ, CARTAO, ' +
    '       COALESCE(CARTEIRADIGITAL, ''N'') CARTEIRADIGITAL, NOMECARTEIRADIGITAL ' +
    '  FROM COBRANCA';
  SQL_SUPERVISOR = 'SELECT CODSUP FROM EMPREGADO WHERE CODVEND = :CODVEND AND CODVEND > 0';

  SQL_REGIAO_PARAM = 'SELECT NUMREGIAOTRIBUTACAO FROM PARAMETRO';
  SQL_REGIAO_TABPR = 'SELECT MIN(NUMREGIAO) FROM TABPR';

constructor TRepoCadastros.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

{ Tributação do item como o 2030 grava em SAIDAI: na venda real conferida, CODST 5 (SITTRIBUT 00) gravou
  PERICM 19, CODECF '1900' e CFOP 5102; CODST 6 (SITTRIBUT 60, ST) gravou PERICM 0, CODECF 'FF' e CFOP 5405. }
procedure LerTributacao(Q: TFDQuery; var P: TProdutoVenda);
var
  Sit: string;
begin
  P.CodSt := Q.FieldByName('CODST').AsInteger;
  Sit := Trim(Q.FieldByName('SITTRIBUT').AsString);
  if Length(Sit) > 2 then
    Sit := Copy(Sit, Length(Sit) - 1, 2);
  P.SitTribut := Sit;
  P.PerBaseRed := Q.FieldByName('PERBASERED').AsFloat;
  if (Sit = '00') or (Sit = '20') or (Sit = '') then
  begin
    P.PerIcm := Q.FieldByName('ALIQICMS').AsFloat;
    if P.PerIcm <= 0 then
      P.PerIcm := Q.FieldByName('ALIQICMS1').AsFloat;
  end
  else
    P.PerIcm := 0;
  if Sit <> '20' then
    P.PerBaseRed := 0;
  P.CodFiscal := Q.FieldByName('CODFISCALEST').AsInteger;
  P.CodIcmTab := Q.FieldByName('CODICMTAB').AsFloat;
  P.PercTributos := Q.FieldByName('PERCTRIBUTOS').AsFloat;
  if P.PercTributos <= 0 then
    P.PercTributos := P.CodIcmTab;
  P.CodEcf := Trim(Q.FieldByName('CODECFREDUZIDO').AsString);
  if P.CodEcf = '' then
  begin
    if P.PerIcm > 0 then
      P.CodEcf := FormatFloat('0000', P.PerIcm * 100)
    else
      P.CodEcf := 'FF';
  end;
  P.Iva := Q.FieldByName('IVA').AsFloat;
  P.AliqIcms1 := Q.FieldByName('ALIQICMS1').AsFloat;
  P.AliqIcms2 := Q.FieldByName('ALIQICMS2').AsFloat;
  P.Pauta := Q.FieldByName('PAUTA').AsFloat;
  P.PercBaseRedSt := Q.FieldByName('PERCBASEREDST').AsFloat;
  P.PerDescCusto := Q.FieldByName('PERDESCCUSTO').AsFloat;
end;

function TRepoCadastros.LerProduto(Q: TFDQuery): TProdutoVenda;
var
  Hoje: TDateTime;
  POferta: Currency;
begin
  Result := Default(TProdutoVenda);
  Result.CodProd := Q.FieldByName('CODPROD').AsInteger;
  Result.Descricao := Trim(Q.FieldByName('DESCRICAO').AsString);
  Result.CodBarra := FormatFloat('0', Q.FieldByName('CODBARRA').AsFloat); // CODBARRA é DOUBLE PRECISION
  Result.Embalagem := Trim(Q.FieldByName('EMBALAGEM').AsString);
  Result.Unidade := Trim(Q.FieldByName('UNIDADE').AsString);
  Result.QtUnit := Q.FieldByName('QTUNIT').AsFloat;
  Result.PVenda := Q.FieldByName('PVENDA').AsCurrency;
  Result.CodBarraNum := Q.FieldByName('CODBARRA').AsFloat;
  Result.PTabela := Q.FieldByName('PVENDA').AsCurrency;
  Result.AceitaFracao := UpperCase(Trim(Q.FieldByName('ACEITAVENDAFRACAO').AsString)) = 'S';
  Result.ProibidaVenda := UpperCase(Trim(Q.FieldByName('PROIBIDAVENDA').AsString)) = 'S';

  Result.CustoCont := Q.FieldByName('CUSTOCONT').AsFloat;
  Result.CustoReal := Q.FieldByName('CUSTOREAL').AsFloat;
  Result.CustoFin := Q.FieldByName('CUSTOFIN').AsFloat;
  Result.CustoRep := Q.FieldByName('CUSTOREP').AsFloat;
  Result.CustoUltEnt := Q.FieldByName('CUSTOULTENT').AsFloat;
  LerTributacao(Q, Result);
  Result.Peso := Q.FieldByName('PESO').AsFloat;
  Result.Volume := Q.FieldByName('VOLUME').AsFloat;
  Result.Ncm := Trim(Q.FieldByName('NBM').AsString);
  Result.CodCest := Trim(Q.FieldByName('CODCEST').AsString);
  Result.PerPis := Q.FieldByName('PERPIS').AsFloat;
  Result.PerCofins := Q.FieldByName('PERCOFINS').AsFloat;
  Result.CodSitTribPisCofins := Q.FieldByName('CODSITTRIBPISCOFINS').AsInteger;
  Result.PerCom := Q.FieldByName('PCOMREP1').AsFloat;

  { Oferta vigente (EMBALAGEM.POFERTA entre DTOFERTAINI e DTOFERTAFIM), como no 2030. }
  POferta := Q.FieldByName('POFERTA').AsCurrency;
  Hoje := Date;
  if (POferta > 0) and (not Q.FieldByName('DTOFERTAINI').IsNull) and (not Q.FieldByName('DTOFERTAFIM').IsNull)
    and (Trunc(Q.FieldByName('DTOFERTAINI').AsDateTime) <= Hoje)
    and (Trunc(Q.FieldByName('DTOFERTAFIM').AsDateTime) >= Hoje) then
  begin
    Result.PVenda := POferta;
    Result.EmOferta := True;
  end;
end;

function TRepoCadastros.BuscarProduto(const ACodigo, ACodFilial: string; ANumRegiao: Integer;
  out AProduto: TProdutoVenda): Boolean;
var
  Q: TFDQuery;
  CodProd: Integer;
  CodBarra: Int64;
begin
  AProduto := Default(TProdutoVenda);
  Result := False;
  if not TryStrToInt64(Trim(ACodigo), CodBarra) then
    Exit;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_PRODUTO_BARRA;
    Q.ParamByName('CODFILIAL').AsString := ACodFilial;
    Q.ParamByName('NUMREGIAO').AsInteger := ANumRegiao;
    Q.ParamByName('CODIGO').AsFloat := CodBarra; // EMBALAGEM.CODBARRA é DOUBLE PRECISION no banco local
    Q.Open;
    if Q.IsEmpty and (Length(Trim(ACodigo)) <= 8) and TryStrToInt(Trim(ACodigo), CodProd) then
    begin
      Q.Close;
      Q.SQL.Text := SQL_PRODUTO_COD;
      Q.ParamByName('CODFILIAL').AsString := ACodFilial;
      Q.ParamByName('NUMREGIAO').AsInteger := ANumRegiao;
      Q.ParamByName('CODIGO').AsInteger := CodProd;
      Q.Open;
    end;
    Result := not Q.IsEmpty;
    if Result then
      AProduto := LerProduto(Q);
  finally
    Q.Free;
  end;
end;

function TRepoCadastros.MotivoProdutoNaoEncontrado(const ACodigo, ACodFilial: string;
  ANumRegiao: Integer): string;
var
  Q: TFDQuery;
  CodBarra: Int64;
  CodProd: Integer;
  TemEmb, TemEst, TemTab, TemTrib: Boolean;
  CodSt: Integer;
begin
  Result := '';
  if not TryStrToInt64(Trim(ACodigo), CodBarra) then
  begin
    Result := 'Código inválido (use só números).';
    Exit;
  end;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text :=
      'SELECT FIRST 1 E.CODPROD FROM EMBALAGEM E ' +
      ' WHERE E.CODBARRA = :CODIGO AND COALESCE(E.EXCLUIDO, ''N'') <> ''S''';
    Q.ParamByName('CODIGO').AsFloat := CodBarra;
    Q.Open;
    TemEmb := not Q.IsEmpty;
    if TemEmb then
      CodProd := Q.FieldByName('CODPROD').AsInteger
    else if (Length(Trim(ACodigo)) <= 8) and TryStrToInt(Trim(ACodigo), CodProd) then
    begin
      Q.Close;
      Q.SQL.Text :=
        'SELECT FIRST 1 CODPROD FROM PRODUTO WHERE CODPROD = :CODIGO AND DTEXCLUSAO IS NULL';
      Q.ParamByName('CODIGO').AsInteger := CodProd;
      Q.Open;
      TemEmb := not Q.IsEmpty;
    end
    else
      CodProd := 0;
    if not TemEmb then
    begin
      Result := 'Código inexistente no banco local (EMBALAGEM/PRODUTO).';
      Exit;
    end;

    Q.Close;
    Q.SQL.Text :=
      'SELECT COUNT(*) FROM ESTOQUE WHERE CODPROD = :CODPROD AND CODFILIAL = :CODFILIAL';
    Q.ParamByName('CODPROD').AsInteger := CodProd;
    Q.ParamByName('CODFILIAL').AsString := ACodFilial;
    Q.Open;
    TemEst := Q.Fields[0].AsInteger > 0;

    Q.Close;
    Q.SQL.Text :=
      'SELECT FIRST 1 CODST FROM TABPR WHERE CODPROD = :CODPROD AND NUMREGIAO = :NUMREGIAO';
    Q.ParamByName('CODPROD').AsInteger := CodProd;
    Q.ParamByName('NUMREGIAO').AsInteger := ANumRegiao;
    Q.Open;
    TemTab := not Q.IsEmpty;
    CodSt := 0;
    if TemTab then
      CodSt := Q.FieldByName('CODST').AsInteger;

    TemTrib := False;
    if TemTab then
    begin
      Q.Close;
      Q.SQL.Text := 'SELECT COUNT(*) FROM TRIBUTACAO WHERE CODTRIBUT = :CODST';
      Q.ParamByName('CODST').AsInteger := CodSt;
      Q.Open;
      TemTrib := Q.Fields[0].AsInteger > 0;
    end;

    if not TemEst then
      Result := Format('Produto %d sem estoque na filial %s.', [CodProd, ACodFilial])
    else if not TemTab then
      Result := Format(
        'Produto %d sem preço/tributação na região %d (TABPR). Force F5 com Produtos (carga completa da TABPR).',
        [CodProd, ANumRegiao])
    else if not TemTrib then
      Result := Format('Produto %d: CODST %d sem cadastro em TRIBUTACAO. Force F5 com Layout/tributação.',
        [CodProd, CodSt])
    else
      Result := Format('Produto %d encontrado nas tabelas, mas a busca completa falhou (filial %s, região %d).',
        [CodProd, ACodFilial, ANumRegiao]);
  finally
    Q.Free;
  end;
end;

function TRepoCadastros.ListarPlanos: TPlanosPagto;
var
  Q: TFDQuery;
  I: Integer;
begin
  Result := nil;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_PLANOS;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I].CodPlPag := Q.FieldByName('CODPLPAG').AsInteger;
      Result[I].Descricao := Trim(Q.FieldByName('DESCRICAO').AsString);
      Result[I].NumDias := Q.FieldByName('NUMDIAS').AsInteger;
      Inc(I);
      Q.Next;
    end;
    SetLength(Result, I);
  finally
    Q.Free;
  end;
end;

function TRepoCadastros.BuscarCliente(ACodCli: Integer; out ACliente: TClienteVenda): Boolean;
var
  Q: TFDQuery;
begin
  ACliente := Default(TClienteVenda);
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_CLIENTE;
    Q.ParamByName('CODCLI').AsInteger := ACodCli;
    Q.Open;
    Result := not Q.IsEmpty;
    if Result then
    begin
      ACliente.CodCli := Q.FieldByName('CODCLI').AsInteger;
      ACliente.Cliente := Trim(Q.FieldByName('CLIENTE').AsString);
      ACliente.CpfCnpj := Trim(Q.FieldByName('CPFCNPJ').AsString);
      ACliente.VlDisp := Q.FieldByName('VLDISP').AsCurrency;
      ACliente.CodPlPag := Q.FieldByName('CODPLPAG').AsInteger;
      ACliente.CodCob := Trim(Q.FieldByName('CODCOB').AsString);
      ACliente.CodVend := Q.FieldByName('CODVEND').AsInteger;
      ACliente.NumRegiao := Q.FieldByName('NUMREGIAO').AsInteger;
      ACliente.CodPraca := Q.FieldByName('CODPRACA').AsInteger;
      ACliente.Bloqueado := UpperCase(Trim(Q.FieldByName('BLOQ').AsString)) = 'S';
    end;
  finally
    Q.Free;
  end;
end;

function TRepoCadastros.NomeVendedor(ACodVend: Integer): string;
var
  Q: TFDQuery;
begin
  Result := '';
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_RCA;
    Q.ParamByName('CODVEND').AsInteger := ACodVend;
    Q.Open;
    if not Q.IsEmpty then
      Result := Trim(Q.Fields[0].AsString);
  finally
    Q.Free;
  end;
end;

function TRepoCadastros.DescricaoCobranca(const ACodCob: string): string;
var
  Q: TFDQuery;
begin
  Result := '';
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_COBRANCA;
    Q.ParamByName('CODCOB').AsString := ACodCob;
    Q.Open;
    if not Q.IsEmpty then
      Result := Trim(Q.Fields[0].AsString);
  finally
    Q.Free;
  end;
end;

function LerCobranca(Q: TFDQuery): TCobranca;
begin
  Result.CodCob := Trim(Q.FieldByName('CODCOB').AsString);
  Result.Descricao := Trim(Q.FieldByName('DESCRICAO').AsString);
  Result.CodCobSefaz := Trim(Q.FieldByName('CODCOBSEFAZ').AsString);
  Result.Cartao := UpperCase(Trim(Q.FieldByName('CARTAO').AsString)) = 'S';
  Result.CarteiraDigital := UpperCase(Trim(Q.FieldByName('CARTEIRADIGITAL').AsString)) = 'S';
  Result.NomeCarteiraDigital := Trim(Q.FieldByName('NOMECARTEIRADIGITAL').AsString);
end;

function TRepoCadastros.BuscarCobranca(const ACodCob: string; out ACobranca: TCobranca): Boolean;
var
  Q: TFDQuery;
begin
  ACobranca := Default(TCobranca);
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_COBRANCA_DADOS + ' WHERE CODCOB = :CODCOB';
    Q.ParamByName('CODCOB').AsString := ACodCob;
    Q.Open;
    Result := not Q.IsEmpty;
    if Result then
      ACobranca := LerCobranca(Q);
  finally
    Q.Free;
  end;
end;

function TRepoCadastros.ListarCobrancas: TCobrancas;
var
  Q: TFDQuery;
begin
  Result := nil;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_COBRANCA_DADOS + ' ORDER BY CODCOB';
    Q.Open;
    while not Q.Eof do
    begin
      Result := Result + [LerCobranca(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoCadastros.SupervisorDoVendedor(ACodVend: Integer): Integer;
var
  Q: TFDQuery;
begin
  Result := 0;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_SUPERVISOR;
    Q.ParamByName('CODVEND').AsInteger := ACodVend;
    Q.Open;
    if not Q.IsEmpty then
      Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

function TRepoCadastros.RegiaoPadrao: Integer;
var
  Q: TFDQuery;
begin
  Result := 0;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_REGIAO_PARAM;
    Q.Open;
    if not Q.IsEmpty then
      Result := Q.Fields[0].AsInteger;
    if Result <= 0 then
    begin
      Q.Close;
      Q.SQL.Text := SQL_REGIAO_TABPR;
      Q.Open;
      Result := Q.Fields[0].AsInteger;
    end;
  finally
    Q.Free;
  end;
end;

end.
