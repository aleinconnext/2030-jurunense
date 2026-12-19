unit uApi.CaixasWinThor;

(* Caixas do painel /setup: a fonte é o PCCAIXA do WinThor.
   O JSON local só guarda o que é do POS (liberado/bloqueado e o aparelho vinculado).
   Senhas, usuário de FTP e hashes não saem no detalhe. *)

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  uPDV.Config, uApi.Config;

{ Caixa do PCCAIXA, com o estado do POS (liberado e aparelho). }
function CaixaPCCAIXA(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  ANumCx: Integer; out ACaixa: TCaixaPOS): Boolean;
{ Lista os caixas da filial no PCCAIXA. }
function JsonListaCaixasWinThor(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  const ACodFilial: string): TJSONArray;
{ QR + todos os campos do PCCAIXA daquele caixa. }
function JsonDetalheCaixaWinThor(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  ANumCx: Integer): TJSONObject;
{ Grava no PCCAIXA os campos enviados pelo formulário. NUMCAIXA não muda. }
procedure GravarCaixaPCCAIXA(AConfigPDV: TPDVConfig; ANumCx: Integer; ACampos: TJSONArray);
{ Quantidade de caixas PCCAIXA por filial. }
procedure ContarCaixasPCCAIXA(AConfigPDV: TPDVConfig; AContagem: TDictionary<string, Integer>);

implementation

uses
  Data.DB, uPDV.Conexoes, uApi.Setup;

function CampoOculto(const ANome: string): Boolean;
begin
  Result := SameText(ANome, 'SENHAFTP') or SameText(ANome, 'USUARIOFTP') or
    SameText(ANome, 'HASHLICENCAPDV') or SameText(ANome, 'ASSINATURACAIXA');
end;

function NomeColunaOk(const ANome: string): Boolean;
var
  I: Integer;
  C: Char;
begin
  Result := ANome <> '';
  if not Result then
    Exit;
  for I := 1 to Length(ANome) do
  begin
    C := ANome[I];
    if not CharInSet(C, ['A'..'Z', '0'..'9', '_']) then
      Exit(False);
  end;
end;

function TipoDoCampo(ACampo: TField): string;
begin
  if ACampo.DataType in [ftDate, ftTime, ftDateTime, ftTimeStamp] then
    Result := 'data'
  else if ACampo.DataType in [ftSmallint, ftInteger, ftWord, ftLargeint, ftFloat,
    ftCurrency, ftBCD, ftFMTBcd, ftSingle, ftExtended, ftLongWord, ftShortint] then
    Result := 'numero'
  else
    Result := 'texto';
end;

function LerDataCaixa(const ATexto: string; out AData: TDateTime): Boolean;
var
  S, Dia, Mes, Ano, Hora: string;
  P: Integer;
begin
  Result := False;
  AData := 0;
  S := Trim(ATexto);
  if S = '' then
    Exit;
  S := StringReplace(S, 'T', ' ', [rfReplaceAll]);
  P := Pos(' ', S);
  if P > 0 then
  begin
    Hora := Trim(Copy(S, P + 1, MaxInt));
    S := Copy(S, 1, P - 1);
  end
  else
    Hora := '00:00:00';
  if (Length(S) = 10) and (S[3] = '/') and (S[6] = '/') then
  begin
    Dia := Copy(S, 1, 2);
    Mes := Copy(S, 4, 2);
    Ano := Copy(S, 7, 4);
  end
  else if (Length(S) = 10) and (S[5] = '-') and (S[8] = '-') then
  begin
    Ano := Copy(S, 1, 4);
    Mes := Copy(S, 6, 2);
    Dia := Copy(S, 9, 2);
  end
  else
    Exit;
  try
    AData := EncodeDate(StrToInt(Ano), StrToInt(Mes), StrToInt(Dia));
    if Hora <> '' then
      AData := AData + StrToTime(Hora);
    Result := True;
  except
    Result := False;
  end;
end;

function ValorCampo(ACampo: TField): string;
begin
  if ACampo.IsNull then
    Exit('');
  if ACampo.DataType in [ftDate, ftTime, ftDateTime, ftTimeStamp] then
    Result := FormatDateTime('dd/mm/yyyy hh:nn:ss', ACampo.AsDateTime)
  else
    Result := Trim(ACampo.AsString);
