unit uPDV.Repo.Caixa;

{ Abertura e fechamento da sessão do caixa, como o 2030:

  Login (Tfrm00002.actEntrarExecute, depois de autenticar):
    Firebird: UPDATE PARAMETRO SET CODFUNC = :CODFUNC, DTFIM = NULL, DTINICIO = CURRENT_TIMESTAMP
              [, POSICAO = 'A']   -- só quando PARAMETRO.CONTROLARABERTURACX <> 'S'
    Oracle (se on-line): UPDATE PCCAIXA SET CODFUNCCX = :CODFUNCCX WHERE NUMCAIXA = :NUMCAIXA
  O 2030 grava também TIPOIMP (tipo escolhido no login) e CODVENDEDOR; aqui os dois ficam como estão
  no PARAMETRO, porque o PDV novo não troca o tipo de impressão no login.

  Saída (Tfrm00001.FormClose):
    Oracle (se on-line): UPDATE PCCAIXA SET CODFUNCCX = NULL WHERE NUMCAIXA = :NUMCAIXA
    Firebird: UPDATE PARAMETRO SET POSICAO = 'F'   -- só quando CONTROLARABERTURACX = 'S'
  Falha no Oracle não impede o login nem a saída (o 2030 também só faz rollback e segue).

  Início do Dia (Tfrm00001.InciodoDia1Click, F10), no caixa com NFC-e (TIPOIMP 'E', sem ECF):
    - recusa operador com código 0 (e, no 2030, o login com a senha ADM de configuração);
    - leitura X só quando PARAMETRO.VALIDAX = 'N' e só em ECF (não se aplica à NFC-e);
    - o Tfrm00600 (valor/moeda/banco) só grava algo quando o tipo é ECF; na NFC-e só fecha;
    - grava a hora do primeiro documento do dia:
        Firebird: SELECT DATAHORA_PRIMEIRODOCUMENTO_ECF FROM PARAMETRO; se nula ou de outro dia,
                  UPDATE PARAMETRO SET DATAHORA_PRIMEIRODOCUMENTO_ECF = :DATAHORA_PRIMEIRODOCUMENTO_ECF (Now)
        Oracle (on-line): o mesmo em PCFILIAL WHERE CODIGO = :CODIGO, com SELECT ... FOR UPDATE antes.
  O suprimento (fundo de troco) é outra função do 2030 (tecla O, TfrmSuprimento); só abre aqui com TIPOIMP 'S'.

  Sangria (J, TfrmSangria) e Suprimento (O, TfrmSuprimento), caixa NFC-e - ver docs/OPERACAO-CAIXA.md:
    - bancos: PCBANCO, filtrado por PARAMETRO.CODBANCO (<> 0) e, com VALIDAR131 = 'S', por PCBANCOCAIXA do operador;
    - dinheiro em caixa (só sangria; TdmDados2030.ObterValorDinheiroCaixa): CRECEBER em dinheiro do operador no
      dia (sem cupom reprovado) + suprimentos do dia (PCDETALHECUPOM TIPO 'U', se INCLUIRVALORSUPRPARASANG <> 'N')
      - sangrias do dia (TIPO 'A'); a sangria não pode passar de VALORMAIORSANGRIA + esse valor;
    - COO (fuc_BUSCAPROXNUMCOO): PARAMETRO.PROXNUMCOO, pulando número que já exista como NUMNOTA em CRECEBER
      ou CRECEBERAUX;
    - gravação (GRAVARDETALHECUPOM): uma linha em PCDETALHECUPOM com CODCOB 'D', TIPO 'A' (sangria) ou 'U'
      (suprimento), IMPORTADO 'N'. O envio ao WinThor (PCVALECX/PCESTCR/PCMOVCR) é da rotina de exportação,
      que pega as linhas com IMPORTADO 'N'. }

interface

uses
  System.SysUtils, FireDAC.Comp.Client, uPDV.Tipos, uPDV.Conexoes;

