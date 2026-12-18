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
  uPDV.Repo.Produtos in '..\..\src\repositorios\uPDV.Repo.Produtos.pas',
  uPDV.Repo.VendaLocal in '..\..\src\repositorios\uPDV.Repo.VendaLocal.pas',
  uPDV.Repo.VendaWinThor in '..\..\src\repositorios\uPDV.Repo.VendaWinThor.pas',
  uPDV.Repo.VendaAssistida in '..\..\src\repositorios\uPDV.Repo.VendaAssistida.pas',
  uPDV.Repo.PedidoVA in '..\..\src\repositorios\uPDV.Repo.PedidoVA.pas',
  uPDV.Repo.Importacao in '..\..\src\repositorios\uPDV.Repo.Importacao.pas',
  uPDV.Repo.Exportacao in '..\..\src\repositorios\uPDV.Repo.Exportacao.pas',
  uPDV.Servico.Login in '..\..\src\servicos\uPDV.Servico.Login.pas',
  uPDV.Servico.VendaBalcao in '..\..\src\servicos\uPDV.Servico.VendaBalcao.pas',
  uPDV.Servico.VendaAssistida in '..\..\src\servicos\uPDV.Servico.VendaAssistida.pas',
  uPDV.Servico.NFCe in '..\..\src\servicos\uPDV.Servico.NFCe.pas',
  uPDV.Servico.PaymentHub in '..\..\src\servicos\uPDV.Servico.PaymentHub.pas',
  uPDV.UI.Danfe in '..\..\src\ui\uPDV.UI.Danfe.pas',
  uApi.Config in 'src\uApi.Config.pas',
  uApi.Sessoes in 'src\uApi.Sessoes.pas',
  uApi.Danfe in 'src\uApi.Danfe.pas',
  uApi.Espelho in 'src\uApi.Espelho.pas',
  uApi.Contingencia in 'src\uApi.Contingencia.pas',
  uApi.Rotas in 'src\uApi.Rotas.pas';

{ uPDV.UI.Danfe entra só porque TServicoVendaBalcao a referencia; com ImprimirDANFE = N (forçado em
  TSessaoTerminal) ela nunca é chamada no servidor. }

var
  Limpeza: TThread;

begin
  ReportMemoryLeaksOnShutdown := DebugHook <> 0;
  { Como no PDV (fix/oracle-vendorlib-deploy): oci.dll, Instant Client e fbclient.dll 32-bit ficam na
    pasta do PDV2030Api.exe. O compilar-api.bat copia do bin\ do PDV. }
  PrepararPastaDllsDoExe;
  try
    RegistrarRotas;
  except
    on E: Exception do
    begin
      Writeln('Erro ao iniciar: ', E.Message);
      ExitCode := 1;
      Exit;
    end;
  end;

  { A cada 5 minutos: reenvia ao WinThor o que ficou off-line (um terminal por vez) e descarta
    sessões paradas há mais de 12 h. Os dois na mesma thread, nessa ordem, para uma sessão não ser
    liberada no meio do reenvio. }
  Limpeza := TThread.CreateAnonymousThread(
    procedure
    begin
      while True do
      begin
        Sleep(5 * 60 * 1000);
        try
          ReenviarNotasPendentes;
        except
        end;
        try
          ExpirarSessoes;
        except
        end;
      end;
    end);
  Limpeza.FreeOnTerminate := True;
  Limpeza.Start;

  THorse.Listen(PortaServidor,
    procedure
    begin
      Writeln(Format('PDV2030 API smart POS ouvindo na porta %d. Ctrl+C para sair.', [PortaServidor]));
    end);
end.