end;

procedure CompletarPos(AConfigApi: TApiConfig; var ACaixa: TCaixaPOS);
var
  Local: TCaixaPOS;
begin
  if AConfigApi.CaixaPorNum(ACaixa.NumCx, Local) then
    ACaixa.Liberado := Local.Liberado
  else
    ACaixa.Liberado := True;
  if Trim(ACaixa.Nome) = '' then
    ACaixa.Nome := Format('Caixa %d', [ACaixa.NumCx]);
end;

function LerCaixa(Q: TFDQuery; out ACaixa: TCaixaPOS): Boolean;
begin
  ACaixa := Default(TCaixaPOS);
  if Q.IsEmpty then
    Exit(False);
  ACaixa.NumCx := Q.FieldByName('NUMCAIXA').AsInteger;
  ACaixa.NumCxFiscal := Q.FieldByName('NUMCAIXAFISCAL').AsInteger;
  if ACaixa.NumCxFiscal <= 0 then
    ACaixa.NumCxFiscal := ACaixa.NumCx;
  ACaixa.CodFilial := Trim(Q.FieldByName('CODFILIAL').AsString);
  ACaixa.Nome := Trim(Q.FieldByName('DESCRICAO').AsString);
  Result := (ACaixa.NumCx > 0) and (ACaixa.CodFilial <> '');
end;

function CaixaPCCAIXA(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  ANumCx: Integer; out ACaixa: TCaixaPOS): Boolean;
var
  C: TConexoes;
  Q: TFDQuery;
begin
  Result := False;
  ACaixa := Default(TCaixaPOS);
  if ANumCx <= 0 then
    Exit;
  C := TConexoes.Create(AConfigPDV);
  try
    try
      C.ConectarWinThor;
    except
      on E: Exception do
        raise Exception.Create('WinThor indisponivel: ' + E.Message);
    end;
    Q := C.NovaQueryWinThor;
    try
      Q.SQL.Text :=
        'SELECT NUMCAIXA, DESCRICAO, NUMCAIXAFISCAL, CODFILIAL ' +
        '  FROM PCCAIXA WHERE NUMCAIXA = :N';
      Q.ParamByName('N').AsInteger := ANumCx;
      Q.Open;
      Result := LerCaixa(Q, ACaixa);
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
  if Result then
    CompletarPos(AConfigApi, ACaixa);
end;

function JsonListaCaixasWinThor(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  const ACodFilial: string): TJSONArray;
var
  C: TConexoes;
  Q: TFDQuery;
  Cx: TCaixaPOS;
  O: TJSONObject;
begin
  Result := TJSONArray.Create;
  C := TConexoes.Create(AConfigPDV);
  try
    try
      C.ConectarWinThor;
    except
      on E: Exception do
        raise Exception.Create('WinThor indisponivel: ' + E.Message);
    end;
    Q := C.NovaQueryWinThor;
    try
      Q.SQL.Text :=
        'SELECT C.NUMCAIXA, C.DESCRICAO, C.NUMCAIXAFISCAL, C.CODFILIAL, C.POSICAO, ' +
        '       C.TIPODOCFISCAL, C.CODFUNCCX, E.NOME OPERADOR ' +
        '  FROM PCCAIXA C ' +
        '  LEFT JOIN PCEMPR E ON E.MATRICULA = C.CODFUNCCX ' +
        ' WHERE TRIM(C.CODFILIAL) = :F ' +
        ' ORDER BY C.NUMCAIXA';
      Q.ParamByName('F').AsString := Trim(ACodFilial);
      Q.Open;
      while not Q.Eof do
      begin
        if LerCaixa(Q, Cx) then
        begin
          CompletarPos(AConfigApi, Cx);
          O := JsonSetupCaixa(AConfigApi, Cx, False);
          O.AddPair('posicao', Trim(Q.FieldByName('POSICAO').AsString));
          O.AddPair('tipodocfiscal', Trim(Q.FieldByName('TIPODOCFISCAL').AsString));
          if Q.FieldByName('CODFUNCCX').IsNull then
            O.AddPair('codfunccx', TJSONNull.Create)
          else
            O.AddPair('codfunccx', TJSONNumber.Create(Q.FieldByName('CODFUNCCX').AsInteger));
          O.AddPair('operador', Trim(Q.FieldByName('OPERADOR').AsString));
          O.AddPair('origem', 'PCCAIXA');
          Result.AddElement(O);
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