type
  TResultadoInicioDia = record
    DataHoraLocal: TDateTime;     // valor que ficou em PARAMETRO
    GravouLocal: Boolean;         // False = já estava registrado hoje
    WinThorAtualizado: Boolean;
    MensagemWinThor: string;
  end;

  TBancoCaixa = record
    CodBanco: Integer;
    Nome: string;
  end;

  { Colunas de PARAMETRO usadas pela sangria e pelo suprimento. }
  TParametrosSangria = record
    CodBanco: Integer;              // PARAMETRO.CODBANCO: banco fixo do caixa (0 = todos)
    Validar131: Boolean;            // só bancos do operador (PCBANCOCAIXA)
    IncluirSuprimento: Boolean;     // INCLUIRVALORSUPRPARASANG <> 'N'
    ValorMaiorSangria: Currency;    // tolerância acima do dinheiro em caixa
    Emitir2Via: Boolean;            // EMITIR2VIASSANGRIA = 'S'
    SenhaSangSupr: Boolean;         // SENHASANGSUPR = 'S': pede senha de supervisor
  end;

  TMovimentoCaixa = record
    Tipo: string;                   // 'A' sangria, 'U' suprimento
    CodBanco: Integer;
    Valor: Currency;
    COO: Integer;
    DataHora: TDateTime;
  end;

  TRepoCaixa = class
  private
    FConexoes: TConexoes;
    function ControlaAbertura: Boolean;
  public
    constructor Create(AConexoes: TConexoes);
    { PCCAIXA.CODFUNCCX: operador na abertura; 0 na liberação (fim de sessão / smart POS). }
    procedure AtualizarPCCAIXA(ANumCx: Integer; ACodFunc: Integer);
    procedure AbrirSessao(const AContexto: TContextoPDV);
    procedure FecharSessao(const AContexto: TContextoPDV);
    function RegistrarInicioDia(const AContexto: TContextoPDV): TResultadoInicioDia;

    function ParametrosSangria: TParametrosSangria;
    function TipoCaixa: string;   // PARAMETRO.TIPO ('OFF' = caixa sem ECF on-line; F11 não faz nada)
    function ListarBancos(const AParam: TParametrosSangria; ACodFunc: Integer): TArray<TBancoCaixa>;
    function ValorDinheiroCaixa(ACodFunc: Integer; AIncluirSuprimento: Boolean): Currency;
    function RegistrarMovimento(const AContexto: TContextoPDV; const ATipo: string; ACodBanco: Integer;
      AValor: Currency): TMovimentoCaixa;
  end;

implementation

uses
  System.DateUtils, Data.DB, FireDAC.Stan.Param;

constructor TRepoCaixa.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

function TRepoCaixa.ControlaAbertura: Boolean;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT CONTROLARABERTURACX FROM PARAMETRO';
    Q.Open;
    Result := (not Q.IsEmpty) and (Trim(Q.Fields[0].AsString) = 'S');
  finally
    Q.Free;
  end;
end;

procedure TRepoCaixa.AtualizarPCCAIXA(ANumCx: Integer; ACodFunc: Integer);
var
  Q: TFDQuery;
