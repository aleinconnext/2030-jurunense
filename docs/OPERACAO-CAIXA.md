# Operação de caixa

Funções do frm00001 do 2030 que mexem no dinheiro do caixa, não na venda. O caixa da Jurunense é NFC-e
(`PARAMETRO.TIPOIMP = 'E'`): os ramos de ECF do 2030 ficam de fora. Este documento descreve o
comportamento observado no 2030 (binário e reconstrução em `2030-eng-reversa`) e como ficou no PDV novo.

## F10 – Início do Dia

Ver o cabeçalho de `src/repositorios/uPDV.Repo.Caixa.pas`: registra a hora do primeiro documento do dia em
`PARAMETRO` (Firebird) e em `PCFILIAL` (Oracle, se no ar). Sem leitura X nem abertura de ECF.

## F11 – Fim do Dia

No 2030 (prc_FimDoDia) o F11 é a Redução Z do ECF com a leitura da memória fiscal, o contador NUMCRZ, a leitura
da Redução Z pelo ACBr e os relatórios do PAF-ECF (MovimentoPorECF, "Tipo Mestre"). No caixa NFC-e nada disso
se aplica. Decisão do projeto (09/12/2026): **igual ao 2030 atual**, as mesmas mensagens e nada é gravado:

1. com venda aberta: "Não permitido com uma venda aberta.";
2. com `PARAMETRO.TIPO = 'OFF'` não faz nada;
3. pergunta Sim/Não: "Atenção: a emissão da Redução Z impossibilitará a execução de vendas através da
   impressora fiscal no dia de hoje.";
4. com Sim: "Redução Z do movimento do dia anterior emitida. Após a emissão da redução Z no ECF clique no
   botão "OK" para continuar.".

## T – Suspender o caixa

Tela: `frm00800` ("Caixa Suspenso") do 2030, convertida para `uPDV.UI.CaixaSuspenso`. O texto rolando
("Por Favor, Aguarde / Dentro de instantes iremos lhe Atender / Obrigado") era um `TSecretPanel` (RxLib) e
virou `TPanel` + `TLabel` rolado por timer.

- O caixa fica bloqueado; não há botão que feche (no 2030 o `FormClose` aborta enquanto não liberar).
- Enter no campo Senha (maiúsculas, mascarado com X): se for a senha do operador logado (`EMPREGADO.SENHA`,
  a mesma regra do login), libera e volta à venda; senão "Senha não Confere" e continua bloqueado.
- Não grava nada. A venda em andamento fica como estava.
- No 2030 a tela também aceita uma segunda senha guardada no frm00001 (campo privado sem nome no binário,
  provavelmente a do usuário de configuração). Não foi reproduzida.

## J – Sangria e O – Suprimento

Telas: `frmSangria` e `frmSuprimento` do 2030, convertidas para `uPDV.UI.Sangria` e `uPDV.UI.Suprimento`
(mesmo layout: banco, valor, botões Imprimir e Cancelar). A lógica comum fica em `uPDV.UI.ValorCaixa` e o
acesso a banco em `uPDV.Repo.Caixa`.

### Antes de abrir a tela (frm00001)

- Operador com código 0: "Não é permitido fazer Sangria/Suprimento com este usuário. Código do Usuário igual a 0."
- No 2030 o usuário de configuração do sistema (login ADM) também é recusado. O PDV novo não tem esse login.
- `PARAMETRO.SENHASANGSUPR = 'S'`: pede a senha de supervisor (`frm00900` / `uPDV.UI.Autorizacao`,
  matrícula + senha do EMPREGADO) antes de abrir, como o `Tfrm00900.SolicitarPermissao` do 2030.

### Na tela

- Bancos: `PCBANCO`, só o `PARAMETRO.CODBANCO` quando ele é diferente de 0, e só os bancos do operador em
  `PCBANCOCAIXA` quando `PARAMETRO.VALIDAR131 = 'S'`. O primeiro da lista já vem selecionado (na loja: 800).
- Valor começa em 0,00; Enter passa para o próximo campo; Esc ou Cancelar fecha sem gravar.
- Além do `PCDETALHECUPOM`, acumula `PCMEIOSPAGTO` local (`CODCOB = 'D'`, `TIPODOC = 'Comprovante Nao Fiscal'`)
  para o F5 exportar ao WinThor.
- Imprimir:
  - sem banco: "Nenhum banco foi selecionado. Verifique a importação ou o banco selecionado nos parametros.";
  - valor menor ou igual a zero: não faz nada (como no 2030);
  - **só na sangria**: o valor não pode passar de `PARAMETRO.VALORMAIORSANGRIA` + dinheiro em caixa do
    operador hoje, senão "Não foi possível efetuar a Sangria. Valor da Sangria maior que o valor em caixa.".
    Dinheiro em caixa (TdmDados2030.ObterValorDinheiroCaixa) = `CRECEBER` em dinheiro (`CODCOB 'D'`) emitido
    ou pago hoje, não cancelado e cujo cupom não foi reprovado (`NFSAID.POSICAO 'P'`)
    + suprimentos de hoje (`PCDETALHECUPOM TIPO 'U'`, quando `INCLUIRVALORSUPRPARASANG <> 'N'`)
    − sangrias de hoje (`PCDETALHECUPOM TIPO 'A'`), tudo do operador logado.
  - grava e fecha a tela.

