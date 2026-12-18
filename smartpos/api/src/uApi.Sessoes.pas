unit uApi.Sessoes;

{ Sessões dos terminais (smart POS). Uma sessão = um caixa aberto por um operador num terminal.

  Cada sessão tem a própria configuração (o .ini do PDV com o banco Firebird do terminal), as próprias
  conexões FireDAC e a venda em andamento. Uma conexão FireDAC não pode ser usada por duas threads ao
  mesmo tempo, e o Horse atende cada requisição numa thread: por isso toda rota trava a sessão
  (Sessao.Travar / Sessao.Liberar) enquanto usa o banco. }

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs, System.DateUtils, System.Generics.Collections,
  uPDV.Tipos, uPDV.Venda, uPDV.Config, uPDV.Conexoes, uPDV.Servico.PaymentHub;

type
  TPixPendente = record
    Ativo: Boolean;
    Valor: Currency;
    CodCob: string;
    Descricao: string;
    CodCobSefaz: string;
    NomeCarteira: string;
    Hub: TResultadoPagHub;
  end;

  TSessaoTerminal = class
  private
    FLock: TCriticalSection;
  public
    Token: string;
    Serial: string;
    Config: TPDVConfig;
    Conexoes: TConexoes;
    Contexto: TContextoPDV;
    VendaAberta: Boolean;
    Venda: TVendaBalcao;
    Pix: TPixPendente;
    UltimoDanfe: string;      // JSON do último DANFE impresso (2ª via)
    UltimoAcesso: TDateTime;
    constructor Create(const ASerial, AArquivoConfigPDV, ABancoTerminal: string);
    destructor Destroy; override;
    procedure Travar;
    { Trava só se ninguém estiver usando a sessão agora (usado pelo reenvio automático). }
    function TentarTravar: Boolean;
    procedure Liberar;
    procedure NovaVenda;
  end;

  TGerenciadorSessoes = class
  private
    FLock: TCriticalSection;
    FSessoes: TDictionary<string, TSessaoTerminal>;
    FLixeira: TList<TSessaoTerminal>;
    { Tira a sessão da lista. O objeto só é liberado minutos depois (ExpirarOciosas), para não sumir
      debaixo de uma requisição que ainda o usa. }
    procedure Descartar(const AToken: string);
  public
    constructor Create;
    destructor Destroy; override;
    { Registra a sessão e devolve o token. Fecha uma sessão anterior do mesmo terminal. }
    function Adicionar(ASessao: TSessaoTerminal): string;
    { Busca a sessão e a devolve travada (quem chama faz Sessao.Liberar). nil = token inválido. }
    function BuscarETravar(const AToken: string): TSessaoTerminal;
    procedure Remover(const AToken: string);
    procedure ExpirarOciosas(AHoras: Integer);
    { Terminal (serial) de outra sessão ativa que já usa o caixa ANumCx, ou '' se ninguém usa. }
    function TerminalNoCaixa(ANumCx: Integer; const ASerial: string): string;
    { Roda AProc em cada sessão ativa que estiver livre agora, uma de cada vez (sessão travada
      durante AProc). Sessão ocupada com uma requisição fica para a próxima rodada. }
    procedure ParaCadaLivre(const AProc: TProc<TSessaoTerminal>);
  end;

const
  HORAS_SESSAO_OCIOSA = 12;

implementation

uses
  Winapi.Windows;

{ TSessaoTerminal }

var
  GLockConfig: TCriticalSection;

constructor TSessaoTerminal.Create(const ASerial, AArquivoConfigPDV, ABancoTerminal: string);
var
  PathAntes: string;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  Serial := ASerial;
  Config := TPDVConfig.Create(AArquivoConfigPDV);
  { Carregar resolve o oci.dll/fbclient.dll (uPDV.Infra.VendorLib): pode regravar o .ini da loja e
    põe a pasta no PATH do processo. Com vários POS entrando juntos, um de cada vez; e o PATH volta
    ao que era, para não crescer a cada login (a pasta já entrou na carga feita ao iniciar). }
  GLockConfig.Enter;
  try
    PathAntes := GetEnvironmentVariable('PATH');
    try
      Config.Carregar;
    finally
      SetEnvironmentVariable('PATH', PChar(PathAntes));
    end;
  finally
    GLockConfig.Leave;
  end;
  { O banco do terminal substitui o [Firebird] Banco do .ini; o resto (Oracle, NFC-e) é comum à loja. }
  Config.FbBanco := ABancoTerminal;
  { No servidor não há impressora: o DANFE vai em JSON para o POS imprimir. }
  Config.NFCe.ImprimirDANFE := False;
  { Vários POS usam o mesmo .ini da loja: a série da NFC-e não pode vir de lá, senão dois caixas
    numerariam a mesma série. Com 0 vale o NUMCXFISCAL do PARAMETRO de cada GDB (um por caixa). }
  Config.NFCe.Serie := 0;
  Conexoes := TConexoes.Create(Config);
  Conexoes.ConectarLocal;
  try
    Conexoes.ConectarWinThor;
  except
    { Off-line: o caixa vende pelo Firebird e envia depois ("Enviar notas"), como no 2030. }
  end;
  UltimoAcesso := Now;