begin
  if not FConexoes.WinThorDisponivel then
    Exit;
  Q := FConexoes.NovaQueryWinThor;
  try
    try
      FConexoes.WinThor.StartTransaction;
      if ACodFunc > 0 then
      begin
        Q.SQL.Text := 'UPDATE PCCAIXA SET CODFUNCCX = :CODFUNCCX WHERE NUMCAIXA = :NUMCAIXA';
        Q.ParamByName('CODFUNCCX').AsInteger := ACodFunc;
      end
      else
        Q.SQL.Text := 'UPDATE PCCAIXA SET CODFUNCCX = NULL WHERE NUMCAIXA = :NUMCAIXA';
      Q.ParamByName('NUMCAIXA').AsInteger := ANumCx;
      Q.ExecSQL;
      FConexoes.WinThor.Commit;
    except
      if FConexoes.WinThor.InTransaction then
        FConexoes.WinThor.Rollback;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoCaixa.AbrirSessao(const AContexto: TContextoPDV);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    FConexoes.Local.StartTransaction;
    try
      Q.SQL.Text := 'UPDATE PARAMETRO SET CODFUNC = :CODFUNC, DTFIM = NULL, DTINICIO = CURRENT_TIMESTAMP';
      if not ControlaAbertura then
        Q.SQL.Add(', POSICAO = ''A''');
      Q.ParamByName('CODFUNC').AsInteger := AContexto.Operador.CodFunc;
      Q.ExecSQL;
      FConexoes.Local.Commit;
    except
      FConexoes.Local.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
  AtualizarPCCAIXA(AContexto.Parametros.NumCx, AContexto.Operador.CodFunc);
end;

function TRepoCaixa.RegistrarInicioDia(const AContexto: TContextoPDV): TResultadoInicioDia;
var
  Q: TFDQuery;
  Atual, Agora: TDateTime;
begin
  Result := Default(TResultadoInicioDia);
  Agora := Now;

  { Firebird }
  Q := FConexoes.NovaQueryLocal;
  try
    FConexoes.Local.StartTransaction;
    try
      Q.SQL.Text := 'SELECT DATAHORA_PRIMEIRODOCUMENTO_ECF FROM PARAMETRO';
      Q.Open;
      if Q.IsEmpty or Q.Fields[0].IsNull then
        Atual := 0
      else
        Atual := Q.Fields[0].AsDateTime;
      Q.Close;
      if (Atual = 0) or not SameDate(Atual, Agora) then
      begin
        Q.SQL.Text := 'UPDATE PARAMETRO SET DATAHORA_PRIMEIRODOCUMENTO_ECF = :DATAHORA_PRIMEIRODOCUMENTO_ECF';
        Q.ParamByName('DATAHORA_PRIMEIRODOCUMENTO_ECF').AsDateTime := Agora;
        Q.ExecSQL;
        Result.GravouLocal := True;
        Result.DataHoraLocal := Agora;
      end
      else
        Result.DataHoraLocal := Atual;
      FConexoes.Local.Commit;
    except
      FConexoes.Local.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;

  { Oracle: PCFILIAL do caixa }
  if not FConexoes.WinThorDisponivel then
  begin
    Result.MensagemWinThor := 'WinThor fora do ar: a filial não foi atualizada (o caixa segue off-line).';
    Exit;
  end;
  Q := FConexoes.NovaQueryWinThor;
  try
    try
      FConexoes.WinThor.StartTransaction;
      Q.SQL.Text := 'SELECT DATAHORA_PRIMEIRODOCUMENTO_ECF FROM PCFILIAL WHERE CODIGO = :CODIGO FOR UPDATE';
      Q.ParamByName('CODIGO').AsString := AContexto.Parametros.CodFilial;
      Q.Open;
      if Q.IsEmpty then
        raise EPDVErro.CreateFmt('Filial %s não encontrada em PCFILIAL.', [AContexto.Parametros.CodFilial]);
      if Q.Fields[0].IsNull then
        Atual := 0
      else
        Atual := Q.Fields[0].AsDateTime;
      Q.Close;
      if (Atual = 0) or not SameDate(Atual, Agora) then
      begin
        Q.SQL.Text := 'UPDATE PCFILIAL SET DATAHORA_PRIMEIRODOCUMENTO_ECF = :DATAHORA_PRIMEIRODOCUMENTO_ECF ' +
          'WHERE CODIGO = :CODIGO';
        Q.ParamByName('DATAHORA_PRIMEIRODOCUMENTO_ECF').AsDateTime := Agora;
        Q.ParamByName('CODIGO').AsString := AContexto.Parametros.CodFilial;
        Q.ExecSQL;
      end;
      FConexoes.WinThor.Commit;
      Result.WinThorAtualizado := True;
    except
      on E: Exception do
      begin
        if FConexoes.WinThor.InTransaction then
          FConexoes.WinThor.Rollback;
        Result.MensagemWinThor := 'Problema de conexão, o sistema apartir de agora irá trabalhar off-line.' +
          #13#10 + E.Message;
      end;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoCaixa.FecharSessao(const AContexto: TContextoPDV);
