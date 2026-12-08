unit uPDV.Repo.VendaAssistida;

{ Acesso ao Oracle WinThor para a venda assistida (pedido TV7 -> faturamento TV8).

  Origem das SQLs:
  - Busca e trava do pedido: fVendaAssistida do 2030 (prcLocalizarPedido / prcRevalidarLockDoPedido).
  - Carga e marcação do pedido: strings do binário do 2030 (fConsultarPedidoTV8.prc_GerarCarregamento).
    Em PCPEDI só existem NUMCAR e POSICAO (SERIEECF/OBSFRETENF3 são só de PCPEDC; conferido em ALL_TAB_COLUMNS).
  - Número da carga: mesma lógica de FATURAMENTO_VA.PCCONSUM_PROXIMO (função privada do package, por isso
    replicada aqui em transação própria).
  - Faturamento: P_FATURA_AUTOSERVICO_VA (owner TESTE, 21 parâmetros IN, sem commit global). }

interface

uses
  System.SysUtils, System.DateUtils, Data.DB,
  FireDAC.Stan.Error, FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Tipos, uPDV.Conexoes;

type
  TParamsFaturaVA = record
    DataEmissao: TDateTime;
    Emitente: string;        // PCEMPR.NOME_GUERRA do operador
    NumCar: Int64;           // carga do TV7 (gerada pelo PDV)
    CodCobranca: string;
    DataSaida: TDateTime;
    DataEntrega: TDateTime;
    CodFilial: string;
    NumNotaFiscal: Int64;    // só usado pelo Oracle quando PCPEDC.TIPOVENDA = 'VA'; o PDV envia 0
    NumCarRI: Int64;         // carga do pedido RI desdobrado (gerada pelo PDV)
    NumCupom: Int64;         // número da NFC-e
    NumCheckout: Integer;
    CodFuncCheckout: Integer;
    NumPedECF: Integer;      // -1 ou -2 (ver uPDV.Tipos)
    NumSerieECF: string;     // 'NotaFiscal' para NFC-e
    NumCaixaFiscal: Integer;
    NovoPrazoMedio: Integer; // -1 mantém o prazo do pedido
    CodCob: string;
    NumTransVendaTV7: Int64; // 0 = o Oracle obtém
  end;

  TRepoVendaAssistida = class
  private
    FConexoes: TConexoes;
  public
    constructor Create(AConexoes: TConexoes);

    function ListarPendentes(const ACodFilial: string; const AFiltro: TFiltroPedidosVA): TPedidosVAResumo;
    function NomeCliente(ACodCli: Int64): string;

    { Trava o PCPEDC do pedido na transação atual (FOR UPDATE NOWAIT).
      Gera EPedidoEmUso se outra estação estiver com o pedido. }
    function TravarPedido(ANumPed: Int64): TPedidoVA;

    { Reserva o próximo PCCONSUM.PROXNUMCAR numa conexão/transação própria (já confirmada). }
    function ReservarNumCar: Int64;

    procedure GravarCarregamento(ANumCar: Int64; const APedido: TPedidoVA; ACodFuncMon: Integer);
    procedure MarcarPedidoFaturando(ANumPed, ANumCar: Int64);
    procedure DesfazerMarcacao(ANumPed, ANumCar: Int64);

    procedure ExecutarFaturamento(const P: TParamsFaturaVA);
    function MensagemFaturamento(ANumCar: Int64): string;

    { TV8 gerado para o TV7 (PCPEDC.NUMPEDENTFUT = TV7, CONDVENDA = 8). }
    function BuscarTV8(ANumPedTV7: Int64; out ANumPedTV8, ANumTransVenda: Int64): Boolean;
  end;

implementation

