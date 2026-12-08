unit uPDV.Servico.VendaAssistida;

{ Faturamento da venda assistida (pedido TV7 -> TV8), reproduzindo a sequência do 2030.

  Fase 1 (transação confirmada):
    trava o pedido -> reserva NUMCAR (e NUMCAR_RI) -> grava PCCARREG 'VENDA CHECK OUT 2030'
    -> marca PCPEDC/PCPEDI com NUMCAR e POSICAO 'M' -> COMMIT.
    Motivo do commit: P_FATURA_AUTOSERVICO_VA grava OBSFATUR em PCCARREG numa transação
    autônoma, que não enxerga uma linha ainda não confirmada. (Inferência a partir do fonte; validar na PoC.)
  Fase 2 (transação própria):
    P_FATURA_AUTOSERVICO_VA -> confere se o TV8 foi gerado -> COMMIT.
    Em erro: ROLLBACK, lê PCCARREG.OBSFATUR e desfaz a fase 1 (pedido volta para 'L').

  A NFC-e da parte RI é emitida pelo PDV antes da fase 2 (NumCupom). A NF-e mod. 55
  continua pela rotina 1452 do WinThor (decisão de 08/12/2026). }

interface

uses
  System.SysUtils, System.StrUtils, uPDV.Tipos, uPDV.Conexoes, uPDV.Repo.VendaAssistida;

type
  TServicoVendaAssistida = class
  private
    FConexoes: TConexoes;
    FRepo: TRepoVendaAssistida;
    procedure Desfazer(ANumPed, ANumCar: Int64);
  public
    constructor Create(AConexoes: TConexoes);
    destructor Destroy; override;

    function ListarPendentes(const AContexto: TContextoPDV; const AFiltro: TFiltroPedidosVA): TPedidosVAResumo;
    function NomeCliente(ACodCli: Int64): string;
    function Faturar(const AContexto: TContextoPDV; const ADados: TDadosFaturamentoVA): TResultadoFaturamentoVA;
  end;

implementation

constructor TServicoVendaAssistida.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
  FRepo := TRepoVendaAssistida.Create(AConexoes);
end;

destructor TServicoVendaAssistida.Destroy;
begin
  FRepo.Free;
  inherited;
end;

function TServicoVendaAssistida.ListarPendentes(const AContexto: TContextoPDV;
  const AFiltro: TFiltroPedidosVA): TPedidosVAResumo;
begin
  Result := FRepo.ListarPendentes(AContexto.Parametros.CodFilial, AFiltro);
end;

function TServicoVendaAssistida.NomeCliente(ACodCli: Int64): string;
begin
  Result := FRepo.NomeCliente(ACodCli);
end;

procedure TServicoVendaAssistida.Desfazer(ANumPed, ANumCar: Int64);
begin
  FConexoes.WinThor.StartTransaction;
  try
    FRepo.DesfazerMarcacao(ANumPed, ANumCar);
    FConexoes.WinThor.Commit;
  except
    FConexoes.WinThor.Rollback;
    raise;
  end;
end;

function TServicoVendaAssistida.Faturar(const AContexto: TContextoPDV;
  const ADados: TDadosFaturamentoVA): TResultadoFaturamentoVA;
var
  Pedido: TPedidoVA;
  P: TParamsFaturaVA;
  NumPedTV8, NumTrans: Int64;
  Msg: string;
