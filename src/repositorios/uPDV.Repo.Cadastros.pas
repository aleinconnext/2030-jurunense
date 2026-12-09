unit uPDV.Repo.Cadastros;

{ Cadastros do banco local (Firebird, TSD_DADOS.GDB) usados na tela de venda. Funciona sem o WinThor.

  SQLs copiadas do frm00001 do 2030 (qryPRODUTO, qryPLANOPAGTO, qryCLIENTE, qryRCA, qryCOBRANCA),
  reduzidas às colunas que a tela usa. }

interface

uses
  System.SysUtils, System.DateUtils, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Tipos, uPDV.Conexoes;

type
  TProdutoVenda = record
    CodProd: Integer;
    Descricao: string;
    CodBarra: string;
    Embalagem: string;
    Unidade: string;
    QtUnit: Double;
    PVenda: Currency;      // preço já considerando oferta vigente
    EmOferta: Boolean;
    AceitaFracao: Boolean;
    ProibidaVenda: Boolean;
  end;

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
    Bloqueado: Boolean;
  end;

  TRepoCadastros = class
  private
    FConexoes: TConexoes;
    function LerProduto(Q: TFDQuery): TProdutoVenda;
  public
    constructor Create(AConexoes: TConexoes);
    { Busca pelo código de barras (numérico); se não achar e o texto for um número curto, tenta pelo código do produto. }
    function BuscarProduto(const ACodigo, ACodFilial: string; ANumRegiao: Integer;
      out AProduto: TProdutoVenda): Boolean;
    function ListarPlanos: TPlanosPagto;
    function BuscarCliente(ACodCli: Integer; out ACliente: TClienteVenda): Boolean;
    function NomeVendedor(ACodVend: Integer): string;
    function DescricaoCobranca(const ACodCob: string): string;
    { Região de preço padrão: PARAMETRO.NUMREGIAOTRIBUTACAO; se vazio, a menor região da TABPR. }
    function RegiaoPadrao: Integer;
  end;

implementation

const
  CAMPOS_PRODUTO =
    'SELECT PRODUTO.CODPROD, PRODUTO.DESCRICAO, EMBALAGEM.CODBARRA, EMBALAGEM.EMBALAGEM, ' +
    '       EMBALAGEM.UNIDADE, EMBALAGEM.QTUNIT, EMBALAGEM.PVENDA, EMBALAGEM.POFERTA, ' +
    '       EMBALAGEM.DTOFERTAINI, EMBALAGEM.DTOFERTAFIM, PRODUTO.ACEITAVENDAFRACAO, PRODUTO.PROIBIDAVENDA ' +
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
    'SELECT CODCLI, CLIENTE, CPFCNPJ, VLDISP, CODPLPAG, CODCOB, CODVEND, NUMREGIAO, BLOQ ' +
    '  FROM CLIENTE WHERE CODCLI = :CODCLI';

  SQL_RCA =
    'SELECT NOME FROM EMPREGADO WHERE CODVEND = :CODVEND AND CODVEND > 0 ' +
    '   AND COALESCE(SITUACAO_RCA, ''A'') = ''A''';

  SQL_COBRANCA = 'SELECT DESCRICAO FROM COBRANCA WHERE CODCOB = :CODCOB';

  SQL_REGIAO_PARAM = 'SELECT NUMREGIAOTRIBUTACAO FROM PARAMETRO';
  SQL_REGIAO_TABPR = 'SELECT MIN(NUMREGIAO) FROM TABPR';

constructor TRepoCadastros.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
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
  Result.AceitaFracao := UpperCase(Trim(Q.FieldByName('ACEITAVENDAFRACAO').AsString)) = 'S';
  Result.ProibidaVenda := UpperCase(Trim(Q.FieldByName('PROIBIDAVENDA').AsString)) = 'S';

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