function JsonDetalheCaixaWinThor(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  ANumCx: Integer): TJSONObject;
var
  C: TConexoes;
  Q: TFDQuery;
  Cx: TCaixaPOS;
  Campos: TJSONArray;
  Campo: TJSONObject;
  I: Integer;
  Nome: string;
begin
  Result := nil;
  C := TConexoes.Create(AConfigPDV);
  try
    try
      C.ConectarWinThor;
    except
      on E: Exception do
        raise Exception.Create('WinThor indisponivel: ' + E.Message);
    end;
    Q := C.NovaQueryWinThor;
    try
      Q.SQL.Text :=
        'SELECT C.*, E.NOME OPERADORNOME, NVL(F.FANTASIA, F.RAZAOSOCIAL) FILIALNOME ' +
        '  FROM PCCAIXA C ' +
        '  LEFT JOIN PCEMPR E ON E.MATRICULA = C.CODFUNCCX ' +
        '  LEFT JOIN PCFILIAL F ON TRIM(F.CODIGO) = TRIM(C.CODFILIAL) ' +
        ' WHERE C.NUMCAIXA = :N';
      Q.ParamByName('N').AsInteger := ANumCx;
      Q.Open;
      if not LerCaixa(Q, Cx) then
        Exit;
      CompletarPos(AConfigApi, Cx);
      Result := JsonSetupCaixa(AConfigApi, Cx, True);
      Result.AddPair('origem', 'PCCAIXA');
      Result.AddPair('operador', Trim(Q.FieldByName('OPERADORNOME').AsString));
      Result.AddPair('filialNome', Trim(Q.FieldByName('FILIALNOME').AsString));
      Result.AddPair('posicao', Trim(Q.FieldByName('POSICAO').AsString));
      Result.AddPair('tipodocfiscal', Trim(Q.FieldByName('TIPODOCFISCAL').AsString));
      Campos := TJSONArray.Create;
      for I := 0 to Q.FieldCount - 1 do
      begin
        Nome := UpperCase(Q.Fields[I].FieldName);
        if SameText(Nome, 'OPERADORNOME') or SameText(Nome, 'FILIALNOME') then
          Continue;
        if CampoOculto(Nome) then
          Continue;
        Campo := TJSONObject.Create;
        Campo.AddPair('nome', Nome);
        Campo.AddPair('valor', ValorCampo(Q.Fields[I]));
        Campo.AddPair('tipo', TipoDoCampo(Q.Fields[I]));
        Campo.AddPair('tamanho', TJSONNumber.Create(Q.Fields[I].Size));
        Campo.AddPair('editavel', TJSONBool.Create(not SameText(Nome, 'NUMCAIXA')));
        Campos.AddElement(Campo);
      end;
      Result.AddPair('campos', Campos);
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

procedure GravarCaixaPCCAIXA(AConfigPDV: TPDVConfig; ANumCx: Integer; ACampos: TJSONArray);
var
  C: TConexoes;
  Q, QMeta, QChk: TFDQuery;
  Meta: TDictionary<string, string>;
  Nulos: TDictionary<string, Boolean>;
  Tamanhos: TDictionary<string, Integer>;
  I: Integer;
  O: TJSONObject;
  Nome, Valor, Tipo, SqlSet, Filial: string;
  Serie: Integer;
  Dt: TDateTime;
  N: Double;