const
  { Colunas do dbGridPedido e dos DBEdits de vendedor/plano/cobrança do fVendaAssistida.
    ENDERENT..CEPENT e TIPOFJ ficam em PCCLIENT (conferido em ALL_TAB_COLUMNS, owner TESTE). }
  SQL_LISTAR_PENDENTES =
    'SELECT C.NUMPED, C.DATA, C.CODCLI, CL.CLIENTE, C.NUMPEDCLI, ' +
    '       NVL(C.VLATEND, NVL(C.VLTOTAL, 0)) VLATEND, NVL(C.VLTOTAL, 0) VLTOTAL, ' +
    '       NVL(C.VLFRETE, 0) VLFRETE, NVL(C.VLOUTRASDESP, 0) VLOUTRASDESP, ' +
    '       C.POSICAO, C.CONDVENDA, CL.ENDERENT, CL.NUMEROENT, CL.BAIRROENT, CL.MUNICENT, CL.CEPENT, ' +
    '       CL.COMPLEMENTOENT, CL.TIPOFJ, C.CODUSUR, U.NOME VENDEDOR, C.CODPLPAG, P.DESCRICAO PLPAG, ' +
    '       C.CODCOB, B.COBRANCA ' +
    '  FROM PCPEDC C, PCCLIENT CL, PCUSUARI U, PCPLPAG P, PCCOB B ' +
    ' WHERE C.CONDVENDA = 7 ' +
    '   AND C.POSICAO = ''L'' ' +
    '   AND C.CODFILIAL = :CODFILIAL ' +
    '   AND C.DATA >= TRUNC(:DTINI) ' +
    '   AND C.DATA < TRUNC(:DTFIM) + 1 ' +
    '   AND (:NUMPED1 = 0 OR C.NUMPED = :NUMPED2) ' +
    '   AND (:CODCLI1 = 0 OR C.CODCLI = :CODCLI2) ' +
    '   AND CL.CODCLI(+) = C.CODCLI ' +
    '   AND U.CODUSUR(+) = C.CODUSUR ' +
    '   AND P.CODPLPAG(+) = C.CODPLPAG ' +
    '   AND B.CODCOB(+) = C.CODCOB ' +
    ' ORDER BY C.NUMPED DESC';

  SQL_NOME_CLIENTE = 'SELECT CLIENTE FROM PCCLIENT WHERE CODCLI = :CODCLI';

  SQL_TRAVAR_PEDIDO =
    'SELECT NUMPED, POSICAO, NVL(NUMCAR, 0) NUMCAR, CONDVENDA, CODFILIAL, CODCLI, CODCOB, ' +
    '       NVL(VLTOTAL, 0) VLTOTAL, NVL(TOTPESO, 0) TOTPESO, NVL(TOTVOLUME, 0) TOTVOLUME ' +
    '  FROM PCPEDC ' +
    ' WHERE NUMPED = :NUMPED ' +
    '   FOR UPDATE NOWAIT';

  SQL_CONTAR_ITENS =
    'SELECT COUNT(*) QT, ' +
    '       SUM(CASE WHEN TIPOENTREGA = ''RI'' THEN 1 ELSE 0 END) QTRI ' +
    '  FROM PCPEDI ' +
    ' WHERE NUMPED = :NUMPED';

  SQL_LOCK_PCCONSUM = 'SELECT NVL(PROXNUMCAR, 1) PROXNUMCAR FROM PCCONSUM WHERE ROWNUM = 1 FOR UPDATE NOWAIT';
  SQL_INC_PCCONSUM  = 'UPDATE PCCONSUM SET PROXNUMCAR = NVL(PROXNUMCAR, 1) + 1';

  SQL_DEL_CARREG = 'DELETE FROM PCCARREG WHERE NUMCAR = :NUMCAR';
  SQL_INS_CARREG =
    'INSERT INTO PCCARREG (NUMCAR, DTSAIDA, TOTPESO, TOTVOLUME, VLTOTAL, DESTINO, ' +
    '                      DATAMON, CODVEICULO, CODFUNCMON, DTFECHA) ' +
    'VALUES (:NUMCAR, TRUNC(SYSDATE), :TOTPESO, :TOTVOLUME, :VLTOTAL, :DESTINO, ' +
    '        TRUNC(SYSDATE), 0, :CODFUNCMON, TRUNC(SYSDATE))'; // DTFECHA = data do dia (confirmado)

  SQL_MARCAR_PEDC =
    'UPDATE PCPEDC SET SERIEECF = ''X'', NUMCAR = :NUMCAR, POSICAO = ''M'', ' +
    '       OBSFRETENF3 = ''FATURANDO'' ' +
    ' WHERE NUMPED = :NUMPED';
  SQL_MARCAR_PEDI =
    'UPDATE PCPEDI SET NUMCAR = :NUMCAR, POSICAO = ''M'' WHERE NUMPED = :NUMPED';

  SQL_DESFAZER_PEDC =
    'UPDATE PCPEDC SET SERIEECF = NULL, NUMCAR = 0, POSICAO = ''L'', OBSFRETENF3 = NULL ' +
    ' WHERE NUMPED = :NUMPED AND NUMCAR = :NUMCAR AND POSICAO = ''M''';
  SQL_DESFAZER_PEDI =
    'UPDATE PCPEDI SET NUMCAR = 0, POSICAO = ''L'' ' +
    ' WHERE NUMPED = :NUMPED AND NUMCAR = :NUMCAR AND POSICAO = ''M''';

  SQL_FATURAR =
    'BEGIN ' +
    '  P_FATURA_AUTOSERVICO_VA( ' +
    '    pddataemicao         => :PDDATAEMICAO, ' +
    '    pvc2emitente         => :PVC2EMITENTE, ' +
    '    pncaregamento        => :PNCAREGAMENTO, ' +
    '    pvncodigocobranca    => :PVNCODIGOCOBRANCA, ' +
    '    pddatasaidaproduto   => :PDDATASAIDAPRODUTO, ' +
    '    pddataentregaproduto => :PDDATAENTREGAPRODUTO, ' +
    '    pcodmotorista        => 0, ' +
    '    pcodveiculo          => 0, ' +
    '    pvc2codigofilial     => :PVC2CODIGOFILIAL, ' +
    '    pnnumnotafiscal      => :PNNUMNOTAFISCAL, ' +
    '    pnnumselonf          => 0, ' +
    '    pnNUMCAR_RI          => :PNNUMCAR_RI, ' +
    '    pnNUMCUPOM           => :PNNUMCUPOM, ' +
    '    pnNUMCHECKOUT        => :PNNUMCHECKOUT, ' +
    '    pnCODFUNCCHECKOUT    => :PNCODFUNCCHECKOUT, ' +
    '    pnNUMPEDECF          => :PNNUMPEDECF, ' +
    '    pnNUMSERIEECF        => :PNNUMSERIEECF, ' +
    '    pnNUMCAIXAFISCAL     => :PNNUMCAIXAFISCAL, ' +
    '    pnNOVOPRAZOMEDIO     => :PNNOVOPRAZOMEDIO, ' +
    '    pnCODCOB             => :PNCODCOB, ' +
    '    pvNumTransVendaTV7   => :PVNUMTRANSVENDATV7); ' +
    'END;';

  SQL_MSG_FATURAMENTO = 'SELECT OBSFATUR FROM PCCARREG WHERE NUMCAR = :NUMCAR';

  SQL_BUSCAR_TV8 =
    'SELECT NUMPED, NVL(NUMTRANSVENDA, 0) NUMTRANSVENDA ' +
    '  FROM PCPEDC ' +
    ' WHERE NUMPEDENTFUT = :NUMPEDTV7 ' +
    '   AND CONDVENDA = 8 ' +
    ' ORDER BY NUMPED DESC';

  ORA_RESOURCE_BUSY = 54; // ORA-00054: recurso ocupado (NOWAIT)

