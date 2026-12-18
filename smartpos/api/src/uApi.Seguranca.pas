unit uApi.Seguranca;

{ Token do aparelho. O servidor não guarda sessão: o token é "serial.expira.assinatura", com a
  assinatura HMAC-SHA256 feita com o [Servidor] Segredo do .ini. Reiniciar o servidor não derruba os
  POS, e o token só vale para o aparelho cadastrado no [Terminais].

  O operador não entra aqui: ele faz login no próprio POS (senha da carga, em hash), também sem rede. }

interface

uses
  System.SysUtils, System.Hash, System.DateUtils, System.NetEncoding;

function GerarToken(const ASerial, ASegredo: string; ADias: Integer = 30): string;
{ Serial do token, ou '' se a assinatura não confere ou o token venceu. }
function ValidarToken(const AToken, ASegredo: string): string;

implementation

function Assinar(const ATexto, ASegredo: string): string;
begin
  Result := LowerCase(THashSHA2.GetHMAC(ATexto, ASegredo, SHA256));
end;

function GerarToken(const ASerial, ASegredo: string; ADias: Integer): string;
var
  Base: string;
begin
  Base := TNetEncoding.Base64URL.Encode(UpperCase(Trim(ASerial))) + '.' +
    IntToStr(DateTimeToUnix(IncDay(Now, ADias), False));
  Result := Base + '.' + Assinar(Base, ASegredo);
end;

function ValidarToken(const AToken, ASegredo: string): string;
var
  Partes: TArray<string>;
  Expira: Int64;
begin
  Result := '';
  Partes := Trim(AToken).Split(['.']);
  if Length(Partes) <> 3 then
    Exit;
  if not SameText(Assinar(Partes[0] + '.' + Partes[1], ASegredo), Partes[2]) then
    Exit;
  Expira := StrToInt64Def(Partes[1], 0);
  if Expira < DateTimeToUnix(Now, False) then
    Exit;
  Result := TNetEncoding.Base64URL.Decode(Partes[0]);
end;

end.
