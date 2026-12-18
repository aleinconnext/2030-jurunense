unit uApi.Espelho;

(* Espelho do Firebird do caixa para o SQLite do smart POS.

   Carga (como o F5 do PDV): o servidor roda o TRepoImportacao (WinThor -> GDB do terminal) e o POS baixa
   do GDB só as tabelas e colunas de que precisa para vender sozinho. Os nomes das tabelas e das colunas
   são os mesmos do Firebird, para a venda feita no POS voltar ao GDB sem "de-para".

   Fora do espelho, de propósito:
     - PARAMETRO.CERTIFICADOA1/SENHACERTIFICADO/TOKEN*: vão só pelo /sync/contexto (o POS guarda no
       Android Keystore);
     - EMPREGADO.SENHA: vai como hash (SHA-256 de serial|matrícula|senha), para o login e a senha de
       supervisor funcionarem off-line sem a senha aberta no aparelho;
     - Hub/PIX: o PIX depende da internet, então fica só no modo on-line. *)

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Hash, System.Math, Data.DB,
  FireDAC.Comp.Client, uPDV.Tipos, uPDV.Conexoes;

type
  TTabelaEspelho = record
    Nome: string;
    Colunas: string;
    Filtro: string;   // pode usar :CODFILIAL e :NUMREGIAO
    Ordem: string;
    Movimento: Boolean; // True: o POS cria vazia e grava a venda off-line nela
  end;

const
  TABELAS_ESPELHO: array[0..12] of TTabelaEspelho = (
    (Nome: 'PARAMETRO';
     Colunas: 'CODFILIAL, NUMCX, NUMCXFISCAL, SERIE, ESTADO, EMPRESA, CPFCNPJ, IE, CONSUMIDORFINAL, ' +
              'CODVENDEDOR, AMBIENTE, CODCONTCLI, CANCELARITEM, CANCELARVENDA, CODIBGECIDADE, ENDERECO, ' +
              'NUMERO, BAIRRO, CIDADE, CEP, TELEFONE, REGIME, VINCULAPAGTONFE, VERSAOLAYOUTNFCE, ' +
              'VERSAOQRCODE, PROXNUMAUX, NUMREGIAOTRIBUTACAO, PESQUISAPRODUTO, USATRIBUTACAOPORUF';
     Filtro: ''; Ordem: ''; Movimento: False),
    (Nome: 'PRODUTO';
     Colunas: 'CODPROD, DESCRICAO, ACEITAVENDAFRACAO, PROIBIDAVENDA, DTEXCLUSAO, PESO, VOLUME, NBM, ' +
              'CODCEST, PERPIS, PERCOFINS, CODSITTRIBPISCOFINS, PCOMREP1';
     Filtro: 'DTEXCLUSAO IS NULL'; Ordem: 'CODPROD'; Movimento: False),
    (Nome: 'EMBALAGEM';
     Colunas: 'CODPROD, CODBARRA, EMBALAGEM, UNIDADE, QTUNIT, PVENDA, POFERTA, DTOFERTAINI, DTOFERTAFIM, EXCLUIDO';
     Filtro: 'COALESCE(EXCLUIDO, ''N'') <> ''S'''; Ordem: 'CODPROD, CODBARRA'; Movimento: False),
    (Nome: 'ESTOQUE';
     Colunas: 'CODPROD, CODFILIAL, CUSTOCONT, CUSTOREAL, CUSTOFIN, CUSTOREP, CUSTOULTENT';
     Filtro: 'CODFILIAL = :CODFILIAL'; Ordem: 'CODPROD'; Movimento: False),
    (Nome: 'TABPR';
     Colunas: 'CODPROD, NUMREGIAO, CODST';
     Filtro: 'NUMREGIAO = :NUMREGIAO'; Ordem: 'CODPROD'; Movimento: False),
    (Nome: 'TRIBUTACAO';
     Colunas: 'CODTRIBUT, SITTRIBUT, ALIQICMS, ALIQICMS1, ALIQICMS2, PERBASERED, CODFISCALEST, CODICMTAB, ' +
              'PERCTRIBUTOS, CODECFREDUZIDO, IVA, PAUTA, PERCBASEREDST, PERDESCCUSTO';
     Filtro: ''; Ordem: 'CODTRIBUT'; Movimento: False),
    (Nome: 'CLIENTE';
     Colunas: 'CODCLI, CLIENTE, CPFCNPJ, VLDISP, CODPLPAG, CODCOB, CODVEND, NUMREGIAO, CODPRACA, BLOQ';
     Filtro: ''; Ordem: 'CODCLI'; Movimento: False),
    (Nome: 'COBRANCA';
     Colunas: 'CODCOB, DESCRICAO, CODCOBSEFAZ, CARTAO, CARTEIRADIGITAL, NOMECARTEIRADIGITAL';
     Filtro: ''; Ordem: 'CODCOB'; Movimento: False),
    (Nome: 'PLANOPAGTO';
     Colunas: 'CODPLPAG, DESCRICAO, NUMDIAS, TIPOPRAZO';
     Filtro: ''; Ordem: 'CODPLPAG'; Movimento: False),
    (Nome: 'EMPREGADO';
     Colunas: 'CODFUNC, NOME, USUARIO, SENHA, CODVEND, CODSUP, CODSETOR, DTEXPIRASENHA, SITUACAO, SITUACAO_RCA';
     Filtro: ''; Ordem: 'CODFUNC'; Movimento: False),
    (Nome: 'NFSAID';
     Colunas: 'NUMNOTA, DTSAIDA, HORAINICIO, CODCLI, CODVEND, CODFUNC, CODCOB, CODPLPAG, VLTOTAL, VLDESCONTO, ' +
              'CHAVENFCE, PROTOCOLONFCE, QRCODENFCE, SITUACAONFCE, TIPOEMISSAO';
     Filtro: '1 = 0'; Ordem: ''; Movimento: True),
    (Nome: 'SAIDAI';
     Colunas: 'NUMNOTA, NUMSEQ, CODPROD, CODBARRA, QT, PVENDA, PTABELA, CODST, PERICM';
     Filtro: '1 = 0'; Ordem: ''; Movimento: True),
    (Nome: 'CRECEBER';
     Colunas: 'NUMNOTA, CODCOB, VALOR, VLAUX';
     Filtro: '1 = 0'; Ordem: ''; Movimento: True));

  TAMANHO_PAGINA_PADRAO = 2000;