constructor TRepoVendaAssistida.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

function TRepoVendaAssistida.ListarPendentes(const ACodFilial: string;
  const AFiltro: TFiltroPedidosVA): TPedidosVAResumo;
var
  Q: TFDQuery;
  I: Integer;
  P: TPedidoVAResumo;
begin
  Result := nil;
  FConexoes.ConectarWinThor;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_LISTAR_PENDENTES;
    Q.ParamByName('CODFILIAL').AsString := ACodFilial;
    Q.ParamByName('DTINI').AsDateTime := AFiltro.DataIni;
    Q.ParamByName('DTFIM').AsDateTime := AFiltro.DataFim;
    Q.ParamByName('NUMPED1').AsLargeInt := AFiltro.NumPed;
    Q.ParamByName('NUMPED2').AsLargeInt := AFiltro.NumPed;
    Q.ParamByName('CODCLI1').AsLargeInt := AFiltro.CodCli;
    Q.ParamByName('CODCLI2').AsLargeInt := AFiltro.CodCli;
    Q.Open;
    SetLength(Result, Q.RecordCount);
    I := 0;
    while not Q.Eof do
    begin
      P := Default(TPedidoVAResumo);
      P.NumPed         := Q.FieldByName('NUMPED').AsLargeInt;
      P.Data           := Q.FieldByName('DATA').AsDateTime;
      P.CodCli         := Q.FieldByName('CODCLI').AsLargeInt;
      P.Cliente        := Q.FieldByName('CLIENTE').AsString;
      P.NumPedCli      := Q.FieldByName('NUMPEDCLI').AsString;
      P.VlAtend        := Q.FieldByName('VLATEND').AsCurrency;
      P.VlTotal        := Q.FieldByName('VLTOTAL').AsCurrency;
      P.VlFrete        := Q.FieldByName('VLFRETE').AsCurrency;
      P.VlOutrasDesp   := Q.FieldByName('VLOUTRASDESP').AsCurrency;
      P.Posicao        := Q.FieldByName('POSICAO').AsString;
      P.CondVenda      := Q.FieldByName('CONDVENDA').AsInteger;
      P.EnderEnt       := Q.FieldByName('ENDERENT').AsString;
      P.NumeroEnt      := Q.FieldByName('NUMEROENT').AsString;
      P.BairroEnt      := Q.FieldByName('BAIRROENT').AsString;
      P.MunicEnt       := Q.FieldByName('MUNICENT').AsString;
      P.CepEnt         := Q.FieldByName('CEPENT').AsString;
      P.ComplementoEnt := Q.FieldByName('COMPLEMENTOENT').AsString;
      P.TipoFJ         := Q.FieldByName('TIPOFJ').AsString;
      P.CodUsur        := Q.FieldByName('CODUSUR').AsInteger;
      P.Vendedor       := Q.FieldByName('VENDEDOR').AsString;
      P.CodPlPag       := Q.FieldByName('CODPLPAG').AsInteger;
      P.PlPag          := Q.FieldByName('PLPAG').AsString;
      P.CodCob         := Q.FieldByName('CODCOB').AsString;
      P.Cobranca       := Q.FieldByName('COBRANCA').AsString;
      Result[I] := P;
      Inc(I);
      Q.Next;
    end;
    SetLength(Result, I);
  finally
    Q.Free;
  end;
