unit uPDV.Repo.PedidoVA;

{ Consultas e dados do consumidor do pedido da venda assistida (Oracle WinThor), como nas telas auxiliares do
  fVendaAssistida do 2030:
  - I  Itens do pedido (frmItensPedido): SELECT do qryItensPedido do .dfm original.
  - O  Forma de pagamento do pedido (frmFormaPagtoPedido.Exibir): PCPRESTPEDIDO + PCCOB.
  - B  Dados do consumidor final (frmClienteBALCAO.InformarCPF_VA): PCVENDACONSUM do pedido; sem linha, os dados
       vêm do cliente do pedido (cdsPCPEDC, que lê PCCLIENT). Ao confirmar, INSERT/UPDATE em PCVENDACONSUM do
       TV7 e, se o TV8 já existir (PCPEDC.NUMPEDENTFUT = TV7 e CONDVENDA = 8), também do TV8.
  - Reimpressão da Venda Assistida (frmReimpressaoVendaAssistida.edtNumPedKeyDown): PCPEDC do pedido TV7/TV1.
  Os textos SQL são os literais do binário (fontes\untFormaPagtoPedido.pas, untClienteBALCAO.pas,
  untReimpressaoVendaAssistida.pas e o .dfm do ufrmItensPedido). }

interface

uses
  System.SysUtils, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Conexoes;

type
  TItemPedidoVA = record
    CodProd: Int64;
    Descricao: string;
    TipoEntrega: string;
    CodFilial: string;
    CodFilialRetira: string;
    DtEntrega: TDateTime;
    PVenda: Double;
    Qt: Double;
  end;

  TPrestPedidoVA = record
    CodCob: string;
    Cobranca: string;
    QtParcelas: Double;
    DtVenc: TDateTime;
    Valor: Double;
  end;

  { Campos do frmClienteBALCAO (PCVENDACONSUM). }
  TDadosConsumidor = record
    Cliente: string;
    EnderEnt: string;
    BairroEnt: string;
    MunicEnt: string;
    EstEnt: string;
    CepEnt: string;
    CgcEnt: string;
    IeEnt: string;
    IdEstrangeiro: string;
  end;

  TPedidoReimpressao = record
    Posicao: string;
    CondVenda: Integer;
    VendaAssistida: string;
    VlTotal: Currency;
  end;

  TRepoPedidoVA = class
  private
    FConexoes: TConexoes;
    procedure GravarConsumidorPedido(Q: TFDQuery; ANumPed: Int64; const ADados: TDadosConsumidor);
  public
    constructor Create(AConexoes: TConexoes);
    function ItensPedido(ANumPed: Int64): TArray<TItemPedidoVA>;
    function FormaPagtoPedido(ANumPed: Int64): TArray<TPrestPedidoVA>;
    { PCVENDACONSUM do pedido; sem linha, os dados do cliente do pedido. }
    function LerConsumidor(ANumPed, ACodCli: Int64): TDadosConsumidor;
    procedure GravarConsumidor(ANumPed: Int64; const ADados: TDadosConsumidor);
    { PARAMETRO (Firebird): SOLICITACPFCNPJECF = 'S' e VALOROBRIGDIGCPFCNPJ > 0 tornam o CPF/CNPJ obrigatório
      nas vendas a partir desse valor. }
    function ValorObrigaCpfCnpj: Currency;
    function BuscarPedidoReimpressao(ANumPed: Int64; out APedido: TPedidoReimpressao): Boolean;
  end;

implementation

