unit uApi.WebSocket;

(* WebSocket da API para o smart POS.

   O Payment Hub do WinThor não empurra o resultado: o 2030 consulta o status em ciclo. Aqui a API
   faz essa consulta e avisa o POS pelo WebSocket /ws quando o PIX, o cartão ou outra carteira
   digital muda para aprovado, cancelado ou erro. O POS deixa de perguntar o status a cada 3 segundos.

   O servidor continua sem banco. As conexões e as cobranças em acompanhamento ficam só na memória
   do processo; se a API reiniciar, o POS volta a consultar GET /pix/cobrancas/:id. *)

interface

uses
  Horse, Horse.Core.WebSocket, uApi.Config;

procedure RegistrarWebSocket;
procedure IniciarCanalHub;
{ Passa a acompanhar no Hub a cobrança recém-criada deste caixa. }
procedure AcompanharPagamentoHub(const ACaixa: TCaixaPOS; const ATransacao, AForma: string);

implementation

uses
  Winapi.ActiveX, System.SysUtils, System.Classes, System.JSON, System.SyncObjs,
  System.Generics.Collections, System.DateUtils,
  uPDV.Tipos, uPDV.Servico.PaymentHub,
  uApi.Json, uApi.Seguranca, uApi.Passagem;

type
  TAcompanhamento = record
    Caixa: TCaixaPOS;
    Transacao: string;
    Forma: string;
    Ultimo: string;
    Desde: TDateTime;
  end;

var
  GLock: TCriticalSection;
  GConexoes: TDictionary<string, IHorseWebSocketConnection>;
  GFila: TList<TAcompanhamento>;
  GThread: TThread;

function StatusTexto(AStatus: TStatusPagHub): string;
begin
  case AStatus of
    sphAprovado: Result := 'aprovado';
    sphPendente: Result := 'aguardando';
    sphCancelado: Result := 'cancelado';
    sphErro: Result := 'erro';
  else
    Result := 'desconhecido';
  end;
end;

function TokenDaConexao(Req: THorseRequest): string;
begin
  Result := Trim(Req.Headers['Authorization']);
  if SameText(Copy(Result, 1, 7), 'Bearer ') then
    Result := Trim(Copy(Result, 8, MaxInt));
  if Result = '' then
    Result := Trim(Req.Query['token']);
end;

procedure GuardarConexao(const ASerial: string; const AConn: IHorseWebSocketConnection);
var
  Antiga: IHorseWebSocketConnection;
begin
  GLock.Enter;
  try
    if GConexoes.TryGetValue(ASerial, Antiga) and (Antiga <> nil) and Antiga.IsConnected then
      Antiga.Close(1000, 'nova conexao');
    GConexoes.AddOrSetValue(ASerial, AConn);
  finally
    GLock.Leave;
  end;
end;

procedure TirarConexao(const ASerial: string; const AConn: IHorseWebSocketConnection);
var
  Atual: IHorseWebSocketConnection;
begin
  GLock.Enter;
  try
    if GConexoes.TryGetValue(ASerial, Atual) and (Atual = AConn) then
      GConexoes.Remove(ASerial);
  finally
    GLock.Leave;
  end;
end;

procedure EnviarAoPos(const ASerial, ATexto: string);
var
  Conn: IHorseWebSocketConnection;
begin
  GLock.Enter;
  try
    if not GConexoes.TryGetValue(ASerial, Conn) then
      Exit;
  finally
    GLock.Leave;
  end;
  if (Conn <> nil) and Conn.IsConnected then
    Conn.SendText(ATexto);
end;

procedure AcompanharPagamentoHub(const ACaixa: TCaixaPOS; const ATransacao, AForma: string);
var
  A: TAcompanhamento;
  I: Integer;
begin
  if Trim(ATransacao) = '' then
    Exit;
  A.Caixa := ACaixa;
  A.Transacao := Trim(ATransacao);
  A.Forma := Trim(AForma);
  if A.Forma = '' then
    A.Forma := 'pix';
  A.Ultimo := 'aguardando';
  A.Desde := Now;
  GLock.Enter;
  try
    for I := 0 to GFila.Count - 1 do
      if SameText(GFila[I].Caixa.Serial, ACaixa.Serial) and SameText(GFila[I].Transacao, A.Transacao) then
        Exit;
    GFila.Add(A);
  finally
    GLock.Leave;
  end;
end;

procedure RotaWebSocket(Req: THorseRequest; Res: THorseResponse);
var
  Serial: string;
  Caixa: TCaixaPOS;