end;

function TRepoVendaAssistida.NomeCliente(ACodCli: Int64): string;
var
  Q: TFDQuery;
begin
  Result := '';
  FConexoes.ConectarWinThor;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_NOME_CLIENTE;
    Q.ParamByName('CODCLI').AsLargeInt := ACodCli;
    Q.Open;
    if not Q.IsEmpty then
      Result := Q.Fields[0].AsString;
  finally
    Q.Free;
  end;
end;

function TRepoVendaAssistida.TravarPedido(ANumPed: Int64): TPedidoVA;
var
  Q: TFDQuery;
begin
  Result := Default(TPedidoVA);
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_TRAVAR_PEDIDO;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    try
      Q.Open;
    except
      on E: EFDDBEngineException do
        if E.ErrorCode = ORA_RESOURCE_BUSY then
          raise EPedidoEmUso.CreateFmt('O pedido %d está aberto em outra estação.', [ANumPed])
        else
          raise;
    end;
    if Q.IsEmpty then
      raise EPDVErro.CreateFmt('Pedido %d não encontrado.', [ANumPed]);

    Result.NumPed    := Q.FieldByName('NUMPED').AsLargeInt;
    Result.Posicao   := Q.FieldByName('POSICAO').AsString;
    Result.NumCar    := Q.FieldByName('NUMCAR').AsLargeInt;
    Result.CondVenda := Q.FieldByName('CONDVENDA').AsInteger;
    Result.CodFilial := Q.FieldByName('CODFILIAL').AsString;
    Result.CodCli    := Q.FieldByName('CODCLI').AsLargeInt;
    Result.CodCob    := Q.FieldByName('CODCOB').AsString;
    Result.VlTotal   := Q.FieldByName('VLTOTAL').AsCurrency;
    Result.TotPeso   := Q.FieldByName('TOTPESO').AsFloat;
    Result.TotVolume := Q.FieldByName('TOTVOLUME').AsFloat;
    Q.Close;

    Q.SQL.Text := SQL_CONTAR_ITENS;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.Open;
    Result.QtItens   := Q.FieldByName('QT').AsInteger;
    Result.QtItensRI := Q.FieldByName('QTRI').AsInteger;
  finally
    Q.Free;
  end;
