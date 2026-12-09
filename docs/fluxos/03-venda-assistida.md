# Venda assistida

A venda assistida não monta o carrinho no caixa. O pedido já está no Oracle. O caixa só localiza, confere e fatura.

Entrada: menu Transações → **Consultar Pedido de Venda Assistida** (`VendaAssistida1Click` em `Unt00001.pas`). Form: `fVendaAssistida.pas`, caption "Consulta Pedidos de Venda Assistida - Pressione ESC ou R para sair".

```mermaid
flowchart TD
    caixa["frm00001<br/>sem venda aberta e Oracle on-line"]
    va["frmVendaAssistida<br/>Consulta Pedidos de Venda Assistida"]
    touch["frmVendaAssistidaTouch<br/>painel touch"]
    itens["ufrmItensPedido<br/>Itens do pedido"]
    ri["frmValidarRI<br/>Validar Retirada Imediata"]
    lote["ufrmInserirLotesPedido<br/>Selecionar Lotes do Pedido"]
    pgto["frmFormaPagtoPedido<br/>Forma de Pagamento definida no pedido"]
    cli["frmClienteBALCAO<br/>Dados do consumidor"]
    fatura["F - Finalizar<br/>P_FATURA_AUTOSERVICO_VA"]
    cupom["Cupom, comprovante TV8<br/>ou recebimento não fiscal"]
    reimp["frmReimpressaoVendaAssistida<br/>pedido tipo 7"]

    caixa -->|menu| va
    va -->|"L - Localizar<br/>se o painel touch estiver desligado"| va
    va -->|"parâmetro painel touch = S"| touch
    va -->|"H - Acionar Painel Touch"| touch
    touch -->|fecha| va
    va -->|"Enter no pedido"| va
    va -->|"I - Visualizar itens"| itens
    va -->|"V - Validar Retirada Imediata"| ri
    va -->|"T - Alterar lote"| lote
    va -->|"O - Forma de pagamento do pedido"| pgto
    va -->|"B - dados do consumidor"| cli
    itens --> va
    ri --> va
    lote --> va
    pgto --> va
    cli --> va
    va --> fatura
    touch -->|"Finalizar no painel"| fatura
    fatura --> cupom
    cupom --> caixa
    caixa -->|"menu Reimpressão da Venda Assistida"| reimp
    reimp --> caixa
```

## Antes de abrir

`VendaAssistida1Click` só mostra a tela quando as quatro condições passam:

1. o caixa está on-line no Oracle;
2. o item de menu está habilitado;
3. não há venda aberta no autoserviço ("Operação não permitida com uma venda aberta.");
4. o timer de importação de arquivos é desligado enquanto o modal está aberto.

ESC ou R fecham a consulta e devolvem ao caixa.

## Localizar e escolher o pedido

O operador informa número, período ou cliente e usa **L - Localizar**. A busca lê `PCPEDC` (cliente, condição de venda, posição, região) e os itens em `PCPEDI`.

Se o parâmetro "Utiliza painel Touch Screen venda assistida?" está em `S`, o botão Localizar recusa o teclado e pede o painel. Esse painel é `frmVendaAssistidaTouch`: teclado numérico, pesquisa do pedido, valor e finalizar. Ele só entra na primeira versão se o ramo touch for confirmado. O botão **H - Acionar Painel Touch** abre o mesmo form quando o parâmetro permite.

Enter na grade inicia a venda daquele pedido. O binário recusa a seleção quando o caixa está fechado, quando o usuário não pode vender ou quando a mensagem de status não permite. O pedido é travado com `FOR UPDATE NOWAIT`. Se outra estação já o abriu, a revalidação avisa e interrompe o faturamento.

## Conferência, ainda dentro da consulta

| Botão | Tela | Para que serve |
|---|---|---|
| I - Visualizar itens | `ufrmItensPedido` | lista filial, tipo de entrega, produto, preço, quantidade e data de entrega |
| V - Validar Retirada Imediata | `frmValidarRI` | bipa código e quantidade dos itens de retirada imediata. Exige a venda já iniciada |
| T - Alterar lote | `ufrmInserirLotesPedido` | escolhe lote, validade e fabricante. Exige a venda já iniciada |
| O - Forma de pagamento do pedido | `frmFormaPagtoPedido` | mostra a cobrança gravada no pedido. Exige um pedido selecionado |
| M - Inserir / Modificar Itens | continua na consulta | o original gera `C:\LIBPEDIDO\PCMODIFICAR.` e pode chamar a rotina 4136. O botão fica no fluxo; a edição do item nessa rotina externa fica fora desta versão |
| B | `frmClienteBALCAO` | dados do consumidor final. O corpo reconstruído hoje só mostra o aviso: a alteração vale para os códigos de cliente 1, 2 e 3 |
| U - Cancelar Venda | a própria consulta | desfaz a venda assistida em andamento |
| Y - Finalizar pedido MyShop | — | visível no DFM original. Fica de fora desta versão |

**Liberar Pedido Para Modificar** (menu de contexto) só funciona antes do pagamento. Com a venda já iniciada ou já em pagamento, o binário bloqueia.

## Finalizar

**F - Finalizar Venda** está na própria `frmVendaAssistida`. Há campos de valor pago e troco nessa tela. F11 e a tecla P alimentam o valor; se a venda não foi iniciada, o pagamento é recusado.

O finalizar exige Oracle conectado. Em seguida chama `prc_faturaTV8`, que executa a procedure `P_FATURA_AUTOSERVICO_VA` (cupom, número do pedido TV7, emissão fiscal). A procedure permanece no banco. O caixa só a executa e trata o retorno:

- erro da procedure aborta o faturamento (`prc_RetonareAbortarProblemaFaturamentoTV8`);
- pedido de ordem de serviço (TV7) pode seguir por recebimento não fiscal, quando a impressora responde;
- o comprovante do TV8 sai pelo relatório `ppRelatorioTV8` (ReportBuilder), já na tela;
- cartão TEF, quando a cobrança do pedido é TEF, usa o diálogo SiTef descrito em [04-fechamento-e-pagamento.md](04-fechamento-e-pagamento.md).

O painel touch tem o próprio botão Finalizar e cai no mesmo faturamento.

## Reimpressão

É outro item de menu, **Reimpressão da Venda Assistida**, e não um botão de dentro da consulta. Exige caixa on-line, sem venda aberta, cupom fiscal (recusa quando o tipo de impressão é `N`) e a confirmação "Reimpressão Venda Assistida". Abre `frmReimpressaoVendaAssistida`: o operador informa o número do pedido tipo 7. ESC sai.
