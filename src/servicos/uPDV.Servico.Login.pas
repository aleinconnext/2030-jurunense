unit uPDV.Servico.Login;

{ Login do operador e carga dos parâmetros do caixa (etapa 2 da PoC).

  EMPREGADO.SENHA guarda a senha em texto MAIÚSCULO (confirmado pelo usuário em 08/12/2026):
  a senha digitada é convertida para maiúsculas antes da comparação. }

interface

uses
  System.SysUtils, uPDV.Tipos, uPDV.Config, uPDV.Conexoes,
  uPDV.Repo.Operador, uPDV.Repo.Parametros, uPDV.Repo.Caixa;

type
  TServicoLogin = class
  private
    FConfig: TPDVConfig;
    FConexoes: TConexoes;
    function SenhaConfere(const ADigitada, AGravada: string): Boolean;
  public
    constructor Create(AConfig: TPDVConfig; AConexoes: TConexoes);
    function Autenticar(ACodFunc: Integer; const ASenha: string): TContextoPDV;
    { Confere a senha do operador (EMPREGADO.SENHA), sem abrir sessão: usada para liberar o caixa suspenso. }
    function ConfereSenha(ACodFunc: Integer; const ASenha: string): Boolean;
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

function TServicoLogin.ConfereSenha(ACodFunc: Integer; const ASenha: string): Boolean;
var
  Repo: TRepoOperador;
  Reg: TRegistroOperador;
begin
  Repo := TRepoOperador.Create(FConexoes);
  try
    Reg := Repo.BuscarAtivo(ACodFunc);
  finally
    Repo.Free;
  end;
  Result := Reg.Encontrado and SenhaConfere(ASenha, Reg.SenhaGravada);
end;

function TServicoLogin.Autenticar(ACodFunc: Integer; const ASenha: string): TContextoPDV;
var
  Repo: TRepoOperador;
  RepoParam: TRepoParametros;
  Reg: TRegistroOperador;
  RepoCaixa: TRepoCaixa;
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
    { Com WinThor on-line, espelha Hub/535 (PCFILIAL) no PARAMETRO e recarrega. }
    try
      if RepoParam.AtualizarHubDoWinThor(Result.Parametros.CodFilial) then
        Result.Parametros := RepoParam.Carregar;
    except
      { Off-line ou colunas Hub ausentes: segue com o que já está no Firebird. }
    end;
    { Mesmo caminho para o espelho da filial (emitente da NFC-e e parâmetros de venda). }
    try
      if RepoParam.AtualizarFilialDoWinThor(Result.Parametros.CodFilial) then
        Result.Parametros := RepoParam.Carregar;
    except
      { Off-line ou PCFILIAL/PARAMFILIAL indisponível: segue com o que já está no Firebird. }
    end;
    { Certificado A1 + CSC da rotina 535 (BIN 39: CERTIFICADOA1 / IDTOKEN / TOKEN). }
    try
      if RepoParam.AtualizarCertificadoDoWinThor(Result.Parametros.CodFilial) then
        Result.Parametros := RepoParam.Carregar;
    except
      { Off-line ou BLOB/DECRYPT ausente: emissão NFC-e usará o que já estiver no Firebird. }
    end;
  finally
    RepoParam.Free;
  end;
  Result.Operador := Reg.Operador;

  { Abertura da sessão do caixa, como o login do 2030: PARAMETRO (CODFUNC, DTINICIO, POSICAO) e
    PCCAIXA.CODFUNCCX no WinThor quando on-line. }
  RepoCaixa := TRepoCaixa.Create(FConexoes);
  try
    try
      RepoCaixa.AbrirSessao(Result);
    except
      on E: Exception do
        raise EPDVErro.Create('Não foi possível registrar a abertura do caixa no banco local: ' + E.Message);
    end;
  finally
    RepoCaixa.Free;
  end;
end;

end.