begin
  if ANumCx <= 0 then
    raise Exception.Create('Caixa inválido.');
  if (ACampos = nil) or (ACampos.Count = 0) then
    raise Exception.Create('Informe os campos do caixa.');

  Meta := TDictionary<string, string>.Create;
  Nulos := TDictionary<string, Boolean>.Create;
  Tamanhos := TDictionary<string, Integer>.Create;
  C := TConexoes.Create(AConfigPDV);
  try
    try
      C.ConectarWinThor;
    except
      on E: Exception do
        raise Exception.Create('WinThor indisponivel: ' + E.Message);
    end;

    QMeta := C.NovaQueryWinThor;
    try
      QMeta.SQL.Text :=
        'SELECT COLUMN_NAME, DATA_TYPE, NVL(CHAR_LENGTH, DATA_LENGTH) TAM, NULLABLE ' +
        '  FROM USER_TAB_COLUMNS WHERE TABLE_NAME = ''PCCAIXA''';
      QMeta.Open;
      while not QMeta.Eof do
      begin
        Nome := UpperCase(Trim(QMeta.FieldByName('COLUMN_NAME').AsString));
        Tipo := UpperCase(Trim(QMeta.FieldByName('DATA_TYPE').AsString));
        if Tipo = 'NUMBER' then
          Meta.AddOrSetValue(Nome, 'numero')
        else if (Tipo = 'DATE') or Tipo.StartsWith('TIMESTAMP') then
          Meta.AddOrSetValue(Nome, 'data')
        else
          Meta.AddOrSetValue(Nome, 'texto');
        Tamanhos.AddOrSetValue(Nome, QMeta.FieldByName('TAM').AsInteger);
        Nulos.AddOrSetValue(Nome, SameText(Trim(QMeta.FieldByName('NULLABLE').AsString), 'Y'));
        QMeta.Next;
      end;
    finally
      QMeta.Free;
    end;

    SqlSet := '';
    Filial := '';
    Serie := 0;
    for I := 0 to ACampos.Count - 1 do
    begin
      if not (ACampos.Items[I] is TJSONObject) then
        Continue;
      O := TJSONObject(ACampos.Items[I]);
      if O.GetValue('nome') = nil then
        Continue;
      Nome := UpperCase(Trim(O.GetValue('nome').Value));
      if SameText(Nome, 'NUMCAIXA') or CampoOculto(Nome) then
        Continue;
      if (not NomeColunaOk(Nome)) or (not Meta.ContainsKey(Nome)) then
        raise Exception.CreateFmt('Campo %s não existe no PCCAIXA.', [Nome]);
      if SqlSet <> '' then
        SqlSet := SqlSet + ', ';
      SqlSet := SqlSet + Nome + ' = :' + Nome;
      if SameText(Nome, 'CODFILIAL') and (O.GetValue('valor') <> nil) then
        Filial := Trim(O.GetValue('valor').Value);
      if SameText(Nome, 'NUMCAIXAFISCAL') and (O.GetValue('valor') <> nil) then
        Serie := StrToIntDef(Trim(O.GetValue('valor').Value), 0);
    end;
    if SqlSet = '' then
      raise Exception.Create('Nenhum campo para gravar.');

    if Filial <> '' then
    begin
      QChk := C.NovaQueryWinThor;
      try
        QChk.SQL.Text := 'SELECT CODIGO FROM PCFILIAL WHERE TRIM(CODIGO) = :F';
        QChk.ParamByName('F').AsString := Filial;
        QChk.Open;
        if QChk.IsEmpty then
          raise Exception.CreateFmt('Filial %s não encontrada no WinThor.', [Filial]);
      finally
        QChk.Free;
      end;
    end;
    if Serie > 0 then
    begin
      QChk := C.NovaQueryWinThor;
      try
        if Filial <> '' then
        begin
          QChk.SQL.Text :=
            'SELECT NUMCAIXA FROM PCCAIXA ' +
            ' WHERE NUMCAIXA <> :N AND NUMCAIXAFISCAL = :S AND TRIM(CODFILIAL) = :F';
          QChk.ParamByName('F').AsString := Filial;
        end
        else
          QChk.SQL.Text :=
            'SELECT C.NUMCAIXA FROM PCCAIXA C, PCCAIXA A ' +
            ' WHERE A.NUMCAIXA = :N AND C.NUMCAIXA <> :N AND C.NUMCAIXAFISCAL = :S ' +
            '   AND TRIM(C.CODFILIAL) = TRIM(A.CODFILIAL)';
        QChk.ParamByName('N').AsInteger := ANumCx;
        QChk.ParamByName('S').AsInteger := Serie;
        QChk.Open;
        if not QChk.IsEmpty then
          raise Exception.CreateFmt('A série %d já está no caixa %d.',
            [Serie, QChk.FieldByName('NUMCAIXA').AsInteger]);
      finally
        QChk.Free;
      end;
    end;

    C.WinThor.StartTransaction;
    try
      Q := C.NovaQueryWinThor;
      try
        Q.SQL.Text := 'UPDATE PCCAIXA SET ' + SqlSet + ' WHERE NUMCAIXA = :NUMCAIXA';
        Q.ParamByName('NUMCAIXA').AsInteger := ANumCx;
        for I := 0 to ACampos.Count - 1 do
        begin
          if not (ACampos.Items[I] is TJSONObject) then
            Continue;
          O := TJSONObject(ACampos.Items[I]);
          if O.GetValue('nome') = nil then
            Continue;
          Nome := UpperCase(Trim(O.GetValue('nome').Value));
          if SameText(Nome, 'NUMCAIXA') or CampoOculto(Nome) or (not Meta.ContainsKey(Nome)) then
            Continue;
          Valor := '';
          if O.GetValue('valor') <> nil then
            Valor := Trim(O.GetValue('valor').Value);
          Tipo := Meta[Nome];
          if Valor = '' then
          begin
            if not Nulos[Nome] then
              raise Exception.CreateFmt('O campo %s não pode ficar em branco.', [Nome]);
            Q.ParamByName(Nome).Clear;
          end
          else if Tipo = 'numero' then
          begin
            Valor := StringReplace(Valor, ',', '.', [rfReplaceAll]);
            if not TryStrToFloat(Valor, N, TFormatSettings.Invariant) then
              raise Exception.CreateFmt('Valor inválido em %s.', [Nome]);
            Q.ParamByName(Nome).AsFloat := N;
          end
          else if Tipo = 'data' then
          begin
            if not LerDataCaixa(Valor, Dt) then
              raise Exception.CreateFmt('Data inválida em %s. Use dd/mm/aaaa hh:nn:ss.', [Nome]);
            Q.ParamByName(Nome).AsDateTime := Dt;
          end
          else
          begin
            if (Tamanhos[Nome] > 0) and (Length(Valor) > Tamanhos[Nome]) then
              raise Exception.CreateFmt('%s aceita no máximo %d caracteres.', [Nome, Tamanhos[Nome]]);
            Q.ParamByName(Nome).AsString := Valor;
          end;
        end;
        Q.ExecSQL;
        if Q.RowsAffected = 0 then
          raise Exception.CreateFmt('Caixa %d não está no PCCAIXA do WinThor.', [ANumCx]);
      finally
        Q.Free;
      end;
      C.WinThor.Commit;
    except
      C.WinThor.Rollback;
      raise;
    end;
  finally
    C.Free;
    Tamanhos.Free;
    Nulos.Free;
    Meta.Free;
  end;
end;

procedure ContarCaixasPCCAIXA(AConfigPDV: TPDVConfig; AContagem: TDictionary<string, Integer>);
var
  C: TConexoes;
  Q: TFDQuery;
  Filial: string;
begin
  AContagem.Clear;
  C := TConexoes.Create(AConfigPDV);
  try
    try
      C.ConectarWinThor;
    except
      on E: Exception do
        raise Exception.Create('WinThor indisponivel: ' + E.Message);
    end;
    Q := C.NovaQueryWinThor;
    try
      Q.SQL.Text :=
        'SELECT TRIM(CODFILIAL) F, COUNT(*) QTD FROM PCCAIXA ' +
        ' WHERE CODFILIAL IS NOT NULL GROUP BY TRIM(CODFILIAL)';
      Q.Open;
      while not Q.Eof do
      begin
        Filial := Trim(Q.FieldByName('F').AsString);
        if Filial <> '' then
          AContagem.AddOrSetValue(Filial, Q.FieldByName('QTD').AsInteger);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

end.
