# Planejamento da v2

Duas fases. A primeira entrega um executável em `v2` para homologar o fluxo de autoserviço e de venda assistida contra o Firebird local. A segunda troca a simulação pelo cupom fiscal que o WinThor emite de verdade.

A v2 não recompila `docs/Rotina2030_v36-main`. Aquela árvore guarda os formulários, o SQL e os endereços do binário. Os métodos que incluem item, cobram e chamam `P_FATURA_AUTOSERVICO_VA` não compilam. O projeto novo reescreve só esses métodos e reaproveita o desenho das telas de `docs/fluxos`.

## Estado de partida

- Fluxo de telas fechado em `docs/fluxos` (mapa, autoserviço, venda assistida, pagamento, inventário).
- Banco local pronto: `database/TSD_DADOS.GDB`, Firebird 2.5, conexão já descrita em `fontes/uConexaoBanco.pas`.
- Delphi 11 nesta máquina, com VCL, FireDAC, RxLib, ACBr ECF, ReportBuilder e Componentes PC.
- Fora da primeira leva: menu fiscal, sangria, suprimento, início e fim do dia, MyShop, NFC-e e painel touch. O caixa, para homologar, nasce aberto.

## Meta

| Fase | O que se homologa | O que o cupom faz |
|---|---|---|
| 1 — operação | Login, bipar, cancelar, fechar em dinheiro com troco, consultar e finalizar a venda assistida | Texto de cupom gravado em arquivo, com os mesmos campos que o ECF receberia |
| 2 — cupom WinThor | A mesma venda, lado a lado com o `PCINF2030` original | ECF via ACBr e, na venda assistida, a procedure `P_FATURA_AUTOSERVICO_VA` no Oracle |

Cada fase só começa depois que a anterior tem um roteiro de homologação assinado. A fase 2 não reabre tela: ela troca três implementações por trás das mesmas interfaces.

## Contratos que separam as fases

A fase 1 programa contra três interfaces. A fase 2 substitui o corpo, sem mudar o caixa.

| Interface | Fase 1 | Fase 2 |
|---|---|---|
| `IEmissorCupom` | grava `v2/homologacao/cupom/<numero>.txt` | ACBr ECF, na ordem do `UntPCSistemasECF` (abre, item, pagamento, fecha) |
| `ITef` | diálogo SiTef e retorno aprovado fixo | SiTef real, com NSU e autorização |
| `IFaturamentoPedido` | grava o pedido como faturado no Firebird local e devolve um número de cupom simulado | executa `P_FATURA_AUTOSERVICO_VA` no Oracle e usa o número de cupom que a procedure devolver |

## Fase 1 — operação homologável

Projeto `v2/PCINF2030V2.dproj`, compilado com o `dcc32` do Delphi 11. Cada passo termina com o executável abrindo e o roteiro daquele passo passando.

### 1. Esqueleto e banco

Criar o `.dpr` com `dm00000` enxuto e a unit de conexão copiada de `fontes/uConexaoBanco.pas`, apontando para `database/TSD_DADOS.GDB`.

Ler no banco as tabelas que o caixa usa (`PARAMETRO`, `EMPREGADO`, produto, cliente, `PLANOPAGTO`, `NFSAID` e itens, `PCPEDC` / `PCPEDI` se estiverem na cópia local). Registrar no `v2/homologacao/dicionario.md` o nome real de cada tabela e a chave do código de barras. Se o pedido da venda assistida só existir no Oracle, a fase 1 usa uma carga pequena dessas tabelas no Firebird, marcada como carga de homologação.

Pronto quando o executável conecta, lê `PARAMETRO` (filial e caixa) e fecha sem erro.

### 2. Login e caixa

Telas: `frm00002` (matrícula e senha em `EMPREGADO`) e `frm00001` (cliente, vendedor, plano, `edCODBARRA`, grade de itens).

Menu só com o que está em `docs/fluxos/05-inventario-telas.md`: iniciar venda, cancelar item, cancelar venda, fechar venda, pesquisa de produto, vendedor e cliente, produtos confirmados, venda assistida e reimpressão.

Pronto quando um usuário do banco entra e a tela do caixa abre com filial, caixa e operador visíveis.

### 3. Autoserviço até o fechamento

Enter no código de barras localiza o produto, pede quantidade e grava o item na nota local. P abre a pesquisa. Mais de um produto para o mesmo código abre a seleção. F7 lista os itens. Cancelar último item e cancelar venda estornam a nota aberta.

Fechar Venda aplica as travas já levantadas em `docs/fluxos/02-autoservico-balcao.md`: nota sem item, cliente vazio, plano inexistente no caixa, vendedor obrigatório ausente. Se passar, abre `frm00300`.

Pronto quando uma venda de dois itens chega ao fechamento com subtotal igual à soma de quantidade × preço, e o cancelamento zera a nota.

### 4. Pagamento em dinheiro e cupom simulado

Em `frm00300`: desconto, despesas, valor a pagar, valor pago, troco, observação e dados do consumidor (`frmClienteBALCAO`, códigos 1, 2 e 3). Dinheiro abre `ufrmConfirmaDinheiro`. Cartão abre `frm01200` e o SiTef simulado.

Ao confirmar, `IEmissorCupom` grava um arquivo com cabeçalho (filial, caixa, operador, número), linhas de item (código, descrição, quantidade, preço, total), pagamento e troco. A nota local fica fechada. A tela volta ao caixa para o próximo bip.

Pronto quando o arquivo do cupom bate, linha a linha, com a nota gravada, e o troco é valor pago menos valor a pagar.