const
  SQL_ITENS =
    'SELECT I.CODPROD, ' +
    '       P.DESCRICAO, ' +
    '       I.TIPOENTREGA, ' +
    '       C.CODFILIAL, ' +
    '       NVL(I.CODFILIALRETIRA, C.CODFILIAL) CODFILIALRETIRA, ' +
    '       I.DTENTREGA, ' +
    '       I.PVENDA, ' +
    '       (I.QT / DECODE(NVL(I.QTUNITEMB, 0), 0, 1, I.QTUNITEMB)) QT ' +
    '  FROM PCPEDC C, PCPEDI I, PCPRODUT P ' +
    ' WHERE C.NUMPED = I.NUMPED ' +
    '   AND I.CODPROD = P.CODPROD ' +
    '   AND C.NUMPED = :NUMPED ' +
    ' ORDER BY I.TIPOENTREGA, CODFILIALRETIRA, P.DESCRICAO';

  SQL_FORMA_PAGTO =
    '  SELECT PCPRESTPEDIDO.CODCOB ' +
    '       , PCPRESTPEDIDO.DTVENC ' +
    '       , PCPRESTPEDIDO.VALOR ' +
    '       , NVL(PCPRESTPEDIDO.QTPARCELAS, 1) QTPARCELAS ' +
    '       , PCCOB.COBRANCA ' +
    '    FROM PCPRESTPEDIDO ' +
    '       , PCCOB ' +
    '   WHERE PCPRESTPEDIDO.CODCOB = PCCOB.CODCOB(+) ' +
    '     AND PCPRESTPEDIDO.NUMPED = :NUMPED ' +
    'ORDER BY PCPRESTPEDIDO.PREST';

  SQL_CONSUMIDOR =
    'SELECT NUMPED ' +
    '     , CLIENTE ' +
    '     , ENDERENT ' +
    '     , BAIRROENT ' +
    '     , MUNICENT ' +
    '     , CEPENT  ' +
    '     , IEENT' +
    '     , ESTENT' +
    '     , IDENTIFICACAO_ESTRANGEIRO ' +
    '     , CGCENT ' +
    '  FROM PCVENDACONSUM ' +
    ' WHERE NUMPED =:NUMPED';

  { Campos do cliente que o cdsPCPEDC do fVendaAssistida traz de PCCLIENT. }
  SQL_CLIENTE_PEDIDO =
    'SELECT CLIENTE, ENDERENT, BAIRROENT, MUNICENT, ESTENT, CEPENT, CGCENT, IEENT ' +
    '  FROM PCCLIENT WHERE CODCLI = :CODCLI';

  SQL_TV8 =
    'SELECT NUMPED' +
    ' FROM PCPEDC' +
    ' WHERE NUMPEDENTFUT = :NUMPED' +
    ' AND CONDVENDA = 8';

  SQL_EXISTE_CONSUMIDOR = 'SELECT NUMPED FROM PCVENDACONSUM WHERE NUMPED =:NUMPED';

  SQL_INS_CONSUMIDOR =
    'INSERT INTO PCVENDACONSUM ' +
    '(NUMPED, CLIENTE, ' +
    'ENDERENT, BAIRROENT, ' +
    'MUNICENT, CEPENT, ' +
    'IEENT, ESTENT, ' +
    'CGCENT, IDENTIFICACAO_ESTRANGEIRO )' +
    'VALUES' +
    '(:NUMPED, :CLIENTE, ' +
    ':ENDERENT, :BAIRROENT, ' +
    ':MUNICENT, :CEPENT,' +
    ':IEENT, :ESTENT, ' +
    ':CGCENT, :IDENTIFICACAO_ESTRANGEIRO )';

  SQL_UPD_CONSUMIDOR =
    'UPDATE PCVENDACONSUM SET ' +
    'CLIENTE = :CLIENTE, IDENTIFICACAO_ESTRANGEIRO = :IDENTIFICACAO_ESTRANGEIRO,' +
    'ENDERENT = :ENDERENT, BAIRROENT = :BAIRROENT, ' +
    'MUNICENT = :MUNICENT, CEPENT = :CEPENT, ' +
    'IEENT = :IEENT, ESTENT = :ESTENT, ' +
    'CGCENT = :CGCENT ' +
    'WHERE NUMPED = :NUMPED ';

  SQL_PEDIDO_REIMPRESSAO =
    'SELECT POSICAO, CONDVENDA, VENDAASSISTIDA, VLTOTAL FROM PCPEDC ' +
    'WHERE NUMPED=:NUMPED AND (CONDVENDA = 7 OR CONDVENDA = 1)';

constructor TRepoPedidoVA.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

function TRepoPedidoVA.ItensPedido(ANumPed: Int64): TArray<TItemPedidoVA>;
var
  Q: TFDQuery;
  I: Integer;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_ITENS;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I].CodProd := Q.FieldByName('CODPROD').AsLargeInt;
      Result[I].Descricao := Q.FieldByName('DESCRICAO').AsString;
      Result[I].TipoEntrega := Q.FieldByName('TIPOENTREGA').AsString;
      Result[I].CodFilial := Q.FieldByName('CODFILIAL').AsString;
      Result[I].CodFilialRetira := Q.FieldByName('CODFILIALRETIRA').AsString;
      Result[I].DtEntrega := Q.FieldByName('DTENTREGA').AsDateTime;
      Result[I].PVenda := Q.FieldByName('PVENDA').AsFloat;
      Result[I].Qt := Q.FieldByName('QT').AsFloat;
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.FormaPagtoPedido(ANumPed: Int64): TArray<TPrestPedidoVA>;
var
  Q: TFDQuery;
  I: Integer;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_FORMA_PAGTO;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Q.FetchAll;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      Result[I].CodCob := Q.FieldByName('CODCOB').AsString;
      Result[I].Cobranca := Q.FieldByName('COBRANCA').AsString;
      Result[I].QtParcelas := Q.FieldByName('QTPARCELAS').AsFloat;
      Result[I].DtVenc := Q.FieldByName('DTVENC').AsDateTime;
      Result[I].Valor := Q.FieldByName('VALOR').AsFloat;
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.LerConsumidor(ANumPed, ACodCli: Int64): TDadosConsumidor;
var
  Q: TFDQuery;