var
  Q: TFDQuery;
begin
  AtualizarPCCAIXA(AContexto.Parametros.NumCx, 0);
  if not ControlaAbertura then
    Exit;
  Q := FConexoes.NovaQueryLocal;
  try
    FConexoes.Local.StartTransaction;
    try
      Q.SQL.Text := 'UPDATE PARAMETRO SET POSICAO = ''F''';
      Q.ExecSQL;
      FConexoes.Local.Commit;
    except
      FConexoes.Local.Rollback;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoCaixa.TipoCaixa: string;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT TIPO FROM PARAMETRO';
    Q.Open;
    Result := Trim(Q.Fields[0].AsString);
  finally
    Q.Free;
  end;
end;

function TRepoCaixa.ParametrosSangria: TParametrosSangria;
var
  Q: TFDQuery;
begin
  Result := Default(TParametrosSangria);
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT CODBANCO, VALIDAR131, INCLUIRVALORSUPRPARASANG, VALORMAIORSANGRIA, ' +
      'EMITIR2VIASSANGRIA, SENHASANGSUPR FROM PARAMETRO';
    Q.Open;
    if Q.IsEmpty then
      Exit;
    Result.CodBanco := Q.FieldByName('CODBANCO').AsInteger;
    Result.Validar131 := Trim(Q.FieldByName('VALIDAR131').AsString) = 'S';
    Result.IncluirSuprimento := Trim(Q.FieldByName('INCLUIRVALORSUPRPARASANG').AsString) <> 'N';
    Result.ValorMaiorSangria := Q.FieldByName('VALORMAIORSANGRIA').AsCurrency;
    Result.Emitir2Via := Trim(Q.FieldByName('EMITIR2VIASSANGRIA').AsString) = 'S';
    Result.SenhaSangSupr := Trim(Q.FieldByName('SENHASANGSUPR').AsString) = 'S';
  finally
    Q.Free;
  end;
end;

function TRepoCaixa.ListarBancos(const AParam: TParametrosSangria; ACodFunc: Integer): TArray<TBancoCaixa>;
var
  Q: TFDQuery;
  L: Integer;
begin
  Result := nil;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Add('SELECT CODBANCO, NOME ');
    Q.SQL.Add('  FROM PCBANCO ');
    Q.SQL.Add(' WHERE 1 = 1 ');
    if AParam.CodBanco <> 0 then
      Q.SQL.Add('   AND CODBANCO = :CODBANCO ');
    if AParam.Validar131 then
    begin
      Q.SQL.Add('   AND CODBANCO IN (SELECT CODIGON ');
      Q.SQL.Add('                      FROM PCBANCOCAIXA ');
      Q.SQL.Add('                     WHERE CODFUNC = :CODFUNC)');
    end;
    Q.SQL.Add('ORDER BY NOME ');
    if AParam.CodBanco <> 0 then
      Q.ParamByName('CODBANCO').AsInteger := AParam.CodBanco;
    if AParam.Validar131 then
      Q.ParamByName('CODFUNC').AsInteger := ACodFunc;
    Q.Open;
    while not Q.Eof do
    begin
      L := Length(Result);
      SetLength(Result, L + 1);
      Result[L].CodBanco := Q.FieldByName('CODBANCO').AsInteger;
      Result[L].Nome := Trim(Q.FieldByName('NOME').AsString);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TRepoCaixa.ValorDinheiroCaixa(ACodFunc: Integer; AIncluirSuprimento: Boolean): Currency;

  function Somar(Q: TFDQuery): Currency;
  begin
    Q.ParamByName('CODFUNC').AsInteger := ACodFunc;
    Q.Open;
    Result := Q.FieldByName('VALOR').AsCurrency;
    Q.Close;
  end;

