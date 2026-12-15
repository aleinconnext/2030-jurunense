# Fluxo de telas — PDV V2

Proposta de PDV com duas finalidades, desenhada a partir das telas de `docs/Rotina2030_v36-main` (PCINF2030MG v36, Auto Serviço / Venda Assistida) e implementada em `v2/`.

As duas vendas compartilham o mesmo caixa. No balcão o operador bipa o produto; na assistida fatura um pedido já carregado em `V2_PEDC`/`V2_PEDI` (vindo do Oracle `PCPEDC`/`PCPEDI` pela carga, ou seed de homologação). O fechamento próprio é o da venda bipada; a assistida finaliza na própria tela (Local ou `P_FATURA_AUTOSERVICO_VA`).

## Como ler

| Arquivo | O que mostra |
|---|---|
| [01-mapa-geral.md](01-mapa-geral.md) | **Fluxo completo do sistema** (boot → caixa → carga → vendas → cupom) |
| [02-autoservico-balcao.md](02-autoservico-balcao.md) | Bipar, montar a nota e ir ao fechamento |
| [03-venda-assistida.md](03-venda-assistida.md) | Localizar o pedido, conferir e finalizar |
| [04-fechamento-e-pagamento.md](04-fechamento-e-pagamento.md) | Telas usadas pelas duas vendas no pagamento |
| [05-inventario-telas.md](05-inventario-telas.md) | Cada form, a unit e se entra na versão |
| [06-planejamento-v2.md](06-planejamento-v2.md) | Plano fase 1 (operação) → fase 2 (cupom WinThor) |

Implementação: pasta `v2/` (compila). Homologação: `v2/homologacao/`.  
**Suporte (instalação/configuração/operação):** `v2/docs/suporte/README.md`.

## O que o V2 entrega hoje

- login e tela do caixa;
- Início do Dia, sangria, suprimento, suspender e fim do dia;
- Importação de Dados: F5 (cadastros) e carga completa (cadastros + pedidos assistidos), Oracle→Firebird ou validação local;
- autoserviço: bipar, pesquisar produto, cliente, vendedor, cancelar item/venda, produtos confirmados;
- fechamento da venda, dados do consumidor, dinheiro e cartão/TEF;
- venda assistida: localizar pedido, finalizar e reimprimir;
- cupom em arquivo / sequência ACBr; faturamento Local com SQL previsto (e Oracle quando ligado).

## Fora do escopo atual

Menu fiscal completo (LMF, MFD, Ato Cotepe, PAF, redução Z nativa), orçamento, DAV, MyShop, Dotz, Fininvest, carteiras, quitar título, cheque, NFC-e, painel touch da assistida, clone completo de `dmDados2030` / timer automático de carga.

## De onde veio o desenho

Os nomes de tela do legado são os `Caption` dos `.dfm`. As setas do original vêm das aberturas modais no fonte. A implementação V2 reaproveita o contrato operacional dessas telas com units novas em `v2/src/`.