{ Lista das tabelas do espelho com as colunas e o tipo SQLite de cada uma (lido do próprio GDB). }
function SchemaEspelho(AConexoes: TConexoes; const AContexto: TContextoPDV; ANumRegiao: Integer): TJSONArray;
{ Uma página de uma tabela: {"tabela","colunas":[...],"linhas":[[...]],"fim":true|false}. }
function PaginaEspelho(AConexoes: TConexoes; const AContexto: TContextoPDV; ANumRegiao: Integer;
  const ASerial, ATabela: string; APagina, ATamanho: Integer): TJSONObject;
{ Hash da senha para o POS conferir off-line: SHA-256 de "serial|matrícula|SENHA" (senha em maiúscula,
  como o EMPREGADO grava e o TServicoLogin.SenhaConfere compara). }
function HashSenhaOffline(const ASerial: string; ACodFunc: Integer; const ASenha: string): string;

implementation

function HashSenhaOffline(const ASerial: string; ACodFunc: Integer; const ASenha: string): string;
begin
  Result := UpperCase(THashSHA2.GetHashString(UpperCase(Trim(ASerial)) + '|' + IntToStr(ACodFunc) + '|' +
    UpperCase(Trim(ASenha)), THashSHA2.TSHA2Version.SHA256));
end;

function AcharTabela(const ANome: string; out ATabela: TTabelaEspelho): Boolean;
var
  T: TTabelaEspelho;
begin
  for T in TABELAS_ESPELHO do
    if SameText(T.Nome, ANome) then
    begin
      ATabela := T;
      Exit(True);
    end;
  Result := False;
end;

function TipoSQLite(AField: TField): string;
begin
  case AField.DataType of
    ftSmallint, ftInteger, ftWord, ftLargeint, ftShortint, ftLongWord, ftAutoInc, ftBoolean:
      Result := 'INTEGER';
    ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftExtended, ftSingle:
      Result := 'REAL';
  else
    Result := 'TEXT';
  end;
end;

function MontarSelect(const T: TTabelaEspelho; AComFiltro: Boolean): string;
begin
  Result := 'SELECT ' + T.Colunas + ' FROM ' + T.Nome;
  if AComFiltro and (T.Filtro <> '') then
    Result := Result + ' WHERE ' + T.Filtro;
end;

procedure PassarParametros(Q: TFDQuery; const AContexto: TContextoPDV; ANumRegiao: Integer);
begin
  if Q.Params.FindParam('CODFILIAL') <> nil then
    Q.ParamByName('CODFILIAL').AsString := AContexto.Parametros.CodFilial;
  if Q.Params.FindParam('NUMREGIAO') <> nil then
    Q.ParamByName('NUMREGIAO').AsInteger := ANumRegiao;
end;

function ColunasJson(Q: TFDQuery): TJSONArray;
var
  I: Integer;
  C: TJSONObject;
begin
  Result := TJSONArray.Create;
  for I := 0 to Q.FieldCount - 1 do
  begin
    C := TJSONObject.Create;
    C.AddPair('nome', UpperCase(Q.Fields[I].FieldName));
    C.AddPair('tipo', TipoSQLite(Q.Fields[I]));
    Result.AddElement(C);
  end;
