program PDV2030;

{ PDV 2030 reduzido: venda de balcão/autosserviço + venda assistida.
  Delphi 11 Alexandria (Win32). Veja docs/ARQUITETURA.md. }

uses
  Vcl.Forms,
  System.SysUtils,
  uPDV.Tipos in 'dominio\uPDV.Tipos.pas',
  uPDV.Venda in 'dominio\uPDV.Venda.pas',
  uPDV.Config in 'infra\uPDV.Config.pas',
  uPDV.Infra.VendorLib in 'infra\uPDV.Infra.VendorLib.pas',
  uPDV.Conexoes in 'infra\uPDV.Conexoes.pas',
  uPDV.Repo.Parametros in 'repositorios\uPDV.Repo.Parametros.pas',
  uPDV.Repo.Operador in 'repositorios\uPDV.Repo.Operador.pas',
  uPDV.Repo.Cadastros in 'repositorios\uPDV.Repo.Cadastros.pas',
  uPDV.Repo.VendaAssistida in 'repositorios\uPDV.Repo.VendaAssistida.pas',
  uPDV.Repo.Caixa in 'repositorios\uPDV.Repo.Caixa.pas',
  uPDV.Repo.Produtos in 'repositorios\uPDV.Repo.Produtos.pas',
  uPDV.Repo.VendaLocal in 'repositorios\uPDV.Repo.VendaLocal.pas',
  uPDV.Repo.VendaWinThor in 'repositorios\uPDV.Repo.VendaWinThor.pas',
  uPDV.Repo.Importacao in 'repositorios\uPDV.Repo.Importacao.pas',
  uPDV.Repo.Exportacao in 'repositorios\uPDV.Repo.Exportacao.pas',
  uPDV.Repo.PedidoVA in 'repositorios\uPDV.Repo.PedidoVA.pas',
  uPDV.Servico.Login in 'servicos\uPDV.Servico.Login.pas',
  uPDV.Servico.VendaAssistida in 'servicos\uPDV.Servico.VendaAssistida.pas',
  uPDV.Servico.VendaBalcao in 'servicos\uPDV.Servico.VendaBalcao.pas',
  uPDV.Servico.NFCe in 'servicos\uPDV.Servico.NFCe.pas',
  uPDV.Servico.PaymentHub in 'servicos\uPDV.Servico.PaymentHub.pas',
  uPDV.UI.Tema in 'ui\uPDV.UI.Tema.pas',
  uPDV.UI.PagamentoHub in 'ui\uPDV.UI.PagamentoHub.pas',
  uPDV.UI.Login in 'ui\uPDV.UI.Login.pas' {FrmLogin},
  uPDV.UI.Principal in 'ui\uPDV.UI.Principal.pas' {FrmPrincipal},
  uPDV.UI.VendaAssistida in 'ui\uPDV.UI.VendaAssistida.pas' {FrmVendaAssistida},
  uPDV.UI.Fechamento in 'ui\uPDV.UI.Fechamento.pas' {FrmFechamento},
  uPDV.UI.LocalizarProduto in 'ui\uPDV.UI.LocalizarProduto.pas' {FrmLocalizarProduto},
  uPDV.UI.PesquisaPreco in 'ui\uPDV.UI.PesquisaPreco.pas' {FrmPesquisaPreco},
  uPDV.UI.ProdutosConfirmados in 'ui\uPDV.UI.ProdutosConfirmados.pas' {FrmProdutosConfirmados},
  uPDV.UI.ValorCaixa in 'ui\uPDV.UI.ValorCaixa.pas',
  uPDV.UI.Sangria in 'ui\uPDV.UI.Sangria.pas' {FrmSangria},
  uPDV.UI.Suprimento in 'ui\uPDV.UI.Suprimento.pas' {FrmSuprimento},
  uPDV.UI.CaixaSuspenso in 'ui\uPDV.UI.CaixaSuspenso.pas' {FrmCaixaSuspenso},
  uPDV.UI.Importacao in 'ui\uPDV.UI.Importacao.pas' {FrmImportacao},
  uPDV.UI.ItensPedido in 'ui\uPDV.UI.ItensPedido.pas' {FrmItensPedido},
  uPDV.UI.FormaPagtoPedido in 'ui\uPDV.UI.FormaPagtoPedido.pas' {FrmFormaPagtoPedido},
  uPDV.UI.ClienteBalcao in 'ui\uPDV.UI.ClienteBalcao.pas' {FrmClienteBalcao},
  uPDV.UI.ReimpressaoVA in 'ui\uPDV.UI.ReimpressaoVA.pas' {FrmReimpressaoVA},
  uPDV.UI.ValidarRI in 'ui\uPDV.UI.ValidarRI.pas' {FrmValidarRI},
  uPDV.UI.InserirLotesPedido in 'ui\uPDV.UI.InserirLotesPedido.pas' {FrmInserirLotesPedido},
  uPDV.UI.Autorizacao in 'ui\uPDV.UI.Autorizacao.pas' {FrmAutorizacao},
  uPDV.UI.Observacao in 'ui\uPDV.UI.Observacao.pas' {FrmObservacao},
  uPDV.UI.EscolherCarga in 'ui\uPDV.UI.EscolherCarga.pas' {FrmEscolherCarga},
  uPDV.UI.ConfigNFCe in 'ui\uPDV.UI.ConfigNFCe.pas' {FrmConfigNFCe},
  uPDV.UI.ControleNFCe in 'ui\uPDV.UI.ControleNFCe.pas',
  uPDV.UI.Parametros in 'ui\uPDV.UI.Parametros.pas' {FrmParametros},
  uPDV.UI.SenhaADM in 'ui\uPDV.UI.SenhaADM.pas' {FrmSenhaADM},
  uPDV.UI.Danfe in 'ui\uPDV.UI.Danfe.pas' {FrmDanfe},
  uPDV.UI.RelatorioVendas in 'ui\uPDV.UI.RelatorioVendas.pas' {FrmRelatorioVendas},
  uPDV.UI.ReportsTV8 in 'ui\uPDV.UI.ReportsTV8.pas' {FrmReportsTV8},
  uPDV.UI.ReportsNFCe in 'ui\uPDV.UI.ReportsNFCe.pas' {FrmReportsNFCe};

var
  Config: TPDVConfig;
  Conexoes: TConexoes;
  Contexto: TContextoPDV;
begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'PDV 2030 - Balcão e Venda Assistida';

  try
    Config := TPDVConfig.CarregarPadrao;
  except
    on E: Exception do
    begin
      Application.MessageBox(PChar(E.Message), 'PDV 2030', 0);
      Exit;
    end;
  end;

  Conexoes := TConexoes.Create(Config);
  try
    try
      Conexoes.ConectarLocal;
    except
      on E: Exception do
      begin
        Application.MessageBox(PChar('Não foi possível abrir o banco local:'#13#10 + E.Message),
          'PDV 2030', 0);
        Exit;
      end;
    end;

    if not TFrmLogin.Executar(Config, Conexoes, Contexto) then
      Exit;

    TFrmPrincipal.Criar(Config, Conexoes, Contexto);
    Application.Run;
  finally
    Conexoes.Free;
    Config.Free;
  end;
end.
