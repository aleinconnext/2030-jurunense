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