end;

function TRepoVendaAssistida.ReservarNumCar: Int64;
const
  TENTATIVAS = 3;
var
  Conn: TFDConnection;
  Q: TFDQuery;
  Tentativa: Integer;
begin
  Result := 0;
  Conn := FConexoes.NovaConexaoWinThor;
  try
    Q := TFDQuery.Create(nil);
    try
      Q.Connection := Conn;
      for Tentativa := 1 to TENTATIVAS do
      begin
        Conn.StartTransaction;
        try
          Q.SQL.Text := SQL_LOCK_PCCONSUM;
          Q.Open;
          Result := Q.FieldByName('PROXNUMCAR').AsLargeInt;
          Q.Close;
          Q.SQL.Text := SQL_INC_PCCONSUM;
          Q.ExecSQL;
          Conn.Commit;
          Exit;
        except
          on E: EFDDBEngineException do
          begin
            Conn.Rollback;
            if (E.ErrorCode = ORA_RESOURCE_BUSY) and (Tentativa < TENTATIVAS) then
              Sleep(2000) // mesmo intervalo de PCCONSUM_PROXIMO
            else
              raise EPDVErro.Create('Não foi possível reservar o número de carregamento (PCCONSUM): ' + E.Message);
          end;
        end;
      end;
    finally
      Q.Free;
    end;
  finally
    Conn.Free;
  end;
end;