var
  Q: TFDQuery;
  CReceber, Suprimento, Sangria: Currency;
begin
  Suprimento := 0;
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text :=
      'SELECT SUM(VALOR) VALOR ' +
      '  FROM CRECEBER ' +
      ' WHERE ((DTEMISSAO = CURRENT_DATE) OR (DTPAGO = CURRENT_DATE)) ' +
      '   AND CODCOB = ''D'' ' +
      '   AND DTCANCEL IS NULL ' +
      '   AND CODFUNC = :CODFUNC ' +
      '   AND NOT EXISTS (SELECT 1 FROM NFSAID ' +           // ignora cupom reprovado
      '                    WHERE NFSAID.NUMNOTA = CRECEBER.NUMNOTA ' +
      '                      AND NFSAID.POSICAO = ''P'')';
    CReceber := Somar(Q);
    if AIncluirSuprimento then
    begin
      Q.SQL.Text :=
        'SELECT SUM(VALORPAGO) VALOR FROM PCDETALHECUPOM ' +
        ' WHERE DATA = CURRENT_DATE AND CODCOB = ''D'' AND TIPO = ''U'' AND CODFUNC = :CODFUNC';
      Suprimento := Somar(Q);
    end;
    Q.SQL.Text :=
      'SELECT SUM(VALORPAGO) VALOR FROM PCDETALHECUPOM ' +
      ' WHERE DATA = CURRENT_DATE AND CODCOB = ''D'' AND TIPO = ''A'' AND CODFUNC = :CODFUNC';
    Sangria := Somar(Q);
  finally
    Q.Free;
  end;
  Result := CReceber + Suprimento - Sangria;
end;

function TRepoCaixa.RegistrarMovimento(const AContexto: TContextoPDV; const ATipo: string; ACodBanco: Integer;
  AValor: Currency): TMovimentoCaixa;
const
  MAX_TENTATIVAS = 1000;
var
  Q: TFDQuery;
  Tentativas: Integer;
  Livre: Boolean;
