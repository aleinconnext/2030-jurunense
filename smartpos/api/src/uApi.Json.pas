unit uApi.Json;

{ Funções de JSON usadas pelas rotas e pelo banco de passagem. Datas vão como texto
  'yyyy-mm-dd hh:nn:ss' (o mesmo formato que o SQLite do POS guarda). }

interface

uses
  System.SysUtils, System.StrUtils, System.JSON, System.DateUtils, System.NetEncoding, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Param;

type
  EErroApi = class(Exception)
  public
    Status: Integer;
    constructor Create(AStatus: Integer; const AMensagem: string);
  end;

function LerStr(O: TJSONObject; const ANome: string; const APadrao: string = ''): string;
function LerNum(O: TJSONObject; const ANome: string; APadrao: Double = 0): Double;
function LerInt(O: TJSONObject; const ANome: string; APadrao: Int64 = 0): Int64;
function LerBool(O: TJSONObject; const ANome: string; APadrao: Boolean = False): Boolean;
function LerObj(O: TJSONObject; const ANome: string): TJSONObject;
function LerArr(O: TJSONObject; const ANome: string): TJSONArray;
function Num(AValor: Double): TJSONNumber;
function Erro(const AMensagem: string): TJSONObject;
{ Texto 'yyyy-mm-dd', 'yyyy-mm-dd hh:nn:ss' ou ISO 8601 (com T) → TDateTime. }
function LerDataTexto(const ATexto: string; APadrao: TDateTime = 0): TDateTime;
function DataTexto(AData: TDateTime): string;
{ Valor de um campo do banco em JSON (data como texto, blob em base64). }
function ValorCampo(F: TField): TJSONValue;
{ Linha atual do dataset em JSON, com o nome das colunas em maiúsculas. }
function LinhaJson(ADataSet: TDataSet): TJSONObject;
{ Atribui um valor JSON a um parâmetro, conforme o tipo declarado da coluna (INTEGER, BIGINT, DOUBLE,
  DATE, TIMESTAMP, BLOB ou texto). }
procedure DefinirParametro(P: TFDParam; const ATipo: string; V: TJSONValue);

implementation

constructor EErroApi.Create(AStatus: Integer; const AMensagem: string);
begin
  inherited Create(AMensagem);
  Status := AStatus;
end;

function LerStr(O: TJSONObject; const ANome: string; const APadrao: string): string;
var
  V: TJSONValue;
begin
  if O = nil then
    Exit(APadrao);
  V := O.GetValue(ANome);
  if (V = nil) or (V is TJSONNull) then
    Result := APadrao
  else
    Result := V.Value;
end;

function LerNum(O: TJSONObject; const ANome: string; APadrao: Double): Double;
var
  V: TJSONValue;
begin
  if O = nil then
    Exit(APadrao);
  V := O.GetValue(ANome);
  if V is TJSONNumber then
    Result := TJSONNumber(V).AsDouble
  else if (V <> nil) and not (V is TJSONNull) then
    Result := StrToFloatDef(V.Value.Replace(',', '.'), APadrao, TFormatSettings.Invariant)
  else
    Result := APadrao;
end;

function LerInt(O: TJSONObject; const ANome: string; APadrao: Int64): Int64;
begin
  Result := Round(LerNum(O, ANome, APadrao));
end;

function LerBool(O: TJSONObject; const ANome: string; APadrao: Boolean): Boolean;
var
  V: TJSONValue;
begin
  if O = nil then
    Exit(APadrao);
  V := O.GetValue(ANome);
  if V is TJSONBool then
    Result := TJSONBool(V).AsBoolean
  else if (V <> nil) and not (V is TJSONNull) then
    Result := SameText(V.Value, 'true') or SameText(V.Value, 'S') or (V.Value = '1')
  else
    Result := APadrao;
end;

function LerObj(O: TJSONObject; const ANome: string): TJSONObject;
var
  V: TJSONValue;
begin
  Result := nil;
  if O = nil then
    Exit;
  V := O.GetValue(ANome);
  if V is TJSONObject then
    Result := TJSONObject(V);
end;

function LerArr(O: TJSONObject; const ANome: string): TJSONArray;
var
  V: TJSONValue;
begin
  Result := nil;
  if O = nil then
    Exit;
  V := O.GetValue(ANome);
  if V is TJSONArray then
    Result := TJSONArray(V);
end;

function Num(AValor: Double): TJSONNumber;
begin
  Result := TJSONNumber.Create(AValor);
end;

