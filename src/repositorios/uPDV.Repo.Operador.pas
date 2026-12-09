unit uPDV.Repo.Operador;

{ Operador do caixa (EMPREGADO no Firebird local). SQL igual à do 2030 (dm00000.qryEMPREGADO). }

interface

uses
  System.SysUtils, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client, uPDV.Tipos, uPDV.Conexoes;

type
  TRegistroOperador = record
    Operador: TOperador;
    SenhaGravada: string;
    DtExpiraSenha: TDateTime;
    Encontrado: Boolean;
  end;

  TRepoOperador = class
  private
    FConexoes: TConexoes;
  public
    constructor Create(AConexoes: TConexoes);
    function BuscarAtivo(ACodFunc: Integer): TRegistroOperador;
    { Nome de guerra em PCEMPR (Oracle). FATURAMENTO_VA localiza o funcionário por ele.
      EMPREGADO.CODFUNC = PCEMPR.MATRICULA (confirmado pelo usuário). }
    function NomeGuerraWinThor(ACodFunc: Integer): string;
  end;

implementation

const
  SQL_EMPREGADO =
    'SELECT EMPREGADO.CODFUNC, EMPREGADO.NOME, EMPREGADO.USUARIO, EMPREGADO.SENHA, ' +
    '       EMPREGADO.CODVEND, EMPREGADO.CODSUP, EMPREGADO.CODSETOR, EMPREGADO.DTEXPIRASENHA ' +
    '  FROM EMPREGADO ' +
    ' WHERE EMPREGADO.CODFUNC = :CODFUNC ' +
    '   AND COALESCE(SITUACAO, ''A'') = ''A''';

  SQL_NOME_GUERRA =
    'SELECT NOME_GUERRA FROM PCEMPR WHERE MATRICULA = :MATRICULA';

constructor TRepoOperador.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

function TRepoOperador.BuscarAtivo(ACodFunc: Integer): TRegistroOperador;
var
  Q: TFDQuery;
begin
  Result := Default(TRegistroOperador);
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_EMPREGADO;
    Q.ParamByName('CODFUNC').AsInteger := ACodFunc;
    Q.Open;
    if Q.IsEmpty then
      Exit;
    Result.Encontrado := True;
    Result.Operador.CodFunc  := Q.FieldByName('CODFUNC').AsInteger;
    Result.Operador.Nome     := Trim(Q.FieldByName('NOME').AsString);
    Result.Operador.Usuario  := Trim(Q.FieldByName('USUARIO').AsString);
    Result.Operador.CodVend  := Q.FieldByName('CODVEND').AsInteger;
    Result.Operador.CodSup   := Q.FieldByName('CODSUP').AsInteger;
    Result.Operador.CodSetor := Q.FieldByName('CODSETOR').AsInteger;
    Result.SenhaGravada      := Q.FieldByName('SENHA').AsString;
    if not Q.FieldByName('DTEXPIRASENHA').IsNull then
      Result.DtExpiraSenha := Q.FieldByName('DTEXPIRASENHA').AsDateTime;
  finally
    Q.Free;
  end;
end;

function TRepoOperador.NomeGuerraWinThor(ACodFunc: Integer): string;
var
  Q: TFDQuery;
begin
  FConexoes.ConectarWinThor;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_NOME_GUERRA;
    Q.ParamByName('MATRICULA').AsInteger := ACodFunc;
    Q.Open;
    if Q.IsEmpty then
      raise EPDVErro.CreateFmt('Funcionário %d não encontrado em PCEMPR (WinThor).', [ACodFunc]);
    Result := Trim(Q.FieldByName('NOME_GUERRA').AsString);
  finally
    Q.Free;
  end;
end;

end.