begin
  Result := Default(TResultadoFaturamentoVA);

  if not FConexoes.WinThorDisponivel then
    raise EFaturamentoVA.Create('Não é permitido faturar sem conexão com o servidor.');

  { ---------- Fase 1: preparar carga e marcar o pedido ---------- }
  FConexoes.WinThor.StartTransaction;
  try
    Pedido := FRepo.TravarPedido(ADados.NumPed);

    if Pedido.CondVenda <> CONDVENDA_VENDA_ASSISTIDA then
      raise EFaturamentoVA.CreateFmt('O pedido %d não é de venda assistida (CONDVENDA = %d).',
        [Pedido.NumPed, Pedido.CondVenda]);
    if Pedido.Posicao = 'M' then
      raise EFaturamentoVA.CreateFmt('O pedido %d já está em faturamento (carga %d). ' +
        'Verifique se outro caixa não está faturando ou se um faturamento anterior foi interrompido.',
        [Pedido.NumPed, Pedido.NumCar]);
    if Pedido.Posicao <> 'L' then
      raise EFaturamentoVA.CreateFmt('O pedido %d está na posição "%s" e não pode ser faturado.',
        [Pedido.NumPed, Pedido.Posicao]);

    Result.NumCar := FRepo.ReservarNumCar;
    if Pedido.TemRI then
      Result.NumCarRI := FRepo.ReservarNumCar;

    FRepo.GravarCarregamento(Result.NumCar, Pedido, ADados.CodFuncOperador);
    FRepo.MarcarPedidoFaturando(Pedido.NumPed, Result.NumCar);
    FConexoes.WinThor.Commit;
  except
    FConexoes.WinThor.Rollback;
    raise;
  end;

  { ---------- Fase 2: faturar ---------- }
  P := Default(TParamsFaturaVA);
  P.DataEmissao      := Date;
  P.Emitente         := ADados.NomeGuerraOperador;
  P.NumCar           := Result.NumCar;
  P.CodCobranca      := ADados.CodCob;
  P.DataSaida        := Date;
  P.DataEntrega      := Date;
  P.CodFilial        := Pedido.CodFilial;
  { pnnumnotafiscal só é usado em FATURAMENTO_VA.definirnumnota quando TIPOVENDA = 'VA' (venda avulsa).
    Com SERIEECF = 'X' e CONDVENDA 7, o número da nota vem de pnNUMCUPOM (se > 0) ou do NUMTRANSVENDA. }
  P.NumNotaFiscal    := 0;
  P.NumCarRI         := Result.NumCarRI;
  P.NumCupom         := ADados.NumCupom;
  P.NumCheckout      := ADados.NumCheckout;
  P.CodFuncCheckout  := ADados.CodFuncOperador;
  if Pedido.SomenteRI then
    P.NumPedECF := NUMPEDECF_2030_SO_RI
  else
    P.NumPedECF := NUMPEDECF_2030_COM_OUTROS;
  P.NumSerieECF      := NUMSERIEECF_NFCE;
  P.NumCaixaFiscal   := ADados.NumCaixaFiscal;
  P.NovoPrazoMedio   := -1;
  P.CodCob           := ADados.CodCob;
  P.NumTransVendaTV7 := 0;

  FConexoes.WinThor.StartTransaction;
  try
    FRepo.ExecutarFaturamento(P);
    if not FRepo.BuscarTV8(Pedido.NumPed, NumPedTV8, NumTrans) then
      raise EFaturamentoVA.Create('A procedure terminou sem gerar o pedido TV8.');
    FConexoes.WinThor.Commit;

    Result.Sucesso := True;
    Result.NumPedTV8 := NumPedTV8;
    Result.NumTransVendaTV8 := NumTrans;
    Result.Mensagem := FRepo.MensagemFaturamento(Result.NumCar);
  except
    on E: Exception do
    begin
      FConexoes.WinThor.Rollback;
      Msg := '';
      try
        Msg := FRepo.MensagemFaturamento(Result.NumCar);
      except
        // mensagem é complementar
      end;
      try
        Desfazer(Pedido.NumPed, Result.NumCar);
      except
        on E2: Exception do
          Msg := Msg + #13#10'Atenção: não foi possível desfazer a marcação do pedido: ' + E2.Message;
      end;
      raise EFaturamentoVA.Create('Falha no faturamento do pedido ' + IntToStr(Pedido.NumPed) + ': ' +
        E.Message + IfThen(Msg <> '', #13#10'Retorno do WinThor: ' + Msg, ''));
    end;
  end;
end;

end.