begin
  Serial := ValidarToken(TokenDaConexao(Req), ConfigApi.Segredo);
  if Serial = '' then
  begin
    Res.Status(401).Send('{"erro":"Aparelho sem registro válido. Registre o POS de novo na tela de configuração."}');
    Exit;
  end;
  if not ConfigApi.CaixaDoTerminal(Serial, Caixa) then
  begin
    Res.Status(403).Send('{"erro":"Aparelho fora do [Terminais] do PDV2030Api.ini."}');
    Exit;
  end;
  Res.UpgradeToWebSocket(
    procedure(const AConn: IHorseWebSocketConnection)
    var
      O: TJSONObject;
    begin
      GuardarConexao(Serial, AConn);
      Writeln(Format('WebSocket: POS %s conectado no caixa %d.', [Serial, Caixa.NumCx]));
      O := TJSONObject.Create;
      try
        O.AddPair('tipo', 'ligado');
        O.AddPair('serial', Serial);
        O.AddPair('numcx', TJSONNumber.Create(Caixa.NumCx));
        AConn.SendText(O.ToJSON);
      finally
        O.Free;
      end;
      AConn.OnMessage :=
        procedure(const AConnection: IHorseWebSocketConnection; const AText: string)
        var
          V: TJSONValue;
          B: TJSONObject;
          Tx, Forma: string;
        begin
          V := TJSONObject.ParseJSONValue(AText);
          try
            if not (V is TJSONObject) then
              Exit;
            B := TJSONObject(V);
            if SameText(LerStr(B, 'acao'), 'acompanhar') then
            begin
              Tx := LerStr(B, 'transacao');
              Forma := LerStr(B, 'forma');
              AcompanharPagamentoHub(Caixa, Tx, Forma);
            end
            else if SameText(LerStr(B, 'acao'), 'ping') then
              AConnection.SendText('{"tipo":"pong"}');
          finally
            V.Free;
          end;
        end;
      AConn.OnDisconnect :=
        procedure(const AConnection: IHorseWebSocketConnection)
        begin
          TirarConexao(Serial, AConnection);
          Writeln(Format('WebSocket: POS %s desconectou.', [Serial]));
        end;
    end);
end;

procedure ConsultarUm(var A: TAcompanhamento; out AMudou: Boolean; out AAviso: string);
var
  St: TResultadoPagHub;
  Txt: string;
  O: TJSONObject;
  Caixa: TCaixaPOS;
  Transacao: string;
begin
  AMudou := False;
  AAviso := '';
  Caixa := A.Caixa;
  Transacao := A.Transacao;
  UsarPassagem(Caixa,
    procedure(P: TPassagem)
    var
      Ctx: TContextoPDV;
      Hub: TServicoPaymentHub;
      Op: TOperador;
    begin
      P.GarantirOracle;
      P.PrepararParametro(nil);
      Op := Default(TOperador);
      Ctx := P.Contexto(Op);
      Hub := TServicoPaymentHub.Create;
      try
        St := Hub.ConsultarStatus(Ctx.Parametros, Caixa.CodFilial, Caixa.NumCx, Transacao);
      finally
        Hub.Free;
      end;
    end);
  Txt := StatusTexto(St.Status);
  { sphErro aqui é falha da consulta (HTTP/JSON), não recusa do Hub. Tenta de novo no próximo ciclo. }
  if Txt = 'erro' then
    Exit;
  if (Txt = A.Ultimo) or (Txt = 'aguardando') or (Txt = 'desconhecido') then
  begin
    A.Ultimo := Txt;
    Exit;
  end;
  A.Ultimo := Txt;
  AMudou := True;
  O := TJSONObject.Create;
  try
    O.AddPair('tipo', 'pagamento');
    O.AddPair('forma', A.Forma);
    O.AddPair('status', Txt);
    O.AddPair('transacao', A.Transacao);
    O.AddPair('nsu', St.Nsu);
    O.AddPair('processador', St.Processador);
    O.AddPair('mensagem', St.Mensagem);
    AAviso := O.ToJSON;
  finally
    O.Free;
  end;
end;

procedure CicloHub;
var
  Copia: TArray<TAcompanhamento>;
  I: Integer;
  Mudou: Boolean;
  Aviso: string;
  A: TAcompanhamento;
begin
  GLock.Enter;
  try
    Copia := GFila.ToArray;
  finally
    GLock.Leave;
  end;
  for I := 0 to High(Copia) do
  begin
    A := Copia[I];
    { Cobrança esquecida há 15 minutos sai da fila; o POS já desistiu ou consultou pelo GET. }
    if MinutesBetween(Now, A.Desde) >= 15 then
    begin
      GLock.Enter;
      try
        for var J := GFila.Count - 1 downto 0 do
          if SameText(GFila[J].Transacao, A.Transacao) and SameText(GFila[J].Caixa.Serial, A.Caixa.Serial) then
            GFila.Delete(J);
      finally
        GLock.Leave;
      end;
      Continue;
    end;
    try
      ConsultarUm(A, Mudou, Aviso);
    except
      Continue;
    end;
    GLock.Enter;
    try
      for var J := 0 to GFila.Count - 1 do
        if SameText(GFila[J].Transacao, A.Transacao) and SameText(GFila[J].Caixa.Serial, A.Caixa.Serial) then
        begin
          var Atual := GFila[J];
          Atual.Ultimo := A.Ultimo;
          GFila[J] := Atual;
          if Mudou then
            GFila.Delete(J);
          Break;
        end;
    finally
      GLock.Leave;
    end;
    if Mudou then
      EnviarAoPos(A.Caixa.Serial, Aviso);
  end;
end;

procedure IniciarCanalHub;
begin
  if GThread <> nil then
    Exit;
  GThread := TThread.CreateAnonymousThread(
    procedure
    begin
      CoInitialize(nil);
      try
        while not TThread.CheckTerminated do
        begin
          try
            CicloHub;
          except
          end;
          Sleep(2000);
        end;
      finally
        CoUninitialize;
      end;
    end);
  GThread.FreeOnTerminate := False;
  GThread.Start;
end;

procedure RegistrarWebSocket;
begin
  THorse.Get('/ws', RotaWebSocket);
end;

initialization
  GLock := TCriticalSection.Create;
  GConexoes := TDictionary<string, IHorseWebSocketConnection>.Create;
  GFila := TList<TAcompanhamento>.Create;

finalization
  if GThread <> nil then
  begin
    GThread.Terminate;
    GThread.WaitFor;
    FreeAndNil(GThread);
  end;
  GFila.Free;
  GConexoes.Free;
  GLock.Free;

end.