procedure TRepoVendaAssistida.GravarCarregamento(ANumCar: Int64; const APedido: TPedidoVA;
  ACodFuncMon: Integer);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_DEL_CARREG;
    Q.ParamByName('NUMCAR').AsLargeInt := ANumCar;
    Q.ExecSQL;

    Q.SQL.Text := SQL_INS_CARREG;
    Q.ParamByName('NUMCAR').AsLargeInt := ANumCar;
    Q.ParamByName('TOTPESO').AsFloat := APedido.TotPeso;
    Q.ParamByName('TOTVOLUME').AsFloat := APedido.TotVolume;
    Q.ParamByName('VLTOTAL').AsCurrency := APedido.VlTotal;
    Q.ParamByName('DESTINO').AsString := DESTINO_CARGA_2030;
    Q.ParamByName('CODFUNCMON').AsInteger := ACodFuncMon;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaAssistida.MarcarPedidoFaturando(ANumPed, ANumCar: Int64);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_MARCAR_PEDC;
    Q.ParamByName('NUMCAR').AsLargeInt := ANumCar;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.ExecSQL;

    Q.SQL.Text := SQL_MARCAR_PEDI;
    Q.ParamByName('NUMCAR').AsLargeInt := ANumCar;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaAssistida.DesfazerMarcacao(ANumPed, ANumCar: Int64);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_DESFAZER_PEDI;
    Q.ParamByName('NUMCAR').AsLargeInt := ANumCar;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.ExecSQL;

    Q.SQL.Text := SQL_DESFAZER_PEDC;
    Q.ParamByName('NUMCAR').AsLargeInt := ANumCar;
    Q.ParamByName('NUMPED').AsLargeInt := ANumPed;
    Q.ExecSQL;

    Q.SQL.Text := SQL_DEL_CARREG;
    Q.ParamByName('NUMCAR').AsLargeInt := ANumCar;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TRepoVendaAssistida.ExecutarFaturamento(const P: TParamsFaturaVA);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_FATURAR;
    Q.ParamByName('PDDATAEMICAO').AsDateTime := P.DataEmissao;
    Q.ParamByName('PVC2EMITENTE').AsString := P.Emitente;
    Q.ParamByName('PNCAREGAMENTO').AsLargeInt := P.NumCar;
    Q.ParamByName('PVNCODIGOCOBRANCA').AsString := P.CodCobranca;
    Q.ParamByName('PDDATASAIDAPRODUTO').AsDateTime := P.DataSaida;
    Q.ParamByName('PDDATAENTREGAPRODUTO').AsDateTime := P.DataEntrega;
    Q.ParamByName('PVC2CODIGOFILIAL').AsString := P.CodFilial;
    Q.ParamByName('PNNUMNOTAFISCAL').AsLargeInt := P.NumNotaFiscal;
    Q.ParamByName('PNNUMCAR_RI').AsLargeInt := P.NumCarRI;
    Q.ParamByName('PNNUMCUPOM').AsLargeInt := P.NumCupom;
    Q.ParamByName('PNNUMCHECKOUT').AsInteger := P.NumCheckout;
    Q.ParamByName('PNCODFUNCCHECKOUT').AsInteger := P.CodFuncCheckout;
    Q.ParamByName('PNNUMPEDECF').AsInteger := P.NumPedECF;
    Q.ParamByName('PNNUMSERIEECF').AsString := P.NumSerieECF;
    Q.ParamByName('PNNUMCAIXAFISCAL').AsInteger := P.NumCaixaFiscal;
    Q.ParamByName('PNNOVOPRAZOMEDIO').AsInteger := P.NovoPrazoMedio;
    Q.ParamByName('PNCODCOB').AsString := P.CodCob;
    Q.ParamByName('PVNUMTRANSVENDATV7').AsLargeInt := P.NumTransVendaTV7;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TRepoVendaAssistida.MensagemFaturamento(ANumCar: Int64): string;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_MSG_FATURAMENTO;
    Q.ParamByName('NUMCAR').AsLargeInt := ANumCar;
    Q.Open;
    if Q.IsEmpty then
      Result := ''
    else
      Result := Trim(Q.FieldByName('OBSFATUR').AsString);
  finally
    Q.Free;
  end;
end;

function TRepoVendaAssistida.BuscarTV8(ANumPedTV7: Int64; out ANumPedTV8, ANumTransVenda: Int64): Boolean;
var
  Q: TFDQuery;
begin
  ANumPedTV8 := 0;
  ANumTransVenda := 0;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_BUSCAR_TV8;
    Q.ParamByName('NUMPEDTV7').AsLargeInt := ANumPedTV7;
    Q.Open;
    Result := not Q.IsEmpty;
    if Result then
    begin
      ANumPedTV8 := Q.FieldByName('NUMPED').AsLargeInt;
      ANumTransVenda := Q.FieldByName('NUMTRANSVENDA').AsLargeInt;
    end;
  finally
    Q.Free;
  end;
end;

end.
