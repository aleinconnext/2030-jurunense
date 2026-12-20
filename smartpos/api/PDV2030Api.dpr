program PDV2030Api;

{ API REST do PDV 2030 Jurunense para o smart POS Getnet (Delphi 11, Win32, console).

  Projeto à parte: usa as units de ..\..\src (domínio, infra, repositórios e serviços do PDV Windows)
  só para leitura, pelo caminho abaixo. Nada em src/ é alterado. Veja smartpos/README.md. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  Horse,
  uPDV.Tipos in '..\..\src\dominio\uPDV.Tipos.pas',
  uPDV.Venda in '..\..\src\dominio\uPDV.Venda.pas',
  uPDV.Config in '..\..\src\infra\uPDV.Config.pas',
  uPDV.Infra.VendorLib in '..\..\src\infra\uPDV.Infra.VendorLib.pas',
  uPDV.Conexoes in '..\..\src\infra\uPDV.Conexoes.pas',
  uPDV.Repo.Parametros in '..\..\src\repositorios\uPDV.Repo.Parametros.pas',
  uPDV.Repo.Operador in '..\..\src\repositorios\uPDV.Repo.Operador.pas',
  uPDV.Repo.Cadastros in '..\..\src\repositorios\uPDV.Repo.Cadastros.pas',
  uPDV.Repo.Caixa in '..\..\src\repositorios\uPDV.Repo.Caixa.pas',
  uPDV.Repo.VendaLocal in '..\..\src\repositorios\uPDV.Repo.VendaLocal.pas',
  uPDV.Repo.VendaWinThor in '..\..\src\repositorios\uPDV.Repo.VendaWinThor.pas',
  uPDV.Repo.VendaAssistida in '..\..\src\repositorios\uPDV.Repo.VendaAssistida.pas',
  uPDV.Repo.PedidoVA in '..\..\src\repositorios\uPDV.Repo.PedidoVA.pas',
  uPDV.Repo.Importacao in '..\..\src\repositorios\uPDV.Repo.Importacao.pas',
  uPDV.Repo.Exportacao in '..\..\src\repositorios\uPDV.Repo.Exportacao.pas',
  uPDV.Servico.VendaAssistida in '..\..\src\servicos\uPDV.Servico.VendaAssistida.pas',
  uPDV.Servico.PaymentHub in '..\..\src\servicos\uPDV.Servico.PaymentHub.pas',
  uApi.Config in 'src\uApi.Config.pas',
  uApi.Json in 'src\uApi.Json.pas',
  uApi.Seguranca in 'src\uApi.Seguranca.pas',
  uApi.Passagem in 'src\uApi.Passagem.pas',
  uApi.Carga in 'src\uApi.Carga.pas',
  uApi.Danfe in 'src\uApi.Danfe.pas',
  uApi.Contingencia in 'src\uApi.Contingencia.pas',
  uApi.Eventos in 'src\uApi.Eventos.pas',
  uApi.Setup in 'src\uApi.Setup.pas',
  uApi.SetupAuth in 'src\uApi.SetupAuth.pas',
  uApi.CaixasWinThor in 'src\uApi.CaixasWinThor.pas',
  uApi.WebSocket in 'src\uApi.WebSocket.pas',
  uApi.Rotas in 'src\uApi.Rotas.pas';

{ O servidor não tem banco nem sessão: cada smart POS é um caixa com o próprio SQLite. Aqui ficam só o
  pool de conexões Oracle e os bancos de passagem em memória (uApi.Passagem), um por requisição. }

var
  CfgPDV: TPDVConfig;
  CfgApi: TApiConfig;

begin
  ReportMemoryLeaksOnShutdown := False;
  { Como no PDV (fix/oracle-vendorlib-deploy): oci.dll e o Instant Client ficam na pasta do
    PDV2030Api.exe. O compilar-api.bat copia do bin\ do PDV. }
  PrepararPastaDllsDoExe;
  try
    CfgApi := TApiConfig.CarregarPadrao;
    CfgPDV := TPDVConfig.Create(CfgApi.ConfigPDV);
    CfgPDV.Carregar;
    { A API nunca imprime: o DANFE sai na impressora do POS. }
    CfgPDV.NFCe.ImprimirDANFE := False;
    IniciarPassagem(CfgPDV, CfgApi);
    RegistrarRotas;
  except
    on E: Exception do
    begin
      Writeln('Erro ao iniciar: ', E.Message);
      ExitCode := 1;
      Exit;
    end;
  end;

  THorse.Listen(PortaServidor,
    procedure
    begin
      Writeln(Format('PDV2030 API smart POS (ponte, sem banco) na porta %d. Ctrl+C para sair.', [PortaServidor]));
    end);
end.
