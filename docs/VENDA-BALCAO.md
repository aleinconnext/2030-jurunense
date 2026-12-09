# Venda de balcão: gravação local e envio ao WinThor

Reprodução do que o 2030 faz ao fechar uma venda (`Tfrm00300.spfecharClick` + `prc_GRAVAONLINE`) e na
validação de notas (`ValidaNFnoOracle`, tecla W). Valores conferidos numa venda real do banco local.

## Fluxo

1. Tela de venda (`uPDV.UI.Principal`): itens em memória; **S** (ou botão Salvar / menu Fechar Venda) abre o fechamento.
   **I** (Cancelar Último Item / menu): como no 2030 (`SpeedButton1Click`), se `PARAMETRO.CANCELARITEM <> 'S'`
   pede senha de supervisor (`frm00900`, motivo `Cancelar item`); o campo de bipagem vira SEQ (3 dígitos),
   `Label3 = Cancelar ITEM`; Enter com o nº do item remove da lista; Esc restaura `Localização do Produto ( P )`.
   Mensagem se SEQ inválido: `Item não Localizado para Exclusão`.
   **U** (Cancelar Venda / menu Transações): como no 2030 (`SpeedButton20Click` → `prc_CANCELAVENDA`):
   se `PARAMETRO.ULTIMOCUPOMTV8 = 'S'` bloqueia com a mensagem de devolução do TV8; se
   `CANCELARVENDA <> 'S'` pede senha (`frm00900`, motivo `Cancelar venda`); limpa a tela sem
   `MessageDlg` de confirmação. Sem venda aberta, o 2030 abre Controle NFC-e (ainda avisado como
   indisponível nesta versão).
2. Fechamento (`uPDV.UI.Fechamento`, frm00300): o operador informa o valor pago e a forma (F1..F10).
   Só dinheiro (D) aceita valor maior que o restante (troco).
3. Pago ≥ total → `TServicoVendaBalcao.Finalizar`:
   - `TRepoVendaLocal.Gravar` (Firebird, uma transação): número em `PARAMETRO.PROXNUMAUX`
     (pula números que já existem em NFSAID), `NFSAID`, `SAIDAI`, `NFBASE` (update/insert/zera alíquota 0,
     como o 2030), `CRECEBER`, `PCDETALHECUPOM` e `PARAMETRO.NUMNOTAULT`.
   - Com o WinThor no ar: `TRepoVendaWinThor.Enviar` (Oracle, uma transação), na ordem do prc_GRAVAONLINE:
     PCCONSUM/PCUSUARI (números), PCPEDI, PCMOV, PCMOVCOMPLE, PCVENDACONSUM, PCPEDC, PCNFSAID,
     custos, PCCLIENT.DTULTCOMP, PCEST (vendas do dia/mês), PCPREST, PCNFBASE; depois marca
     `NFSAID.NUMTRANSVENDA` e `JAVALIDOU='S'` no Firebird.
   - Off-line ou erro no envio: a venda fica só no caixa, com aviso, e vai pelo W.
4. **W** (Valida Notas): para as notas do dia com `JAVALIDOU<>'S'`, confere se já existem em PCNFSAID
   (NUMNOTA + CODFILIAL + CAIXA + DTSAIDA); se existem só marca, senão envia.

## Valores fixos (venda de balcão com NFC-e)

ESPECIE `NF`, CODFISCAL 512, CONDVENDA 1, SERIEECF `X`, NUMSERIEEQUIP `NotaFiscal`, POSICAO `L`,
DOCEMISSAO `CE`, SERIE = caixa fiscal, NUMCUPOM = NUMNOTA, VLCOMISSAO 1%. Tributação por item:
SITTRIBUT 00 → PERICM/CODECF da TRIBUTACAO, CFOP 5102; ST (60) → PERICM 0, CODECF `FF`, CFOP 5405.
PIS 1,65% / COFINS 7,6% sobre (valor − ICMS).

## Rodapé do fechamento (D / F / E)

- **D** desconto (`NFSAID.VLDESCONTO` / `edPERDESC`): pede senha de supervisor (`frm00900`). Rateio
  proporcional nos itens (`SAIDAI.VLDESCRODAPE`), como o `prc_RateioDescontoAcrescimo`.
- **F** frete e **E** despesas adicionais (`VLFRETE` / `VLOUTRAS`): sem senha; rateio em `SAIDAI.VLFRETE`
  e `SAIDAI.VLOUTRAS`. Total a pagar = itens + frete + despesas − desconto.