end;

function SchemaEspelho(AConexoes: TConexoes; const AContexto: TContextoPDV; ANumRegiao: Integer): TJSONArray;
var
  T: TTabelaEspelho;
  Q: TFDQuery;
  O: TJSONObject;
begin
  Result := TJSONArray.Create;
  try
    for T in TABELAS_ESPELHO do
    begin
      Q := AConexoes.NovaQueryLocal;
      try
        { Só a estrutura: WHERE 1 = 0 devolve as colunas com o tipo do GDB, sem linhas. }
        Q.SQL.Text := MontarSelect(T, False) + ' WHERE 1 = 0';
        Q.Open;
        O := TJSONObject.Create;
        O.AddPair('tabela', T.Nome);
        O.AddPair('movimento', TJSONBool.Create(T.Movimento));
        O.AddPair('colunas', ColunasJson(Q));
        Result.AddElement(O);
      finally
        Q.Free;
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function ValorJson(AField: TField): TJSONValue;
begin
  if AField.IsNull then
    Exit(TJSONNull.Create);
  case AField.DataType of
    ftSmallint, ftInteger, ftWord, ftLargeint, ftShortint, ftLongWord, ftAutoInc:
      Result := TJSONNumber.Create(AField.AsLargeInt);
    ftBoolean:
      Result := TJSONNumber.Create(IfThen(AField.AsBoolean, 1, 0));
    ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftExtended, ftSingle:
      Result := TJSONNumber.Create(AField.AsFloat);
    ftDate:
      Result := TJSONString.Create(FormatDateTime('yyyy-mm-dd', AField.AsDateTime));
    ftDateTime, ftTimeStamp:
      Result := TJSONString.Create(FormatDateTime('yyyy-mm-dd hh:nn:ss', AField.AsDateTime));
    ftTime:
      Result := TJSONString.Create(FormatDateTime('hh:nn:ss', AField.AsDateTime));
    ftBlob, ftGraphic, ftVarBytes, ftBytes:
      Result := TJSONNull.Create; // nada binário vai para o POS
  else
    Result := TJSONString.Create(TrimRight(AField.AsString));
  end;
end;

function PaginaEspelho(AConexoes: TConexoes; const AContexto: TContextoPDV; ANumRegiao: Integer;
  const ASerial, ATabela: string; APagina, ATamanho: Integer): TJSONObject;
var
  T: TTabelaEspelho;
  Q: TFDQuery;
  Linhas, L: TJSONArray;
  I, Lidas: Integer;
  Senha, CodFunc: TField;
begin
  if not AcharTabela(ATabela, T) then
    raise EArgumentException.CreateFmt('Tabela %s não faz parte do espelho do POS.', [ATabela]);
  if ATamanho <= 0 then
    ATamanho := TAMANHO_PAGINA_PADRAO;
  ATamanho := Min(ATamanho, 10000);
  APagina := Max(APagina, 0);

  Q := AConexoes.NovaQueryLocal;
  try
    { Firebird 2.5: FIRST/SKIP com ORDER BY estável pela chave. }
    Q.SQL.Text := Format('SELECT FIRST %d SKIP %d ', [ATamanho, APagina * ATamanho]) +
      Copy(MontarSelect(T, True), Length('SELECT ') + 1, MaxInt);
    if T.Ordem <> '' then
      Q.SQL.Text := Q.SQL.Text + ' ORDER BY ' + T.Ordem;
    PassarParametros(Q, AContexto, ANumRegiao);
    Q.Open;

    Result := TJSONObject.Create;
    Result.AddPair('tabela', T.Nome);
    Result.AddPair('pagina', TJSONNumber.Create(APagina));
    Result.AddPair('colunas', ColunasJson(Q));
    Linhas := TJSONArray.Create;
    Result.AddPair('linhas', Linhas);

    Senha := nil;
    CodFunc := nil;
    if SameText(T.Nome, 'EMPREGADO') then
    begin
      Senha := Q.FindField('SENHA');
      CodFunc := Q.FindField('CODFUNC');
    end;

    Lidas := 0;
    while not Q.Eof do
    begin
      L := TJSONArray.Create;
      for I := 0 to Q.FieldCount - 1 do
        if (Q.Fields[I] = Senha) and (CodFunc <> nil) then
        begin
          if Senha.IsNull then
            L.AddElement(TJSONNull.Create)
          else
            L.AddElement(TJSONString.Create(HashSenhaOffline(ASerial, CodFunc.AsInteger, Senha.AsString)));
        end
        else
          L.AddElement(ValorJson(Q.Fields[I]));
      Linhas.AddElement(L);
      Inc(Lidas);
      Q.Next;
    end;
    Result.AddPair('fim', TJSONBool.Create(Lidas < ATamanho));
  finally
    Q.Free;
  end;
end;

end.