end;

destructor TSessaoTerminal.Destroy;
begin
  Conexoes.Free;
  Config.Free;
  FLock.Free;
  inherited;
end;

procedure TSessaoTerminal.Travar;
begin
  FLock.Enter;
  UltimoAcesso := Now;
end;

function TSessaoTerminal.TentarTravar: Boolean;
begin
  Result := FLock.TryEnter;
end;

procedure TSessaoTerminal.Liberar;
begin
  FLock.Leave;
end;

procedure TSessaoTerminal.NovaVenda;
begin
  Venda := Default(TVendaBalcao);
  Pix := Default(TPixPendente);
  VendaAberta := True;
end;

{ TGerenciadorSessoes }

constructor TGerenciadorSessoes.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FSessoes := TDictionary<string, TSessaoTerminal>.Create;
  FLixeira := TList<TSessaoTerminal>.Create;
end;

destructor TGerenciadorSessoes.Destroy;
var
  S: TSessaoTerminal;
begin
  for S in FSessoes.Values do
    S.Free;
  for S in FLixeira do
    S.Free;
  FLixeira.Free;
  FSessoes.Free;
  FLock.Free;
  inherited;
end;

procedure TGerenciadorSessoes.Descartar(const AToken: string);
var
  S: TSessaoTerminal;
begin
  { Chamado com FLock já travado. }
  if not FSessoes.TryGetValue(AToken, S) then
    Exit;
  FSessoes.Remove(AToken);
  S.Token := '';
  S.UltimoAcesso := Now;
  FLixeira.Add(S);
end;

function TGerenciadorSessoes.Adicionar(ASessao: TSessaoTerminal): string;
var
  Par: TPair<string, TSessaoTerminal>;
  Antigas: TList<string>;
  T: string;
begin
  Result := TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', '');
  ASessao.Token := Result;
  FLock.Enter;
  Antigas := TList<string>.Create;
  try
    for Par in FSessoes do
      if SameText(Par.Value.Serial, ASessao.Serial) then
        Antigas.Add(Par.Key);
    for T in Antigas do
      Descartar(T);
    FSessoes.Add(Result, ASessao);
  finally
    Antigas.Free;
    FLock.Leave;
  end;
end;

function TGerenciadorSessoes.BuscarETravar(const AToken: string): TSessaoTerminal;
begin
  FLock.Enter;
  try
    if not FSessoes.TryGetValue(AToken, Result) then
      Result := nil;
  finally
    FLock.Leave;
  end;
  if Result = nil then
    Exit;
  Result.Travar;
  { Descartada enquanto esperava a vez (logout/novo login no mesmo terminal). }
  if Result.Token <> AToken then
  begin
    Result.Liberar;
    Result := nil;
  end;
end;

procedure TGerenciadorSessoes.Remover(const AToken: string);
begin
  FLock.Enter;
  try
    Descartar(AToken);
  finally
    FLock.Leave;
  end;
end;

procedure TGerenciadorSessoes.ExpirarOciosas(AHoras: Integer);
var
  Par: TPair<string, TSessaoTerminal>;
  Velhas: TList<string>;
  T: string;
  I: Integer;
begin
  FLock.Enter;
  Velhas := TList<string>.Create;
  try
    for Par in FSessoes do
      if HoursBetween(Now, Par.Value.UltimoAcesso) >= AHoras then
        Velhas.Add(Par.Key);
    for T in Velhas do
      Descartar(T);
    for I := FLixeira.Count - 1 downto 0 do
      if MinutesBetween(Now, FLixeira[I].UltimoAcesso) >= 10 then
      begin
        FLixeira[I].Free;
        FLixeira.Delete(I);
      end;
  finally
    Velhas.Free;
    FLock.Leave;
  end;
end;

function TGerenciadorSessoes.TerminalNoCaixa(ANumCx: Integer; const ASerial: string): string;
var
  S: TSessaoTerminal;
begin
  Result := '';
  FLock.Enter;
  try
    for S in FSessoes.Values do
      if (S.Contexto.Parametros.NumCx = ANumCx) and not SameText(S.Serial, ASerial) then
        Exit(S.Serial);
  finally
    FLock.Leave;
  end;
end;

procedure TGerenciadorSessoes.ParaCadaLivre(const AProc: TProc<TSessaoTerminal>);
var
  Lista: TArray<TSessaoTerminal>;
  S: TSessaoTerminal;
begin
  { Foto da lista; os objetos não somem durante a rodada porque ExpirarOciosas roda na mesma
    thread, depois desta. }
  FLock.Enter;
  try
    Lista := FSessoes.Values.ToArray;
  finally
    FLock.Leave;
  end;
  for S in Lista do
  begin
    if not S.TentarTravar then
      Continue;
    try
      if S.Token <> '' then
        AProc(S);
    finally
      S.Liberar;
    end;
  end;
end;

initialization
  GLockConfig := TCriticalSection.Create;

finalization
  GLockConfig.Free;

end.
