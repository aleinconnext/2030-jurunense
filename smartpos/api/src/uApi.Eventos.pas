unit uApi.Eventos;

(* Eventos do POS → WinThor (POST /sync/eventos).

   O POS é o caixa: grava tudo no SQLite dele e guarda cada fato numa fila (_EVENTOS), na ordem.
   Quando alcança o servidor, manda a fila. Cada evento é processado numa vaga do banco de passagem
   com o mesmo código do caixa Windows (src/), e repetir um evento não duplica nada no WinThor:

     venda       NFC-e: se ainda não autorizada, transmite o XML assinado no POS (contingência) e, se
                 houve uma tentativa normal sem resposta, consulta e cancela essa chave antes.
                 Depois: TRepoVendaLocal.Gravar no banco de passagem com o número do POS e
                 TRepoVendaWinThor.Enviar (que já confere o PCNFSAID e não grava duas vezes), mais
                 PCMEIOSPAGTO e PCDETALHECUPOM, tudo numa transação do Oracle.
     movimento   sangria (A) / suprimento (U): PCDETALHECUPOM do POS no banco de passagem e
                 TRepoExportacao.ExportarSangriaSuprimento (PCVALECX, PCESTCR, PCMOVCR), na mesma
                 transação em que o PCDETALHECUPOM e o PCMEIOSPAGTO ('Comprovante Nao Fiscal') entram
                 no Oracle. Se o PCDETALHECUPOM já está lá, nada é feito.
     abertura    login do operador no POS: PCCAIXA.CODFUNCCX (TRepoCaixa.AtualizarPCCAIXA).
     fechamento  saída do operador: PCCAIXA.CODFUNCCX nulo.

   Resposta por evento: {"id", "ok", "mensagem", ...}. Com ok=false e "tentarDepois"=true (SEFAZ ou
   WinThor fora), o POS para a fila ali e tenta de novo mais tarde, sem pular a ordem. *)

interface

uses
  System.SysUtils, System.JSON, uApi.Passagem;

function ProcessarEvento(P: TPassagem; AEvento: TJSONObject): TJSONObject;

implementation

uses
  System.Classes, System.DateUtils, System.StrUtils, System.Math, Data.DB,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  uPDV.Tipos, uPDV.Venda, uPDV.Repo.Cadastros, uPDV.Repo.VendaLocal, uPDV.Repo.VendaWinThor,
  uPDV.Repo.Exportacao, uPDV.Repo.Caixa,
  uApi.Json, uApi.Contingencia;

const
  { Cópia de src/repositorios/uPDV.Repo.Exportacao.pas (privados lá). }
  SQL_ORA_DETALHE_EXISTE =
    'SELECT COO FROM PCDETALHECUPOM ' +
    ' WHERE CODFILIAL = :CODFILIAL AND NUMCAIXA = :NUMCAIXA AND NUMCAIXAFISCAL = :NUMCAIXAFISCAL ' +
    '   AND COO = :COO AND CCF = :CCF AND CODCOB = :CODCOB AND DATA = :DATA';
  SQL_ORA_DETALHE_INS =
    'INSERT INTO PCDETALHECUPOM (CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, COO, CCF, GNF, CODCOB, VALORPAGO, ' +
    '  INDICADORESTORNO, VALORESTORNO, TIPO, DATA, IMPORTADO, CODBANCO, CODFUNC) ' +
    'VALUES (:CODFILIAL, :NUMCAIXA, :NUMCAIXAFISCAL, :COO, :CCF, :GNF, :CODCOB, :VALORPAGO, ' +
    '  :INDICADORESTORNO, :VALORESTORNO, :TIPO, :DATA, :IMPORTADO, :CODBANCO, :CODFUNC)';
  SQL_ORA_MEIOSPAGTO_SEL =
    'SELECT VALOR FROM PCMEIOSPAGTO ' +
    ' WHERE CODFILIAL = :CODFILIAL AND NUMCAIXA = :NUMCAIXA AND NUMCAIXAFISCAL = :NUMCAIXAFISCAL ' +
    '   AND CODCOB = :CODCOB AND DATA = :DATA AND TIPODOC = :TIPODOC FOR UPDATE';
  SQL_ORA_MEIOSPAGTO_INS =
    'INSERT INTO PCMEIOSPAGTO (CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, CODCOB, DATA, TIPODOC, VALOR) ' +
    'VALUES (:CODFILIAL, :NUMCAIXA, :NUMCAIXAFISCAL, :CODCOB, :DATA, :TIPODOC, :VALOR)';
  { No caixa Windows o total do dia vem do GDB (SET VALOR = total local). Aqui o servidor só vê uma venda
    por vez, então soma a venda ao que já está no WinThor. }
  SQL_ORA_MEIOSPAGTO_SOMA =
    'UPDATE PCMEIOSPAGTO SET VALOR = NVL(VALOR, 0) + :VALOR ' +
    ' WHERE CODFILIAL = :CODFILIAL AND NUMCAIXA = :NUMCAIXA AND NUMCAIXAFISCAL = :NUMCAIXAFISCAL ' +
    '   AND CODCOB = :CODCOB AND DATA = :DATA AND TIPODOC = :TIPODOC';

  JUSTIFICATIVA_DUPLA = 'NFC-e substituida pela emitida em contingencia off-line (SEFAZ sem resposta)';

