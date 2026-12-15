# Fluxo completo do sistema (PDV V2)

Visão ponta a ponta do `PCINF2030V2`: do boot ao cupom, incluindo caixa, carga Oracle→Firebird, autoserviço e venda assistida.

Detalhes por ramo: [02-autoservico-balcao.md](02-autoservico-balcao.md), [03-venda-assistida.md](03-venda-assistida.md), [04-fechamento-e-pagamento.md](04-fechamento-e-pagamento.md).  
Operação de suporte: `v2/docs/suporte/03-operacao.md`.

## Mapa ponta a ponta

```mermaid
flowchart TD
  boot["Boot<br/>Firebird local + fase2.ini"]
  login["Login<br/>EMPREGADO"]
  caixa["frmCaixa<br/>autoserviço / hub"]

  subgraph ops["Operação de caixa"]
    inicio["F10 Início do Dia"]
    sangria["J Sangria / O Suprimento"]
    susp["T Suspender"]
    fimdia["F11 Fim do Dia"]
  end

  subgraph carga["Importação de Dados"]
    f5["F5 cadastros<br/>Oracle→GDB ou validação local"]
    completa["Sistema: carga completa<br/>+ PCPEDC/PCPEDI → V2_PED*"]
  end

  subgraph auto["Autoserviço / balcão"]
    bip["Bipar / P pesquisar"]
    itens["Grade + F7 confirmados"]
    fecha["Fechamento da Venda"]
    pag["Dinheiro / TEF"]
  end

  subgraph va["Venda assistida"]
    lista["Localizar V2_PEDC"]
    conf["Itens / forma / consumidor"]
    fat["Finalizar<br/>Local ou P_FATURA_AUTOSERVICO_VA"]
    reimp["Reimpressão"]
  end

  cupom["Cupom em homologacao/cupom<br/>+ reports RB em homologacao/reports<br/>+ SQL oracle se assistida"]

  boot --> login --> caixa
  caixa --> inicio --> caixa
  caixa --> sangria --> caixa
  caixa --> susp --> caixa
  caixa --> fimdia --> caixa
  caixa --> f5 --> caixa
  caixa --> completa --> caixa
  caixa --> bip --> itens --> fecha --> pag --> cupom --> caixa
  caixa --> lista --> conf --> fat --> cupom
  caixa --> reimp --> caixa
```

## Sequência operacional típica do dia

1. Abrir o exe → login (matrícula / senha em `EMPREGADO`).
2. **Início do Dia** (F10) com fundo de caixa.
3. Opcional: **F5** ou **carga completa** (sem venda aberta) para atualizar cadastros/pedidos.
4. Vender no balcão (bip → fechar → dinheiro/TEF) e/ou faturar assistida.
5. Sangria / suprimento conforme movimento; **Suspender** (T) se sair do posto.
6. **Fim do Dia** (F11) → comprovante; só vende de novo após novo Início do Dia.

## Pré-condições e travas

| Situação | Onde | Efeito |
|---|---|---|
| Caixa fechado | bip / assistida | "Caixa fechado" / exige Início do Dia (`CONTROLARABERTURACX=S`) |
| Venda aberta no balcão | assistida, reimpressão, F5/carga | "Operação não permitida com uma venda aberta." / mensagem de carga |
| `USAVENDAASSISTIDA <> S` | menu assistida | desabilitada no PARAMETRO |
| Oracle/Carga off | F5 / carga completa | validação local; seed `700001`/`700002` na completa |
| Oracle/Carga on | F5 / carga completa | UPSERT cadastros; completa também traz pedidos TV7/TV8 |
| Pedido `FATURADO=S` | finalizar / carga | não refatura; carga não sobrescreve |
| Sangria / cancelar / fim do dia | autorização | senha de supervisor quando `SENHASANGSUPR=S` |

## Bifurcação das vendas

| Caminho | Tela | Origem da mercadoria | Fechamento |
|---|---|---|---|
| Autoserviço / balcão | a própria `frmCaixa` | bip / pesquisa em `EMBALAGEM`+`PRODUTO` | tela de fechamento → dinheiro ou TEF |
| Venda assistida | `frmVendaAssistida` | `V2_PEDC`/`V2_PEDI` (carga de `PCPEDC`/`PCPEDI` ou seed) | finalizar na própria tela → Local ou Oracle |

Cliente de balcão, cartão, dinheiro e TEF são satélites dos dois caminhos ([04-fechamento-e-pagamento.md](04-fechamento-e-pagamento.md)).

## Dados: quem alimenta o caixa

```mermaid
flowchart LR
  ora["Oracle WinThor<br/>PCPRODUT PCTABPR PCEMBALAGEM<br/>PCCLIENT PCPLPAG PCEMPR<br/>PCPEDC PCPEDI"]
  ini["fase2.ini<br/>Oracle + Carga"]
  svc["TCargaDadosService<br/>F5 / carga completa"]
  gdb["Firebird TSD_DADOS.GDB<br/>PRODUTO EMBALAGEM CLIENTE<br/>PLANOPAGTO EMPREGADO PARAMETRO<br/>V2_PEDC V2_PEDI V2_CAIXA_*"]
  pdv["PDV V2<br/>bip / assistida / caixa"]

  ini --> svc
  ora -->|"Enabled=1"| svc
  svc -->|"UPSERT"| gdb
  gdb --> pdv
```

- **F5:** cadastros (preço/produto/cliente/plano/empregado + EMPRESA de `PCFILIAL`).
- **Carga completa:** o mesmo + pedidos assistidos (`CONDVENDA` 7/8, filial, janela `Carga.DiasPedidos`).
- Logs: `v2/homologacao/carga/`.

## Configuração que muda o fluxo (`fase2.ini`)

| Seção | Impacto no fluxo |
|---|---|
| `[Fase2] Emissor` | Cupom só `.txt`, sequência ACBr (`.ecfseq`) ou ECF real |
| `[Fase2] Tef` | TEF simulado ou gancho SiTef |
| `[Fase2] Faturamento` | Assistida grava Local + SQL previsto, ou tenta procedure Oracle |
| `[Oracle]` | Credenciais; também habilita carga se `[Carga]` herdar |
| `[Carga]` | Liga pipeline Oracle→GDB; `DiasPedidos` na completa |

## O que o V2 cobre hoje vs fora de escopo

**Cobre:** login, caixa (abertura/sangria/suprimento/suspender/fim do dia), importação F5/completa, autoserviço, fechamento dinheiro/TEF, venda assistida + reimpressão, cupom arquivo/sequência ACBr, faturamento Local com fallback SQL Oracle.

**Fora:** menu fiscal completo (LMF/MFD/PAF/Z nativo), NFC-e, painel touch, MyShop/Dotz, DAV/orçamento, clone byte-a-byte de `dmDados2030` / timer 30 min.

## Telas V2 (hub)

| Papel | Unit V2 | Equivalente original |
|---|---|---|
| Login | `uFrmLogin` | `frm00002` |
| Caixa / autoserviço | `uFrmCaixa` | `frm00001` / `Unt00001` |
| Importação | `uFrmImportacaoDados` | `Unt20001` |
| Fechamento balcão | `uFrmFechamento` | `frm00300` |
| Assistida | `uFrmVendaAssistida` | `frmVendaAssistida` |
| Reimpressão | `uFrmReimpressao` | reimpressão VA |
| Autorização | `uFrmAutorizacao` | `frm00900` |
| Mov. caixa | `uFrmMovCaixa` | sangria/suprimento |
| Suspender / fim dia | `uFrmCaixaSuspenso` / `uFrmFimDia` | rotinas de caixa |
