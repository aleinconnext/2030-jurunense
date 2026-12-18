unit uApi.SetupAuth;

(* Login do painel /setup: usuário e senha do WinThor e permissão na rotina 551.

   Senha: mesma regra de P_PC_VERIFICA_SENHA (DECRYPT de PCEMPR.SENHABD com USUARIOBD).
   Permissão: PCCONTRO.CODUSUARIO = MATRICULA, CODROTINA = 551, ACESSO = 'S' (rotina 530).
   Token: HMAC SETUP:<matricula> (uApi.Seguranca), vale 1 dia. *)

interface

uses
  System.SysUtils, System.Classes, System.JSON,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  uPDV.Config, uPDV.Conexoes, uApi.Config, uApi.Seguranca;

const
  CODROTINA_SETUP_POS = 551;

type
  TSessaoSetup = record
    Matricula: Integer;
    Usuario: string;
    Nome: string;
    Token: string;
  end;

function LoginSetupWinThor(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  const AUsuario, ASenha: string): TSessaoSetup;
{ Matrícula do token SETUP:, ou 0 se inválido/vencido. }
function MatriculaDoTokenSetup(const AToken, ASegredo: string): Integer;
function JsonSessaoSetup(const ASessao: TSessaoSetup): TJSONObject;

implementation

uses
  Data.DB;

function MatriculaDoTokenSetup(const AToken, ASegredo: string): Integer;
var
  Id: string;
begin
  Result := 0;
  Id := ValidarToken(AToken, ASegredo);
  if not Id.StartsWith('SETUP:') then
    Exit;
  Result := StrToIntDef(Copy(Id, 7, MaxInt), 0);
end;

function JsonSessaoSetup(const ASessao: TSessaoSetup): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('token', ASessao.Token);
  Result.AddPair('matricula', TJSONNumber.Create(ASessao.Matricula));
  Result.AddPair('usuario', ASessao.Usuario);
  Result.AddPair('nome', ASessao.Nome);
  Result.AddPair('codRotina', TJSONNumber.Create(CODROTINA_SETUP_POS));
end;

function LoginSetupWinThor(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  const AUsuario, ASenha: string): TSessaoSetup;
var
  C: TConexoes;
  Q: TFDQuery;
  Usuario: string;
begin
  Result := Default(TSessaoSetup);
  Usuario := Trim(AUsuario);
  if (Usuario = '') or (Trim(ASenha) = '') then
    raise Exception.Create('Informe usuario e senha do WinThor.');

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
      { Espelha P_PC_VERIFICA_SENHA: decrypt(SENHABD, upper(usuario)) = senha digitada. }
      Q.SQL.Text :=
        'SELECT MATRICULA, NVL(NOME_GUERRA, NOME) NOME ' +
        '  FROM PCEMPR ' +
        ' WHERE LTRIM(RTRIM(UPPER(USUARIOBD))) = LTRIM(RTRIM(UPPER(:U))) ' +
        '   AND NVL(SITUACAO, ''A'') = ''A'' ' +
        '   AND DECRYPT(SENHABD, LTRIM(RTRIM(UPPER(:U2)))) = :S';
      Q.ParamByName('U').AsString := Usuario;
      Q.ParamByName('U2').AsString := Usuario;
      Q.ParamByName('S').AsString := Trim(ASenha);
      Q.Open;
      if Q.IsEmpty then
        raise Exception.Create('Usuario ou senha do WinThor invalidos.');
      Result.Matricula := Q.FieldByName('MATRICULA').AsInteger;
      Result.Nome := Trim(Q.FieldByName('NOME').AsString);
      Result.Usuario := UpperCase(Usuario);

      Q.Close;
      Q.SQL.Text :=
        'SELECT ACESSO FROM PCCONTRO ' +
        ' WHERE CODUSUARIO = :M AND CODROTINA = :R AND ACESSO = ''S''';
      Q.ParamByName('M').AsInteger := Result.Matricula;
      Q.ParamByName('R').AsInteger := CODROTINA_SETUP_POS;
      Q.Open;
      if Q.IsEmpty then
        raise Exception.CreateFmt(
          'Sem permissao na rotina %d. Libere o acesso na rotina 530 do WinThor (PCCONTRO).',
          [CODROTINA_SETUP_POS]);

      Result.Token := GerarToken('SETUP:' + IntToStr(Result.Matricula), AConfigApi.Segredo, 1);
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

end.