function Erro(const AMensagem: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('erro', AMensagem);
end;

function LerDataTexto(const ATexto: string; APadrao: TDateTime): TDateTime;
var
  T: string;
  A, M, D, H, N, S: Word;
begin
  T := Trim(ATexto).Replace('T', ' ');
  if Length(T) < 10 then
    Exit(APadrao);
  A := StrToIntDef(Copy(T, 1, 4), 0);
  M := StrToIntDef(Copy(T, 6, 2), 0);
  D := StrToIntDef(Copy(T, 9, 2), 0);
  H := StrToIntDef(Copy(T, 12, 2), 0);
  N := StrToIntDef(Copy(T, 15, 2), 0);
  S := StrToIntDef(Copy(T, 18, 2), 0);
  if not TryEncodeDateTime(A, M, D, H, N, S, 0, Result) then
    Result := APadrao;
end;

function DataTexto(AData: TDateTime): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss', AData);
end;

function ValorCampo(F: TField): TJSONValue;
var
  D: TDateTime;
begin
  try
    if F.IsNull then
      Exit(TJSONNull.Create);
  except
    on EConvertError do
      Exit(TJSONNull.Create);
  end;
  case F.DataType of
    ftDate, ftTime, ftDateTime, ftTimeStamp, ftOraTimeStamp:
      begin
        { WinThor tem data fora da faixa do TDateTime (ex.: ano 15). AsDateTime estoura
          EConvertError e derrubava a página da carga. }
        try
          D := F.AsDateTime;
          Result := TJSONString.Create(DataTexto(D));
        except
          on EConvertError do
            Result := TJSONNull.Create;
        end;
      end;
    ftSmallint, ftInteger, ftWord, ftAutoInc, ftLargeint, ftShortint, ftByte, ftLongWord:
      Result := TJSONNumber.Create(F.AsLargeInt);
    ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftExtended, ftSingle:
      Result := TJSONNumber.Create(F.AsFloat);
    ftBlob, ftGraphic, ftOraBlob, ftBytes, ftVarBytes:
      Result := TJSONString.Create(TNetEncoding.Base64.EncodeBytesToString(F.AsBytes)
        .Replace(#13, '').Replace(#10, ''));
  else
    Result := TJSONString.Create(F.AsString);
  end;
end;

function LinhaJson(ADataSet: TDataSet): TJSONObject;
var
  I: Integer;
begin
  Result := TJSONObject.Create;
  for I := 0 to ADataSet.FieldCount - 1 do
    Result.AddPair(UpperCase(ADataSet.Fields[I].FieldName), ValorCampo(ADataSet.Fields[I]));
end;

procedure DefinirParametro(P: TFDParam; const ATipo: string; V: TJSONValue);
var
  T, Txt: string;
  D: TDateTime;
  B: TBytes;
  R: RawByteString;
begin
  T := UpperCase(ATipo);
  if (V = nil) or (V is TJSONNull) then
  begin
    if T.StartsWith('INTEGER') then
      P.DataType := ftInteger
    else if T.StartsWith('BIGINT') then
      P.DataType := ftLargeint
    else if T.StartsWith('DOUBLE') then
      P.DataType := ftFloat
    else if T.StartsWith('DATE') then
      P.DataType := ftDate
    else if T.StartsWith('TIMESTAMP') then
      P.DataType := ftDateTime
    else if T.StartsWith('BLOB') then
      P.DataType := ftBlob
    else
      P.DataType := ftWideString;
    P.Clear;
    Exit;
  end;
  if V is TJSONBool then
    Txt := IfThen(TJSONBool(V).AsBoolean, 'S', 'N')
  else
    Txt := V.Value;
  if T.StartsWith('INTEGER') then
    P.AsInteger := StrToIntDef(Txt, Round(StrToFloatDef(Txt, 0, TFormatSettings.Invariant)))
  else if T.StartsWith('BIGINT') then
    P.AsLargeInt := StrToInt64Def(Txt, Round(StrToFloatDef(Txt, 0, TFormatSettings.Invariant)))
  else if T.StartsWith('DOUBLE') then
    P.AsFloat := StrToFloatDef(Txt.Replace(',', '.'), 0, TFormatSettings.Invariant)
  else if T.StartsWith('DATE') or T.StartsWith('TIMESTAMP') then
  begin
    D := LerDataTexto(Txt);
    if D = 0 then
      P.Clear
    else if T.StartsWith('DATE') then
      P.AsDate := DateOf(D)
    else
      P.AsDateTime := D;
  end
  else if T.StartsWith('BLOB') then
  begin
    B := TNetEncoding.Base64.DecodeStringToBytes(Txt);
    SetLength(R, Length(B));
    if Length(B) > 0 then
      Move(B[0], R[1], Length(B));
    P.AsBlob := R;
  end
  else
    P.AsWideString := Txt;
end;

end.
