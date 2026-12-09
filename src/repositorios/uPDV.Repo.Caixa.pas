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
  O suprimento (fundo de troco) é outra função do 2030 (tecla O, TfrmSuprimento); só abre aqui com TIPOIMP 'S'. }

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

  TRepoCaixa = class
  private
    FConexoes: TConexoes;
    function ControlaAbertura: Boolean;
    procedure AtualizarPCCAIXA(ANumCx: Integer; ACodFunc: Integer);
  public
    constructor Create(AConexoes: TConexoes);
    procedure AbrirSessao(const AContexto: TContextoPDV);
    procedure FecharSessao(const AContexto: TContextoPDV);
    function RegistrarInicioDia(const AContexto: TContextoPDV): TResultadoInicioDia;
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

end.