### Gravação (Firebird)

Uma transação no banco local:

1. **COO** (fuc_BUSCAPROXNUMCOO): lê `PARAMETRO.PROXNUMCOO` e avança o parâmetro. Se o número já existir como
   `NUMNOTA` em `CRECEBER` ou `CRECEBERAUX`, pega o próximo. No 2030 essa checagem está em métodos não
   publicados das classes `TCReceber_FB_BLL`/`TCReceberAux_FB_BLL`; a coluna comparada (`NUMNOTA`) foi
   inferida. Na base da loja `PROXNUMCOO` = último COO de sangria + 1, o que confere com esse uso.
2. **PCDETALHECUPOM** (GRAVARDETALHECUPOM): `CODCOB 'D'`, `TIPO 'A'` (sangria) ou `'U'` (suprimento),
   `VALORPAGO` = valor, `COO`, `CCF`/`GNF` 0, `INDICADORESTORNO 'N'`, `VALORESTORNO` 0, `DATA` = hoje,
   `CODBANCO` = banco escolhido, `NUMCAIXA`/`NUMCAIXAFISCAL` do PARAMETRO, `CODFUNC` do operador,
   `IMPORTADO 'N'`.

Erro em qualquer passo desfaz os dois.

### Envio ao WinThor

A tela não fala com o Oracle. O envio é do F5 (`uPDV.Repo.Exportacao.ExportarSangriaSuprimento`, a rotina
de exportação do Unt00001 do 2030, 0x2D9069E/0x2D8E2D0): cada linha de `PCDETALHECUPOM` com TIPO `A`/`U` e
`IMPORTADO 'N'` passa a `'X'`, vai ao WinThor numa transação e passa a `'S'` depois do commit (se o Oracle
falhar, volta a `'N'` para o próximo F5). No WinThor:

- `PCVALECX`: `NUMVALE = PCVALECX_SEQ.NEXTVAL`, TIPO da linha, CODCOB `D`, histórico
  `SANGRIA|SUPRIMENTO ROTINA PCINF2030 - NUMCAIXA: n - NUMSERIEEQUIP: NotaFiscal - CODOPERADORCX: f - FILIAL.: x - DATA: dd/mm/aaaa`;
- `NUMTRANS = PCCONSUM.PROXNUMTRANS`;
- dois pares `PCESTCR` + `PCMOVCR` (`CODROTINALANC` 2030, `INDICE 'A'`, histórico de 40 caracteres
  `Sangria Oper:f Cx:n Fl:x Dt:dd/mm/aaaa`):

  | Operação | Cobrança D | Contrapartida |
  |---|---|---|
  | Sangria | soma no banco, PCMOVCR TIPO `D` | `SANG`: subtrai, TIPO `C`, conciliado (`DTCONCIL`, `'OK'`) |
  | Suprimento | subtrai, TIPO `C`, conciliado | `SUPR`: soma, TIPO `D` |

  A soma só fica conciliada com `PARAMETRO.CONCILIARAUTOMATICO = 'S'`. `PCMOVCR.VALOR` vai sempre positivo
  e `VLSALDO` é o saldo do PCESTCR depois do lançamento;
- `PCVALECX.NUMTRANS`;
- `PCESTCRCOMPENSACAO`: saldo do banco no mês, ajustado a cada lançamento **conciliado** (o 2030 faz isso
  no fim do helper). Chave `CODBANCO` + `CODMOEDA '00'` + `MES`/`ANO` do `SYSDATE`; se a linha existe,
  `VALORDEBITO`/`VALORCREDITO` são somados e `SALDO = SALDO + débito - crédito`; senão entra um INSERT com
  `SALDO = débito - crédito`, `SALDOINICIAL = 0` e `DATASALDOINICIAL = TRUNC(SYSDATE, 'MM')`. O lançamento
  tipo `A` (PCMOVCR `D`) é débito e o tipo `U` (PCMOVCR `C`) é crédito; o valor vai sempre positivo.

Conferido com os lançamentos reais do 2030 (PCVALECX 141452/141453, NUMTRANS 1200481/1200482).

### Comprovante

No 2030, com NFC-e, sai um relatório gerencial (prc_EmiteRelatorioNFCE 'SANGRIA'/'SUPRIMENTO') com
`VALOR: R$`, `COO`, data/hora, caixa, caixa fiscal e funcionário, e uma 2ª via quando
`PARAMETRO.EMITIR2VIASSANGRIA = 'S'`. No PDV Jurunense o mesmo texto vai para a **impressora padrão do
Windows** (térmica); com `EMITIR2VIASSANGRIA = S` imprime duas vezes.

### Fora por enquanto

- ECF (TIPOIMP diferente de 'E'): `PCDOCEMITIDOS`, comandos de sangria/suprimento na impressora fiscal.
- `prc_GERAARQUIVO` que o 2030 chama depois de gravar sangria/suprimento quando um parâmetro está ligado.
- O relatório fiscal do dia que o frm00001 executa ao fechar a tela.
- O alerta de sangria (frmAlertaSangria, aviso piscante quando o dinheiro passa do limite).