type
  ETentarDepois = class(Exception);

{ ---------------------------------------------------------------- comuns }

function Resposta(AEvento: TJSONObject; AOk: Boolean; const AMensagem: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', LerStr(AEvento, 'id'));
  Result.AddPair('tipo', LerStr(AEvento, 'tipo'));
  Result.AddPair('ok', TJSONBool.Create(AOk));
  Result.AddPair('mensagem', AMensagem);
end;

function Contexto(P: TPassagem; ACodFunc: Integer): TContextoPDV;
var
  Op: TOperador;
begin
  Op := Default(TOperador);
  Op.CodFunc := ACodFunc;
  Result := P.Contexto(Op);
end;

procedure CopiarValor(AParam: TFDParam; AField: TField);
begin
  if AField.IsNull then
  begin
    AParam.DataType := AField.DataType;
    AParam.Clear;
  end
  else
    case AField.DataType of
      ftDate, ftDateTime, ftTimeStamp:
        AParam.AsDate := DateOf(AField.AsDateTime);
      ftSmallint, ftInteger, ftWord, ftLargeint:
        AParam.AsInteger := AField.AsInteger;
      ftFloat, ftCurrency, ftBCD, ftFMTBcd:
        AParam.AsFloat := AField.AsFloat;
    else
      AParam.AsString := AField.AsString;
    end;
end;

procedure ParamsDe(AQ: TFDQuery; AOrigem: TDataSet);
var
  I: Integer;
begin
  for I := 0 to AQ.Params.Count - 1 do
    CopiarValor(AQ.Params[I], AOrigem.FieldByName(AQ.Params[I].Name));
end;

function QueryDetalhes(P: TPassagem): TFDQuery;
begin
  Result := P.Conexoes.NovaQueryLocal;
  Result.SQL.Text :=
    'SELECT CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, COO, CCF, GNF, CODCOB, VALORPAGO, INDICADORESTORNO, ' +
    '       VALORESTORNO, TIPO, DATA, IMPORTADO, CODBANCO, CODFUNC FROM PCDETALHECUPOM';
  Result.Open;
end;

{ Algum PCDETALHECUPOM do banco de passagem já está no Oracle? }
function DetalhesNoOracle(P: TPassagem): Boolean;
var
  QL, QO: TFDQuery;
begin
  Result := False;
  QL := QueryDetalhes(P);
  QO := P.Conexoes.NovaQueryWinThor;
  try
    QO.SQL.Text := SQL_ORA_DETALHE_EXISTE;
    while (not QL.Eof) and not Result do
    begin
      ParamsDe(QO, QL);
      QO.Open;
      Result := not QO.IsEmpty;
      QO.Close;
      QL.Next;
    end;
  finally
    QO.Free;
    QL.Free;
  end;
end;

{ PCDETALHECUPOM do banco de passagem → Oracle, só o que ainda não está lá (ExportarDetalheCupom). }
procedure EnviarDetalhes(P: TPassagem);
var
  QL, QO: TFDQuery;
begin
  QL := QueryDetalhes(P);
  QO := P.Conexoes.NovaQueryWinThor;
  try
    while not QL.Eof do
    begin
      QO.SQL.Text := SQL_ORA_DETALHE_EXISTE;
      ParamsDe(QO, QL);
      QO.Open;
      if QO.IsEmpty then
      begin
        QO.Close;
        QO.SQL.Text := SQL_ORA_DETALHE_INS;
        ParamsDe(QO, QL);
        QO.ExecSQL;
      end
      else
        QO.Close;
      QL.Next;
    end;
  finally
    QO.Free;
    QL.Free;
  end;
end;

{ PCMEIOSPAGTO do banco de passagem (só a venda) somado ao total do dia no Oracle. }
procedure SomarMeiosPagto(P: TPassagem);
var
  QL, QO: TFDQuery;
  Existe: Boolean;
begin
  QL := P.Conexoes.NovaQueryLocal;
  QO := P.Conexoes.NovaQueryWinThor;
  try
    QL.SQL.Text := 'SELECT CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, CODCOB, DATA, TIPODOC, VALOR FROM PCMEIOSPAGTO';
    QL.Open;
    while not QL.Eof do
    begin
      QO.SQL.Text := SQL_ORA_MEIOSPAGTO_SEL;
      ParamsDe(QO, QL);
      QO.Open;
      Existe := not QO.IsEmpty;
      QO.Close;
      if Existe then
        QO.SQL.Text := SQL_ORA_MEIOSPAGTO_SOMA
      else
        QO.SQL.Text := SQL_ORA_MEIOSPAGTO_INS;
      ParamsDe(QO, QL);
      QO.ExecSQL;
      QL.Next;
    end;
  finally
    QO.Free;
    QL.Free;
  end;
end;

{ ---------------------------------------------------------------- venda }

procedure CarregarCadastros(P: TPassagem; ACad: TJSONObject);
var
  T: string;
begin
  if ACad = nil then
    Exit;
  for T in TArray<string>.Create('PRODUTO', 'EMBALAGEM', 'ESTOQUE', 'TABPR', 'TRIBUTACAO', 'COBRANCA',
    'CLIENTE', 'PLANOPAGTO') do
    P.InserirLinhas(T, LerArr(ACad, T));
end;

function MontarVenda(P: TPassagem; B: TJSONObject; ANumNota: Integer): TVendaBalcao;
var
  Cad: TRepoCadastros;
  It, Pg, Cons, Tef: TJSONObject;
  A: TJSONValue;
  Item: TItemVenda;
  Pag: TPagamentoVenda;
  Cob: TCobranca;
  Cod: string;
begin
  Result := Default(TVendaBalcao);
  Result.CodCli := LerInt(B, 'codCli');
  Result.CodVend := LerInt(B, 'codVend');
  Result.CodSup := LerInt(B, 'codSup');
  Result.CodPlPag := LerInt(B, 'codPlPag');
  Result.CodCob := LerStr(B, 'codCob', 'D');
  Result.NumRegiao := LerInt(B, 'numRegiao');
  Result.HoraInicio := LerDataTexto(LerStr(B, 'horaInicio'), LerDataTexto(LerStr(B, 'dataHora'), Now));
  Result.VlDesconto := ArredondaValor(LerNum(B, 'desconto'));
  Result.CodFuncLibDesc := LerInt(B, 'codFuncLibDesc');
  Cons := LerObj(B, 'consumidor');
  if (Cons <> nil) and (Trim(LerStr(Cons, 'cpf')) <> '') then
  begin
    Result.Consumidor.Informado := True;
    Result.Consumidor.CgcEnt := Trim(LerStr(Cons, 'cpf'));
    Result.Consumidor.Cliente := LerStr(Cons, 'nome', 'CONSUMIDOR FINAL');
  end;

  if (LerArr(B, 'itens') = nil) or (LerArr(B, 'pagamentos') = nil) then
    raise EErroApi.Create(422, Format('Nota %d sem itens ou sem pagamentos.', [ANumNota]));
  Cad := TRepoCadastros.Create(P.Conexoes);
  try
    for A in LerArr(B, 'itens') do
    begin
      It := A as TJSONObject;
      Item := Default(TItemVenda);
      Cod := LerStr(It, 'codbarra');
      if (Cod = '') or not Cad.BuscarProduto(Cod, P.Caixa.CodFilial, Result.NumRegiao, Item.Produto) then
      begin
        Cod := LerStr(It, 'codprod');
        if not Cad.BuscarProduto(Cod, P.Caixa.CodFilial, Result.NumRegiao, Item.Produto) then
          raise EErroApi.Create(422, Format('Nota %d: o POS não mandou o cadastro do produto %s (PRODUTO, ' +
            'EMBALAGEM, ESTOQUE, TABPR, TRIBUTACAO).', [ANumNota, Cod]));
      end;
      { Preço e total como saíram na NFC-e do POS (a carga pode ter mudado o preço depois). }
      Item.Produto.PVenda := LerNum(It, 'preco', Item.Produto.PVenda);
      Item.Qtde := LerNum(It, 'qtde', 1);
      Item.Total := ArredondaValor(LerNum(It, 'total', Item.Produto.PVenda * Item.Qtde));
      Result.Itens := Result.Itens + [Item];
    end;
    for A in LerArr(B, 'pagamentos') do
    begin
      Pg := A as TJSONObject;
      Pag := Default(TPagamentoVenda);
      Pag.CodCob := LerStr(Pg, 'codcob');
      if Cad.BuscarCobranca(Pag.CodCob, Cob) then
      begin
        Pag.Descricao := Cob.Descricao;
        Pag.CodCobSefaz := Cob.CodCobSefaz;
        Pag.NomeCarteiraDigital := Cob.NomeCarteiraDigital;
      end;
      Pag.Valor := ArredondaValor(LerNum(Pg, 'valor'));
      Pag.ValorEntregue := ArredondaValor(LerNum(Pg, 'valorEntregue', Pag.Valor));
      Pag.Troco := ArredondaValor(LerNum(Pg, 'troco'));
      { PIX do Payment Hub (como o fechamento do PDV Windows grava em CRECEBER). }
      Tef := LerObj(Pg, 'pix');
      if Tef <> nil then
      begin
        Pag.CarteiraDigital := True;
        Pag.NsuPagDigital := LerStr(Tef, 'nsu');
        Pag.NumTransPagDigital := LerStr(Tef, 'transacao');
        Pag.ProcessadorTransPagDigital := LerStr(Tef, 'processador');
        if Pag.CodCobSefaz = '' then
          Pag.CodCobSefaz := '17';
      end;
      { Cartão Getnet do POS: NSU/autorização/bandeira no CRECEBER, como o 2030 no TEF. }
      Tef := LerObj(Pg, 'tef');
      if (Tef <> nil) and (Trim(LerStr(Tef, 'nsu')) <> '') then
      begin
        Pag.Tef := 'S';
        Pag.PosTef := 'S';
        Pag.NsuTef := LerStr(Tef, 'nsu');
        Pag.CodAutorizacaoTef := LerStr(Tef, 'autorizacao');
        Pag.CodBandeiraTef := LerStr(Tef, 'codigoBandeira', LerStr(Tef, 'bandeira'));
        Pag.TipoOperacaoTef := LerStr(Tef, 'tipo');
        { Getnet manda 11/12/13 no crédito; o 2030 grava 01 crédito e 02 débito. }
        if (Pag.TipoOperacaoTef = '11') or (Pag.TipoOperacaoTef = '12') or
          (Pag.TipoOperacaoTef = '13') then
          Pag.TipoOperacaoTef := '01';
        Pag.NsuHost := LerStr(Tef, 'nsuHost', Pag.NsuTef);
        Pag.SerialPos := LerStr(Tef, 'serialPos');
        Pag.QtParcelas := Integer(LerInt(Tef, 'parcelas', 1));
        if Pag.QtParcelas < 1 then
          Pag.QtParcelas := 1;
        if Pag.QtParcelas > 1 then
          Pag.ParcelamentoTef := 'S'
        else
          Pag.ParcelamentoTef := 'N';
        Pag.PrestTef := 1;
      end;
      Result.Pagamentos := Result.Pagamentos + [Pag];
    end;
  finally
    Cad.Free;
  end;
  if Length(Result.Itens) = 0 then
    raise EErroApi.Create(422, Format('Nota %d sem itens.', [ANumNota]));
end;

{ O TRepoVendaLocal.Gravar usa Now; a venda do POS guarda a data e a hora em que aconteceu. }
procedure AjustarDatas(P: TPassagem; ANumNota: Integer; AData: TDateTime);
begin
  P.Executar('UPDATE NFSAID SET DTSAIDA = :D, DTENTREGA = :DH, HORAEMISSAO = :H1, HORAFIM = :H2 ' +
    'WHERE NUMNOTA = :N',
    procedure(Q: TFDQuery)
    begin
      Q.ParamByName('D').AsDate := DateOf(AData);
      Q.ParamByName('DH').AsDateTime := AData;
      Q.ParamByName('H1').AsString := FormatDateTime('h:n:s', AData);
      Q.ParamByName('H2').AsString := FormatDateTime('hh:nn:ss', AData);
      Q.ParamByName('N').AsInteger := ANumNota;
    end);
  P.Executar('UPDATE PCMEIOSPAGTO SET DATA = :D',
    procedure(Q: TFDQuery)
    begin
      Q.ParamByName('D').AsDate := DateOf(AData);
    end);
  P.Executar('UPDATE PCDETALHECUPOM SET DATA = :D',
    procedure(Q: TFDQuery)
    begin
      Q.ParamByName('D').AsDate := DateOf(AData);
    end);
end;

{ Garante a NFC-e autorizada antes de a venda entrar no WinThor. }
function GarantirNFCe(P: TPassagem; const ACtx: TContextoPDV; NF: TJSONObject): TRetornoSefaz;
var
  ChaveNormal, Xml: string;
  Cons, Canc: TRetornoSefaz;
begin
  Result := Default(TRetornoSefaz);
  if NF = nil then
    raise EErroApi.Create(422, 'Venda sem NFC-e.');
  Result.Chave := LerStr(NF, 'chave');
  Result.TpEmis := LerStr(NF, 'tpEmis', '9');
  Result.QRCode := LerStr(NF, 'qrCode');
  if LerBool(NF, 'autorizada') and (LerStr(NF, 'protocolo') <> '') then
  begin
    { Autorizada on-line pelo POS (via /nfce/autorizar). }
    Result.Comunicou := True;
    Result.Autorizada := True;
    Result.CStat := 100;
    Result.Protocolo := LerStr(NF, 'protocolo');
    Exit;
  end;

  { Contingência depois de uma tentativa normal sem resposta: a chave normal não pode valer junto. }
  ChaveNormal := LerStr(NF, 'chaveNormal');
  if (ChaveNormal <> '') and (ChaveNormal <> Result.Chave) then
  begin
    Cons := ConsultarChave(ConfigPDV, ACtx, ChaveNormal);
    if not Cons.Comunicou then
      raise ETentarDepois.Create('SEFAZ sem resposta na consulta da NFC-e normal: ' + Cons.XMotivo);
    if Cons.Autorizada then
    begin
      Canc := CancelarChave(ConfigPDV, ACtx, ChaveNormal, Cons.Protocolo, JUSTIFICATIVA_DUPLA);
      if not Canc.Cancelada then
      begin
        if not Canc.Comunicou then
          raise ETentarDepois.Create('SEFAZ sem resposta no cancelamento da NFC-e normal: ' + Canc.XMotivo);
        raise EErroApi.Create(422, Format('A NFC-e normal %s foi autorizada e a SEFAZ recusou o cancelamento ' +
          '(cStat %d %s). Cancele pelo WinThor antes de reenviar.', [ChaveNormal, Canc.CStat, Canc.XMotivo]));
      end;
    end;
  end;

  Xml := LerStr(NF, 'xml');
  if Xml = '' then
    raise EErroApi.Create(422, 'Venda sem o XML da NFC-e.');
  Result := TransmitirXml(ConfigPDV, ACtx, Xml);
  if not Result.Comunicou then
    raise ETentarDepois.Create('SEFAZ sem resposta: ' + Result.XMotivo);
  if not Result.Autorizada then
    raise EErroApi.Create(422, Format('NFC-e %s rejeitada pela SEFAZ: cStat %d %s',
      [Result.Chave, Result.CStat, Result.XMotivo]));
end;

function EventoVenda(P: TPassagem; B: TJSONObject): TJSONObject;
var
  NumNota, Gravada: Integer;
  DataVenda: TDateTime;
  Ctx: TContextoPDV;
  Venda: TVendaBalcao;
  Local: TRepoVendaLocal;
  WinThor: TRepoVendaWinThor;
  Envio: TEnvioNota;
  NFCe: TRetornoSefaz;
begin
  NumNota := LerInt(B, 'numNota');
  if NumNota <= 0 then
    raise EErroApi.Create(422, 'Número da nota inválido.');
  DataVenda := LerDataTexto(LerStr(B, 'dataHora'), Now);
  P.PrepararParametro(LerObj(B, 'parametro'));
  { O TRepoVendaLocal.Gravar reserva PARAMETRO.PROXNUMAUX: é o número que o POS já usou. }
  P.Executar('UPDATE PARAMETRO SET PROXNUMAUX = :N',
    procedure(Q: TFDQuery)
    begin
      Q.ParamByName('N').AsInteger := NumNota;
    end);
  CarregarCadastros(P, LerObj(B, 'cadastros'));
  Ctx := Contexto(P, LerInt(B, 'codFunc'));

  NFCe := GarantirNFCe(P, Ctx, LerObj(B, 'nfce'));

  Venda := MontarVenda(P, B, NumNota);
  Venda.RatearRodape;
  Local := TRepoVendaLocal.Create(P.Conexoes);
  try
    Gravada := Local.Gravar(Ctx, Venda, ConfigPDV.VersaoRotina);
    if Gravada <> NumNota then
      raise EErroApi.Create(409, Format('O caixa gravou a nota %d no lugar da %d.', [Gravada, NumNota]));
    if Venda.Consumidor.Informado then
      Local.GravarConsumidor(NumNota, Venda.Consumidor);
    AjustarDatas(P, NumNota, DataVenda);
    Local.AtualizarDadosNFCe(NumNota, NFCe.ComoResultado);
  finally
    Local.Free;
  end;

  { Uma transação do Oracle para tudo (as de dentro do Enviar viram savepoint): ou a venda entra
    inteira, com meios de pagamento e detalhe do cupom, ou nada entra e o POS manda de novo. }
  P.Conexoes.WinThor.StartTransaction;
  try
    WinThor := TRepoVendaWinThor.Create(P.Conexoes, ConfigPDV.VersaoRotina);
    try
      Envio := WinThor.Enviar(Ctx, NumNota);
    finally
      WinThor.Free;
    end;
    if not Envio.JaExistia then
    begin
      SomarMeiosPagto(P);
      EnviarDetalhes(P);
    end;
    P.Conexoes.WinThor.Commit;
  except
    if P.Conexoes.WinThor.InTransaction then
      P.Conexoes.WinThor.Rollback;
    raise;
  end;

  Result := Resposta(B, True, IfThen(Envio.JaExistia, 'A nota já estava no WinThor.', 'Venda enviada ao WinThor.'));
  Result.AddPair('numNota', TJSONNumber.Create(NumNota));
  Result.AddPair('numTransVenda', TJSONNumber.Create(Envio.NumTransVenda));
  Result.AddPair('numPed', TJSONNumber.Create(Envio.NumPed));
  Result.AddPair('jaExistia', TJSONBool.Create(Envio.JaExistia));
  Result.AddPair('nfce', NFCe.ToJSON);
end;

{ ---------------------------------------------------------------- caixa }

function EventoMovimento(P: TPassagem; B: TJSONObject): TJSONObject;
var
  Det: TJSONObject;
  Par: TParametrosPDV;
  Exp: TRepoExportacao;
  Erros: string;
  JaExistia: Boolean;
  Tipo: string;
begin
  Det := LerObj(B, 'detalhe');
  if Det = nil then
    raise EErroApi.Create(422, 'Movimento sem o PCDETALHECUPOM.');
  Tipo := UpperCase(LerStr(Det, 'TIPO'));
  if (Tipo <> 'A') and (Tipo <> 'U') then
    raise EErroApi.Create(422, 'Movimento de caixa inválido (TIPO A = sangria, U = suprimento).');
  P.PrepararParametro(LerObj(B, 'parametro'));
  P.InserirLinha('PCDETALHECUPOM', Det);
  { A linha é sempre deste caixa e entra como pendente para o ExportarSangriaSuprimento. }
  P.Executar('UPDATE PCDETALHECUPOM SET CODFILIAL = :F, NUMCAIXA = :C, NUMCAIXAFISCAL = :CF, IMPORTADO = ''N''',
    procedure(Q: TFDQuery)
    begin
      Q.ParamByName('F').AsString := P.Caixa.CodFilial;
      Q.ParamByName('C').AsInteger := P.Caixa.NumCx;
      Q.ParamByName('CF').AsInteger := P.Caixa.NumCxFiscal;
    end);

  { GRAVARMEIOSPAGTO da sangria/suprimento (TRepoCaixa.RegistrarMovimento): CODCOB D, 'Comprovante Nao Fiscal'. }
  P.Executar('INSERT INTO PCMEIOSPAGTO (CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, CODCOB, DATA, TIPODOC, VALOR) ' +
    'SELECT CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, ''D'', DATA, ''Comprovante Nao Fiscal'', VALORPAGO FROM PCDETALHECUPOM');

  Par := Default(TParametrosPDV);
  Par.CodFilial := P.Caixa.CodFilial;
  Par.NumCx := P.Caixa.NumCx;
  Par.NumCxFiscal := P.Caixa.NumCxFiscal;

  JaExistia := DetalhesNoOracle(P);
  if not JaExistia then
  begin
    { Como no ExportarCaixa do PDV Windows: primeiro a sangria/suprimento (PCVALECX, PCESTCR, PCMOVCR,
      e IMPORTADO = 'S' no banco de passagem), depois o PCDETALHECUPOM. Uma transação só. }
    P.Conexoes.WinThor.StartTransaction;
    try
      Exp := TRepoExportacao.Create(P.Conexoes, Par);
      try
        Erros := Exp.ExportarSangriaSuprimento;
      finally
        Exp.Free;
      end;
      if Erros <> '' then
        raise EErroApi.Create(422, Erros);
      SomarMeiosPagto(P);
      EnviarDetalhes(P);
      P.Conexoes.WinThor.Commit;
    except
      if P.Conexoes.WinThor.InTransaction then
        P.Conexoes.WinThor.Rollback;
      raise;
    end;
  end;
  Result := Resposta(B, True, IfThen(JaExistia, 'O movimento já estava no WinThor.',
    IfThen(Tipo = 'A', 'Sangria', 'Suprimento') + ' enviado ao WinThor.'));
  Result.AddPair('jaExistia', TJSONBool.Create(JaExistia));
end;

function EventoCaixa(P: TPassagem; B: TJSONObject; AAbertura: Boolean): TJSONObject;
var
  Repo: TRepoCaixa;
begin
  Repo := TRepoCaixa.Create(P.Conexoes);
  try
    if AAbertura then
      Repo.AtualizarPCCAIXA(P.Caixa.NumCx, LerInt(B, 'codFunc'))
    else
      Repo.AtualizarPCCAIXA(P.Caixa.NumCx, 0);
  finally
    Repo.Free;
  end;
  Result := Resposta(B, True, IfThen(AAbertura, 'Operador no PCCAIXA.', 'Caixa liberado no PCCAIXA.'));
end;

function ProcessarEvento(P: TPassagem; AEvento: TJSONObject): TJSONObject;
var
  Tipo: string;
begin
  Tipo := LowerCase(LerStr(AEvento, 'tipo'));
  try
    P.GarantirOracle;
    if Tipo = 'venda' then
      Result := EventoVenda(P, AEvento)
    else if Tipo = 'movimento' then
      Result := EventoMovimento(P, AEvento)
    else if Tipo = 'abertura' then
      Result := EventoCaixa(P, AEvento, True)
    else if Tipo = 'fechamento' then
      Result := EventoCaixa(P, AEvento, False)
    else
      raise EErroApi.Create(422, 'Evento desconhecido: ' + Tipo);
  except
    on E: ETentarDepois do
    begin
      Result := Resposta(AEvento, False, E.Message);
      Result.AddPair('tentarDepois', TJSONBool.Create(True));
    end;
    on E: EErroApi do
    begin
      Result := Resposta(AEvento, False, E.Message);
      Result.AddPair('tentarDepois', TJSONBool.Create(E.Status = 503));
    end;
    on E: Exception do
    begin
      Result := Resposta(AEvento, False, E.ClassName + ': ' + E.Message);
      { Erro do Oracle (rede, trava): tenta de novo; o POS mostra a mensagem se repetir. }
      Result.AddPair('tentarDepois', TJSONBool.Create(True));
    end;
  end;
end;

end.
