# Inventário de telas

Lista o que a primeira versão abre, o que fica como ramo e o que o fonte v36 tem e esta proposta deixa de lado. Unit e caption vêm de `docs/Rotina2030_v36-main`.

## Entram na primeira versão

| Tela | Unit | Caption no DFM | Papel |
|---|---|---|---|
| Caixa / autoserviço | `Unt00001` | Rotina do WinThor | tela principal: bipar, cliente, vendedor, plano, menu da venda assistida |
| Login | `Unt00002` | Login | matrícula e senha na abertura |
| Fechamento | `Unt00300` | Fechamento da Venda | pagamento do autoserviço |
| Localizar produto | `ufrm00100` | Localizar Produto | pesquisa pelo atalho P, título de execução "001 - Localizar Produto" |
| Localizar cliente | `ufrm00101` | Localizar Cliente | pesquisa quando o código digitado não basta |
| Localizar vendedor | `ufrm00103` | Localizar Vendedor | pesquisa de RCA |
| Desambiguar produto | `ufrmSelecionarProduto` | Localizar produto - Pressione ESC para desisitir | mais de um produto para o mesmo código |
| Produtos confirmados | `ufrmItemPedido` | Produtos Confirmados - Pressione ESC ou R para sair | consulta F7 durante a venda |
| Autorização | `ufrm00900` | Autorização | matrícula e senha de supervisor |
| Consumidor final | `ufrmClienteBALCAO` | Dados Cliente Consumidor Final | razão social e CPF/CNPJ |
| Observação | `ufrmObservacao` | Observação | texto no fechamento |
| Dinheiro | `ufrmConfirmaDinheiro` | Confirmar Valor em Dinheiro | confirma o valor recebido |
| Cartões | `ufrm01200` | Selecionar forma de pagto e pressionar Enter - Cartões | cobrança de cartão |
| SiTef | `uFrmCliSiTefInterativo` | SiTef | diálogo do TEF |
| Venda assistida | `fVendaAssistida` | Consulta Pedidos de Venda Assistida | localizar, conferir e finalizar o pedido |
| Itens do pedido | `ufrmItensPedido` | Itens do pedido | botão I |
| Retirada imediata | `ufrmValidarRI` | Validar Produtos de Retirada Imediata | botão V |
| Lotes | `ufrmInserirLotesPedido` | Selecionar Lotes do Pedido | botão T |
| Forma de pagamento do pedido | `ufrmFormaPagtoPedido` | Forma de Pagamento definida no pedido | botão O |
| Reimpressão | `ufrmReimpressaoVendaAssistida` | Reimpressão da Venda Assistida | menu próprio, pedido tipo 7 |
| Importação de Dados | `Unt20001` | Importação de Dados | F5 / Ativar carga completa (no V2: validação local + recarga de PARAMETRO) |

O data module `Unt00000` (`dm00000`) não é tela e entra junto: parâmetros, conexão Firebird local e Oracle.

## Ramos opcionais

Dependem da decisão ainda em aberto. O desenho está em [03-venda-assistida.md](03-venda-assistida.md) e [04-fechamento-e-pagamento.md](04-fechamento-e-pagamento.md).

| Tela | Unit | Caption | Liga quando |
|---|---|---|---|
| Painel touch | `ufrmVendaAssistidaTouch` | frmVendaAssistidaTouch | parâmetro de painel touch = S, ou botão H |
| Mensagem touch | `ufrmMensagemTouch` | Mensagem | avisos do painel touch |
| Controle NFC-e | `ufrmControleNFCE` | Controle NFC-e | emissão e cancelamento por NFC-e (F4) |
| Configuração NFC-e | `uFrmConfiguracaoNFCe` | configuração da NFC-e | acompanha o ramo NFC-e |
| CPF na nota paulista | `ufrmCPFNFP` | Selecione CPF/CNPJ para Nota Fiscal Paulista/Alagoana | parâmetro de nota paulista pelo ECF |

## Ficam de fora

Presentes no fonte v36 e ausentes do fluxo desta proposta.

| Grupo | Telas | Motivo |
|---|---|---|
| Abertura antiga | `ufrm00004` | no binário é a splash de boot. Aqui a abertura é a conexão do `dm00000` e o login |
| Segunda pesquisa de produto | `Unt00102` | a primeira versão usa `ufrm00100` |
| Caixa do dia | Redução Z fiscal nativa / ECF | Início/Sangria/Suprimento/Suspender/Fim do Dia já estão no V2 (reduzidos, sem Z) |
| Menu fiscal | LMF, MFD, Ato Cotepe, PAF, redução Z, Sintegra, DAV, estoque, vendas identificadas | obrigações do PAF-ECF, sem papel nas duas vendas |
| Outras origens de pedido | orçamento, consulta de pedido normal, consulta de pedido TV8 (retirada posterior), quitar título | outro menu, distinto da venda assistida |
| Integrações | MyShop (botão Y na venda assistida), Dotz, Fininvest, cheque, carteiras digitais | fora do balcão e da venda assistida |
| Apoio de instalação | `ufrmsenhaADM` Configuração banco de dados, alteração de `tnsnames.ora` | setup, não é passo de venda |
| Diálogos de componente | forms `ucx*`, `udx*`, `upp*` no `.dpr` | telas de design do DevExpress e do ReportBuilder extraídas do binário |

O botão **M - Inserir / Modificar Itens** permanece visível na venda assistida. No original ele gera arquivo em `C:\LIBPEDIDO` e pode chamar a rotina 4136. Essa rotina externa não entra no executável novo.