- **B** dados do consumidor final (CODCLI 1/2/3): tela `frmClienteBALCAO` em memória; gravação local em
  `PCVENDACONSUM` entra com a NFC-e.
- **O** observação (`frmObservacao` → `NFSAID.OBS`, até 40 chars).
- **C** pesquisa de preço (`frm00100`), bloqueada se `PERMITIPESQUISAPRECO = N`.
- **PCMEIOSPAGTO** local: a cada pagamento, UPDATE/INSERT com `TIPODOC = 'Cupom Fiscal'` (o F5 exporta).
  No 2030 original com `TIPOIMP` E/A/M a rotina `GRAVARMEIOSPAGTO` não grava; no PDV Jurunense gravamos
  sempre para o F5 (item 3 do AGENTS.md).
- Políticas completas (PCSIS4161, promocional, desconto a prazo) e `ConfirmaDinheiro` ficam para depois.

## NFC-e (modelo 65 / ACBrNFe)

No fechamento, depois de gravar o Firebird e antes do envio ao WinThor:
1. Se `[NFCe] Habilitado=S` e o A1/CSC/PathSchemas estiverem ok no `PDV2030.ini`,
   `TServicoNFCe.Emitir` monta o XML 65, transmite e devolve chave/protocolo/QR.
2. Com autorização, grava `NFSAID.CHAVENFCE` / `PROTOCOLONFCE` / `QRCODENFCE` / `SITUACAONFCE`.
3. Consumidor informado com **B** grava `PCVENDACONSUM` local (por `NUMNOTA`).
4. Sem certificado (padrão `Habilitado=N`): a venda segue só local + WinThor; a mensagem
   de status aparece no fechamento e em Utilitários → NFC-e → Configurações / F4.

Preencha no `.ini` (nunca versionar): `Certificado`, `SenhaCertificado`, `IdCSC`, `CSC`,
`Ambiente=H`. Schemas padrão: pasta NFe do ACBr em `D:\Delphi\componentes\ACBrLib\...`.

## Ainda não feito / a conferir

- DANFE impresso, contingência off-line completa, cancelamento/inutilização no F4 (lista
  de pendentes já existe; ações SEFAZ faltam).
- TEF SiTef, cheque; vencimentos customizados.
- Baixa de estoque: no teste 09/12/2026 o gravaonline atualizou `PCEST.QTVENDDIA` (CODPROD 28);
  o 2030 não chama PKG_ESTOQUE.
- Programa gravado nas notas: `[WinThor] VersaoRotina` do .ini (padrão `PDV2030-JURUNENSE0.3`,
  máx. 20 em `PCNFSAID.VERSAOROTINA` / 40 em `PCPEDC`).
- `NUMTRANSITEM`: se `DFSEQ_PCMOVCOMPLE` estiver atrás do MAX em PCMOV/PCMOVCOMPLE (restore do
  BDTESTE), o PDV consome NEXTVAL até ficar livre — evita ORA-00001 sem DDL no meio da venda.
- Gatilhos inválidos no BDTESTE (`TR_FUSIONTRAK_*`, `TRG_NOTIFICA_PAINEL_NFE_100`) geram ORA-04098;
  desabilitar no owner TESTE antes do teste (não é bug do PDV).

## Abertura do caixa e Início do Dia (F10)

- **Login** (`uPDV.Repo.Caixa.AbrirSessao`): como o Tfrm00002 do 2030, `UPDATE PARAMETRO SET CODFUNC, DTFIM = NULL,
  DTINICIO = CURRENT_TIMESTAMP` (+ `POSICAO = 'A'` quando `CONTROLARABERTURACX <> 'S'`) e, on-line,
  `UPDATE PCCAIXA SET CODFUNCCX = operador`. TIPOIMP e CODVENDEDOR não são trocados no login.
- **Sair**: não deixa sair com venda iniciada; `PCCAIXA.CODFUNCCX = NULL` e, com controle de abertura, `POSICAO = 'F'`.
- **F10 Início do Dia**: no caixa NFC-e (TIPOIMP `E`) o 2030 não faz leitura X nem abre ECF; só grava
  `DATAHORA_PRIMEIRODOCUMENTO_ECF` em PARAMETRO e em PCFILIAL (quando nula ou de outro dia). Recusa operador com código 0.
- **Suprimento / fundo de troco** é a tecla O (TfrmSuprimento), etapa 7: PCDETALHECUPOM tipo `U` local e,
  no WinThor, PCVALECX + PCESTCR + PCMOVCR (enviados no F5, `uPDV.Repo.Exportacao`).
