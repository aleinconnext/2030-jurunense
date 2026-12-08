unit uPDV.Servico.Login;

{ Login do operador e carga dos parâmetros do caixa (etapa 2 da PoC).

  EMPREGADO.SENHA guarda a senha em texto MAIÚSCULO (confirmado pelo usuário em 08/12/2026):
  a senha digitada é convertida para maiúsculas antes da comparação. }

interface

uses
  System.SysUtils, uPDV.Tipos, uPDV.Config, uPDV.Conexoes,
  uPDV.Repo.Operador, uPDV.Repo.Parametros;

type
  TServicoLogin = class
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    function SenhaConfere(const ADigitada, AGravada: string): Boolean;
  public
    constructor Create(AConfig: TPDVConfig; AConexoes: TConexoes);
    function Autenticar(ACodFunc: Integer; const ASenha: string): TContextoPDV;
  end;

implementation

constructor TServicoLogin.Create(AConfig: TPDVConfig; AConexoes: TConexoes);
begin
  inherited Create;
  FConfig := AConfig;
  FConexoes := AConexoes;
end;

function TServicoLogin.SenhaConfere(const ADigitada, AGravada: string): Boolean;
begin
  case FConfig.ModoSenha of
    msSemValidacao: Result := True;
  else
    Result := UpperCase(Trim(ADigitada)) = Trim(AGravada);
  end;
end;

function TServicoLogin.Autenticar(ACodFunc: Integer; const ASenha: string): TContextoPDV;
var
  Repo: TRepoOperador;
  RepoParam: TRepoParametros;
  Reg: TRegistroOperador;
begin
  Result := Default(TContextoPDV);

  Repo := TRepoOperador.Create(FConexoes);
  try
    Reg := Repo.BuscarAtivo(ACodFunc);
  finally
    Repo.Free;
  end;

  if not Reg.Encontrado then
    raise EPDVErro.Create('Operador não encontrado ou inativo.');
  if not SenhaConfere(ASenha, Reg.SenhaGravada) then
    raise EPDVErro.Create('Senha inválida.');
  if (Reg.DtExpiraSenha > 0) and (Reg.DtExpiraSenha < Date) then
    raise EPDVErro.Create('A senha do operador expirou. Altere a senha no WinThor.');

  RepoParam := TRepoParametros.Create(FConexoes);
  try
    Result.Parametros := RepoParam.Carregar;
  finally
    RepoParam.Free;
  end;
  Result.Operador := Reg.Operador;
end;

end.
