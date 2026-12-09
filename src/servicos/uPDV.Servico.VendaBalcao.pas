unit uPDV.Servico.VendaBalcao;

{ Fechamento da venda de balcão, na ordem do Tfrm00300.spfecharClick do 2030:
    1. grava no banco local (NFSAID, SAIDAI, NFBASE, CRECEBER, PCDETALHECUPOM) e faz commit;
    2. se o WinThor estiver acessível, envia na hora (prc_GRAVAONLINE). Se falhar, a venda fica no banco
       local e o caixa continua: "Problema de conexão, o sistema a partir de agora irá trabalhar off-line."
       O reenvio é pelo "W - Valida Notas no WinThor" (ValidaNFnoOracle).
  A NFC-e (etapa 4) entra entre o passo 1 e o 2, como no 2030. }

interface

uses
  System.SysUtils, uPDV.Tipos, uPDV.Venda, uPDV.Config, uPDV.Conexoes, uPDV.Repo.VendaLocal,
  uPDV.Repo.VendaWinThor;

type
  TServicoVendaBalcao = class
  private
    FConexoes: TConexoes;
    FLocal: TRepoVendaLocal;
    FWinThor: TRepoVendaWinThor;
    FVersao: string;
  public
    constructor Create(AConfig: TPDVConfig; AConexoes: TConexoes);
    destructor Destroy; override;
    function Finalizar(const AContexto: TContextoPDV; const AVenda: TVendaBalcao): TResultadoVendaBalcao;
    { Envia uma nota já gravada no banco local. }
    function EnviarNota(const AContexto: TContextoPDV; ANumNota: Integer): TEnvioNota;
    { "W - Valida Notas no WinThor": confere as notas do período e envia as que faltam. }
    function ValidarNotas(const AContexto: TContextoPDV; ADataIni, ADataFim: TDate): TResumoValidaNotas;
    property Versao: string read FVersao;
  end;

implementation

constructor TServicoVendaBalcao.Create(AConfig: TPDVConfig; AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
  FVersao := AConfig.VersaoRotina;
  FLocal := TRepoVendaLocal.Create(AConexoes);
  FWinThor := TRepoVendaWinThor.Create(AConexoes, FVersao);
end;

destructor TServicoVendaBalcao.Destroy;
begin
  FWinThor.Free;
  FLocal.Free;
  inherited;
end;

function TServicoVendaBalcao.EnviarNota(const AContexto: TContextoPDV; ANumNota: Integer): TEnvioNota;
begin
  Result := FWinThor.Enviar(AContexto, ANumNota);
  FLocal.MarcarEnviada(ANumNota, Result.NumTransVenda);
end;

function TServicoVendaBalcao.Finalizar(const AContexto: TContextoPDV;
  const AVenda: TVendaBalcao): TResultadoVendaBalcao;
var
  Envio: TEnvioNota;
  Pg: TPagamentoVenda;
  Venda: TVendaBalcao;
begin
  Result := Default(TResultadoVendaBalcao);
  Venda := AVenda;
  { prc_RateioDescontoAcrescimo do 2030: distribui rodapé nos itens antes de gravar SAIDAI. }
  Venda.RatearRodape;
  Result.NumNota := FLocal.Gravar(AContexto, Venda, FVersao);
  for Pg in Venda.Pagamentos do
    Result.Troco := Result.Troco + Pg.Troco;

  if not FConexoes.WinThorDisponivel then
  begin
    Result.MensagemEnvio := 'O sistema está trabalhando off-line. A venda ficou no caixa e será enviada ' +
      'ao WinThor pelo "W - Valida Notas".';
    Exit;
  end;
  try
    Envio := EnviarNota(AContexto, Result.NumNota);
    Result.EnviadaWinThor := True;
    Result.NumTransVenda := Envio.NumTransVenda;
    Result.NumPed := Envio.NumPed;
  except
    on E: Exception do
      Result.MensagemEnvio := 'Erro ao gravar a venda no WinThor. Cupom/Nota: ' + IntToStr(Result.NumNota) +
        #13#10'Retorno do Sistema: ' + E.Message + #13#10#13#10 +
        'A venda ficou gravada no caixa e será enviada pelo "W - Valida Notas".';
  end;
end;

function TServicoVendaBalcao.ValidarNotas(const AContexto: TContextoPDV; ADataIni,
  ADataFim: TDate): TResumoValidaNotas;
var
  Notas: TArray<Integer>;
  N: Integer;
  Envio: TEnvioNota;
begin
  Result := Default(TResumoValidaNotas);
  FConexoes.ConectarWinThor;
  Notas := FLocal.NotasPendentes(ADataIni, ADataFim);
  for N in Notas do
  begin
    Inc(Result.Verificadas);
    try
      Envio := EnviarNota(AContexto, N);
      if Envio.JaExistia then
        Inc(Result.JaExistiam)
      else
        Inc(Result.Enviadas);
    except
      on E: Exception do
      begin
        Inc(Result.Erros);
        Result.Mensagens := Result.Mensagens + Format('Nota %d: %s', [N, E.Message]) + #13#10;
      end;
    end;
  end;
end;

end.