### 5. Venda assistida

Menu abre `frmVendaAssistida` só sem venda de balcão aberta. Localizar lista pedidos por número, período e cliente. Enter trava o pedido nesta estação. Itens, retirada imediata, lote e forma de pagamento do pedido abrem as telas do fluxo. Finalizar exige Oracle simulado: `IFaturamentoPedido` marca o pedido, devolve número de cupom e gera o mesmo arquivo de cupom da fase 1, mais o comprovante com número do pedido, cliente, vendedor e total. Reimpressão relê esse arquivo pelo número do pedido tipo 7.

O botão de modificar itens fica visível e avisa que a rotina 4136 não entra nesta versão. MyShop fica de fora.

Pronto quando um pedido localizado é faturado uma vez, a segunda tentativa avisa que já foi faturado, e a reimpressão reabre o mesmo cupom.

### 6. Roteiro de homologação da fase 1

Arquivo `v2/homologacao/roteiro-operacao.md`, executado por uma pessoa no caixa, sem impressora e sem pinpad. Casos mínimos:

1. login inválido recusado, login válido entra;
2. produto inexistente não entra na nota;
3. dois itens, desconto e dinheiro maior que o total, troco certo, cupom em arquivo;
4. cancelar o último item e cancelar a venda;
5. fechar sem item é recusado;
6. venda assistida com venda de balcão aberta é recusada;
7. pedido localizado, conferido, faturado e reimpresso;
8. cartão passa pelo SiTef simulado e o cupom marca a cobrança como TEF simulado.

A fase 1 termina quando esses oito casos passam no executável compilado.

## Fase 2 — cupom fiscal do WinThor

Começa com o roteiro da fase 1 verde. O trabalho é fazer o arquivo simulado e o cupom do equipamento contarem a mesma venda, e a venda assistida usar a procedure que o binário já chama.

### 1. Congelar o contrato do cupom

Pegar três vendas da fase 1 (dinheiro, cartão simulado, pedido assistido) e transformar o arquivo `.txt` num roteiro esperado: sequência abre cupom, um comando por item, pagamento, fechamento, número do cupom. Esse roteiro é a referência. A tela não muda.

### 2. Recuperar a sequência real no binário

No `PCINF2030` original, com o Ghidra já usado neste projeto, levantar só o trecho fiscal:

- autoserviço: do fim de `SpeedButton19Click` (`Unt00001`, por volta de `0x2D3E944`) até os comandos de item e fechamento;
- venda assistida: `prc_faturaTV8` (`0x2b4b49c`), os argumentos de `P_FATURA_AUTOSERVICO_VA` e o que ela devolve (número do cupom, pedido TV7, erro);
- ECF: quais funções de `UntPCSistemasECF.pas` a venda chama, na ordem, para o `TIPOIMP` deste caixa.

Gravar isso em `v2/homologacao/sequencia-cupom.md`. Sem essa sequência a fase 2 não liga o ACBr.

### 3. Ligar o ECF

`IEmissorCupom` passa a chamar o ACBr ECF com a mesma ordem do passo anterior. O arquivo `.txt` continua sendo gravado, agora como espelho do que foi enviado à impressora. Homologação numa impressora de desenvolvimento, ou no emulador que o ACBr expuser, com o caixa em tipo cupom (não NFC-e).

Comparar, na mesma venda: total do arquivo, total impresso, número do cupom gravado em `NFSAID`. Os três iguais fecham o autoserviço fiscal.

### 4. Ligar a procedure da venda assistida

`IFaturamentoPedido` executa `P_FATURA_AUTOSERVICO_VA` no Oracle do WinThor, com os argumentos levantados no passo 2. O número de cupom da procedure substitui o número simulado. Erro da procedure aborta o faturamento e não emite cupom, como o binário faz em `prc_RetonareAbortarProblemaFaturamentoTV8`.

TEF real entra aqui, no lugar do retorno fixo, só para a cobrança marcada como TEF no pedido ou no `frm01200`. NSU e autorização gravados na mesma estrutura que `Unt00001` já usa em `qryCRECEBER`.

### 5. Homologação lado a lado

Mesma base, mesma filial, mesmo caixa. Para cada caso do roteiro da fase 1:

1. operar no `PCINF2030` original;
2. operar na v2;
3. conferir número e total do cupom, itens, pagamento, troco e, na venda assistida, o pedido faturado uma única vez.

A fase 2 termina quando os oito casos produzem cupom fiscal equivalente ao original. Diferença de layout de rodapé que não altere total, item ou número fica registrada, sem segurar a homologação.

## Fora deste plano

NFC-e e o painel touch continuam ramos opcionais. Entram num plano próprio depois do cupom ECF, porque a NFC-e ainda depende de `pcnNFe` no Delphi 11 e o touch depende do parâmetro de painel. Início do dia, sangria e redução Z entram quando o cupom desta fase estiver equivalente ao original: sem caixa aberto de verdade o ECF da fase 2 não tem movimento para fechar.

## Ordem de execução

1. Esqueleto e dicionário do banco. **OK**
2. Login e caixa. **OK**
3. Autoserviço até o fechamento. **OK**
4. Dinheiro, troco e cupom em arquivo. **OK**
5. Venda assistida e reimpressão. **OK**
6. Roteiro dos oito casos. **OK**
7. Sequência fiscal no binário. **OK** (`v2/homologacao/sequencia-cupom.md` + `[ECF_SEQ]`)
8. ECF real e procedure Oracle. **Parcial**: sequência e SQL previstos ligados; ECF físico / Oracle de produção dependem de porta e rede (`fase2.ini`).