begin
  Result := Default(TDadosConsumidor);
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_CONSUMIDOR;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    if not Q.IsEmpty then
    begin
      Result.IdEstrangeiro := Q.FieldByName('IDENTIFICACAO_ESTRANGEIRO').AsString;
    end
    else
    begin
      { Sem PCVENDACONSUM: dados do cliente do pedido (cdsPCPEDC). }
      Q.Close;
      Q.SQL.Text := SQL_CLIENTE_PEDIDO;
      Q.ParamByName('CODCLI').AsLargeInt := ACodCli;
      Q.Open;
      if Q.IsEmpty then
        Exit;
    end;
    Result.Cliente := Q.FieldByName('CLIENTE').AsString;
    Result.EnderEnt := Q.FieldByName('ENDERENT').AsString;
    Result.BairroEnt := Q.FieldByName('BAIRROENT').AsString;
    Result.MunicEnt := Q.FieldByName('MUNICENT').AsString;
    Result.EstEnt := Q.FieldByName('ESTENT').AsString;
    Result.CepEnt := Q.FieldByName('CEPENT').AsString;
    Result.CgcEnt := Q.FieldByName('CGCENT').AsString;
    Result.IeEnt := Q.FieldByName('IEENT').AsString;
  finally
    Q.Free;
  end;
end;

procedure TRepoPedidoVA.GravarConsumidorPedido(Q: TFDQuery; ANumPed: Int64; const ADados: TDadosConsumidor);

  procedure Texto(const AParam, AValor: string);
  begin
    Q.ParamByName(AParam).DataType := ftString;
    if AValor = '' then
      Q.ParamByName(AParam).Clear
    else
      Q.ParamByName(AParam).AsString := AValor;
  end;

var
  Existe: Boolean;
begin
  Q.SQL.Text := SQL_EXISTE_CONSUMIDOR;
  Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
  Q.Open;
  Existe := not Q.IsEmpty;
  Q.Close;
  if Existe then
    Q.SQL.Text := SQL_UPD_CONSUMIDOR
  else
    Q.SQL.Text := SQL_INS_CONSUMIDOR;
  Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
  Texto('CLIENTE', ADados.Cliente);
  Texto('ENDERENT', ADados.EnderEnt);
  Texto('BAIRROENT', ADados.BairroEnt);
  Texto('MUNICENT', ADados.MunicEnt);
  Texto('CEPENT', ADados.CepEnt);
  Texto('IEENT', ADados.IeEnt);
  Texto('ESTENT', ADados.EstEnt);
  Texto('CGCENT', ADados.CgcEnt);
  Texto('IDENTIFICACAO_ESTRANGEIRO', ADados.IdEstrangeiro);
  Q.ExecSQL;
end;

procedure TRepoPedidoVA.GravarConsumidor(ANumPed: Int64; const ADados: TDadosConsumidor);
var
  Q: TFDQuery;
  NumPedTV8: Int64;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    FConexoes.WinThor.StartTransaction;
    try
      GravarConsumidorPedido(Q, ANumPed, ADados);
      Q.SQL.Text := SQL_TV8;
      Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
      Q.Open;
      NumPedTV8 := 0;
      if not Q.IsEmpty then
        NumPedTV8 := Q.FieldByName('NUMPED').AsLargeInt;
      Q.Close;
      if NumPedTV8 > 0 then
        GravarConsumidorPedido(Q, NumPedTV8, ADados);
      FConexoes.WinThor.Commit;
    except
      FConexoes.WinThor.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.ValorObrigaCpfCnpj: Currency;
var
  Q: TFDQuery;
begin
  Result := 0;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT SOLICITACPFCNPJECF, VALOROBRIGDIGCPFCNPJ FROM PARAMETRO';
    Q.Open;
    if UpperCase(Trim(Q.FieldByName('SOLICITACPFCNPJECF').AsString)) = 'S' then
      Result := Q.FieldByName('VALOROBRIGDIGCPFCNPJ').AsCurrency;
  finally
    Q.Free;
  end;
end;

function TRepoPedidoVA.BuscarPedidoReimpressao(ANumPed: Int64; out APedido: TPedidoReimpressao): Boolean;
var
  Q: TFDQuery;
begin
  APedido := Default(TPedidoReimpressao);
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_PEDIDO_REIMPRESSAO;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Result := not Q.IsEmpty;
    if Result then
    begin
      APedido.Posicao := Trim(Q.FieldByName('POSICAO').AsString);
      APedido.CondVenda := Q.FieldByName('CONDVENDA').AsInteger;
      APedido.VendaAssistida := Q.FieldByName('VENDAASSISTIDA').AsString;
      APedido.VlTotal := Q.FieldByName('VLTOTAL').AsCurrency;
    end;
  finally
    Q.Free;
  end;
end;

end.