begin
  Result := Default(TMovimentoCaixa);
  Result.Tipo := ATipo;
  Result.CodBanco := ACodBanco;
  Result.Valor := AValor;
  Result.DataHora := Now;
  Q := FConexoes.NovaQueryLocal;
  try
    FConexoes.Local.StartTransaction;
    try
      { COO: PARAMETRO.PROXNUMCOO (o número lido é usado e o parâmetro avança), pulando o que já for nota. }
      Tentativas := 0;
      repeat
        Inc(Tentativas);
        Q.SQL.Text := 'UPDATE PARAMETRO SET PROXNUMCOO = COALESCE(PROXNUMCOO, 0) + 1';
        Q.ExecSQL;
        Q.SQL.Text := 'SELECT PROXNUMCOO FROM PARAMETRO';
        Q.Open;
        Result.COO := Q.Fields[0].AsInteger - 1;
        Q.Close;
        if Result.COO <= 0 then
          raise EPDVErro.Create('Não é possível obter o próximo número de COO.'#13#10 +
            'Favor verificar o parâmetro "Próximo número COO" (PARAMETRO.PROXNUMCOO).');
        Q.SQL.Text :=
          'SELECT (SELECT COUNT(*) FROM CRECEBER WHERE NUMNOTA = :COO) + ' +
          '       (SELECT COUNT(*) FROM CRECEBERAUX WHERE NUMNOTA = :COO) FROM RDB$DATABASE';
        Q.ParamByName('COO').AsInteger := Result.COO;
        Q.Open;
        Livre := Q.Fields[0].AsInteger = 0;
        Q.Close;
      until Livre or (Tentativas >= MAX_TENTATIVAS);
      if not Livre then
        raise EPDVErro.Create('Não foi encontrado um número de COO livre (PARAMETRO.PROXNUMCOO).');

      Q.SQL.Text :=
        'INSERT INTO PCDETALHECUPOM (CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, COO, CCF, GNF, CODCOB, VALORPAGO, ' +
        '  VALORESTORNO, INDICADORESTORNO, TIPO, DATA, CODBANCO, IMPORTADO, CODFUNC) ' +
        'VALUES (:CODFILIAL, :NUMCAIXA, :NUMCAIXAFISCAL, :COO, 0, 0, ''D'', :VALORPAGO, ' +
        '  0, ''N'', :TIPO, :DATA, :CODBANCO, ''N'', :CODFUNC)';
      Q.ParamByName('CODFILIAL').AsString := AContexto.Parametros.CodFilial;
      Q.ParamByName('NUMCAIXA').AsInteger := AContexto.Parametros.NumCx;
      Q.ParamByName('NUMCAIXAFISCAL').AsInteger := AContexto.Parametros.NumCxFiscal;
      Q.ParamByName('COO').AsInteger := Result.COO;
      Q.ParamByName('VALORPAGO').AsCurrency := AValor;
      Q.ParamByName('TIPO').AsString := ATipo;
      Q.ParamByName('DATA').AsDate := Date;
      Q.ParamByName('CODBANCO').AsInteger := ACodBanco;
      Q.ParamByName('CODFUNC').AsInteger := AContexto.Operador.CodFunc;
      Q.ExecSQL;

      { GRAVARMEIOSPAGTO da sangria/suprimento: CODCOB D, TIPODOC 'Comprovante Nao Fiscal'. }
      Q.SQL.Text :=
        'UPDATE PCMEIOSPAGTO SET VALOR = VALOR + :VALOR ' +
        ' WHERE CODFILIAL = :CODFILIAL AND NUMCAIXA = :NUMCAIXA AND NUMCAIXAFISCAL = :NUMCAIXAFISCAL ' +
        '   AND CODCOB = :CODCOB AND DATA = :DATA AND TIPODOC = :TIPODOC';
      Q.ParamByName('VALOR').AsCurrency := AValor;
      Q.ParamByName('CODFILIAL').AsString := AContexto.Parametros.CodFilial;
      Q.ParamByName('NUMCAIXA').AsInteger := AContexto.Parametros.NumCx;
      Q.ParamByName('NUMCAIXAFISCAL').AsInteger := AContexto.Parametros.NumCxFiscal;
      Q.ParamByName('CODCOB').AsString := 'D';
      Q.ParamByName('DATA').AsDate := Date;
      Q.ParamByName('TIPODOC').AsString := 'Comprovante Nao Fiscal';
      Q.ExecSQL;
      if Q.RowsAffected = 0 then
      begin
        Q.SQL.Text :=
          'INSERT INTO PCMEIOSPAGTO (CODFILIAL, NUMCAIXA, NUMCAIXAFISCAL, CODCOB, DATA, TIPODOC, VALOR) ' +
          'VALUES (:CODFILIAL, :NUMCAIXA, :NUMCAIXAFISCAL, :CODCOB, :DATA, :TIPODOC, :VALOR)';
        Q.ParamByName('CODFILIAL').AsString := AContexto.Parametros.CodFilial;
        Q.ParamByName('NUMCAIXA').AsInteger := AContexto.Parametros.NumCx;
        Q.ParamByName('NUMCAIXAFISCAL').AsInteger := AContexto.Parametros.NumCxFiscal;
        Q.ParamByName('CODCOB').AsString := 'D';
        Q.ParamByName('DATA').AsDate := Date;
        Q.ParamByName('TIPODOC').AsString := 'Comprovante Nao Fiscal';
        Q.ParamByName('VALOR').AsCurrency := AValor;
        Q.ExecSQL;
      end;

      FConexoes.Local.Commit;
    except
      if FConexoes.Local.InTransaction then
        FConexoes.Local.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

end.
