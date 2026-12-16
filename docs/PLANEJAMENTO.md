# Planejamento — PDV 2030 Jurunense

Roadmap etapa por etapa até o piloto em caixa de homologação. Atualizar este arquivo a cada fase
concluída (e o resumo em `AGENTS.md` §6–§7).

**Meta final:** um dia de piloto num caixa de homologação comparando com o WinThor, com venda de
balcão (NFC-e 65) e venda assistida (TV7→TV8) estáveis.

**Referência de telas e métodos:** sempre `docs/Rotina2030_v36-main` (complemento em
`2030-eng-reversa\fontes` / `.asm.txt` só se o corpo no v36 for stub).

**Regras de avanço:** cada etapa = código (se houver) + compilação limpa + commit/PR; escrita em
Firebird/Oracle e execução do `.exe` só com autorização explícita; NFC-e e TEF não avançam sem os
artefatos bloqueantes.

---

## Como estamos agora (09/12/2026)

| Área | Situação |
|------|----------|
| Login, venda balcão, fechamento (dinheiro + F1–F10), D/F/E, supervisor, B/O/C, PCMEIOSPAGTO | Código pronto; **não testado de verdade** |
| F10/F11, sangria/suprimento, caixa suspenso, F5 (carga + exportação), W | Código pronto; **não testado de verdade** |
| Venda assistida (L/F/U/I/O/B/C + V validar RI + T lotes + reimpressão conferência) | Código pronto; **não testado de verdade** |
| NFC-e / TEF | Bloqueados (certificado+CSC / ambiente SiTef) |
| PRs | #2/#3/#4 mergeados na `main` (15/12/2026). Reteste F5 filial + VA RI OK via `TesteHomologF5VA`; compensação sem linha no mês (sem sangria); lote=0 nos pendentes; Hub espelho retornou False (conferir 535) |

---

## Fases

### Fase 0 — Fechar o que já está na mesa (código)

| # | Item | Critério de pronto | Depende de |
|---|------|--------------------|------------|
| 0.1 | Merge do PR 3 (fechamento completo parcial + PCMEIOSPAGTO + regra v36) | PR revisado e na `main` | Você |
| 0.2 | (Opcional) restos do fechamento sem NFC-e/TEF: políticas PCSIS4161 se houver parâmetros locais; senha na reimpressão VA | Compila limpo; mensagens iguais ao v36 | 0.1 |

**Não bloqueia** a Fase 1. Pode rodar em paralelo com o teste se preferir.

---

### Fase 1 — Primeiro teste real em homologação ⚠️ precisa autorização

**Objetivo:** provar que a venda em dinheiro e o envio ao WinThor batem com o 2030, sem NFC-e ainda.

**Antes:**
1. Autorização explícita sua (escrita no Firebird/Oracle + rodar `PDV2030.exe`).
2. Cópia de segurança: `database/TSD_DADOS.GDB` → `TSD_DADOS.GDB.bak-<data>`.
3. Decidir PCDETALHECUPOM antigo (~7.886 linhas): recomendado exportar **só do dia** no F5.
4. Oracle = **BDTESTE** / owner **TESTE**.

**Roteiro:**

| Passo | Ação | Conferir | Resultado (09/12/2026) |
|-------|------|----------|------------------------|
| 1.1 | Login operador real | PARAMETRO.CODFUNC/DTINICIO; PCCAIXA.CODFUNCCX | OK — usuário 50, caixa 802, POSICAO A, DTINICIO 12:22 |
| 1.2 | F10 Início do Dia | DATAHORA_PRIMEIRODOCUMENTO_ECF (PARAMETRO + PCFILIAL) | OK — `09/12/2026 12:23:00` em PARAMETRO |
| 1.3 | Venda balcão → S → dinheiro | Firebird: NFSAID, SAIDAI, NFBASE, CRECEBER, PCMEIOSPAGTO | OK — nota **128557**, R$ 39,90 (AGUARRAS), CODCOB D, PCMEIOSPAGTO `Cupom Fiscal` |
| 1.4 | Com WinThor no ar | Oracle + JAVALIDOU | OK após W — NUMTRANSVENDA **28340963**, NUMPED 1036773; PCPEDC/I, PCMOV, PCPREST, PCNFBASE, PCNFSAID |
| 1.5 | Off-line → venda → W | Reenvio | OK — nota **128558** off-line (JAVALIDOU null) → W → NUMTRANSVENDA **28340964**, PCNFSAID/PCMOV/PCPREST |
| 1.6 | J/O → F5 | PCVALECX / meios | OK parcial — sangria R$ 10 + suprimento R$ 5 → PCVALECX **141455** (A) / **141456** (U); F5 carga ainda rodando (Cobrança) |
| 1.7 | Ctrl+E VA: L → F | TV8 / procedure | Pendente (UI bloqueada pelo F5 longo) |
| 1.8 | Estoque | PCEST.QTESTGER / QTVENDDIA | OK — CODPROD 28: QTVENDDIA=1; baixa via UPDATE do gravaonline (sem PKG_ESTOQUE) |

**Saída da fase:** checklist preenchido + bugs priorizados. Sem isso, NFC-e/TEF e piloto são prematuros.

### Achados do teste 09/12/2026 (priorizados)

1. **Bug código (corrigido):** `PCNFSAID.VERSAOROTINA` VARCHAR2(20) — padrão antigo com 21 chars → ORA-12899. Padrão `PDV2030-JURUNENSE0.3` + `Copy(..., 1, 20)` no INSERT.
2. **Bug código (corrigido):** `DFSEQ_PCMOVCOMPLE` atrás do MAX → ORA-00001 em PCMOV_UK/PCMOVCOMPLE_PK. `ProximoNumTransItem` agora avança NEXTVAL até ficar acima do MAX (sem ALTER SEQUENCE).
3. **Bug código (corrigido):** `PCVALECX_SEQ` atrás do MAX(NUMVALE) → ORA-00001 em `PCVALECX_PK` no F5. `ProximoNumVale` no export alinhado ao mesmo padrão (sem DDL).
4. **Ambiente BDTESTE (não é código):** gatilhos inválidos `TR_FUSIONTRAK_*`, `TRG_NOTIFICA_PAINEL_NFE_100` → ORA-04098. Desabilitados no TESTE; ver `docs/VENDA-BALCAO.md`.
5. **Comportamento OK:** venda local off-line + **W** reenvio; sangria/suprimento → PCVALECX no WinThor.
6. **Observação:** após export OK, `PCDETALHECUPOM.IMPORTADO` às vezes permanece `N` enquanto o F5/carga segura o Firebird — conferir após a carga; próximo F5 não deve reenviar se já existir NUMVALE (risco de duplicar se a flag não virar `S`).

---

### Fase 2 — Correções do teste + F5 que falta

| # | Item | Critério de pronto | Bloqueio |
|---|------|--------------------|----------|
| 2.1 | Corrigir bugs encontrados na Fase 1 (um PR por tema) | Compila limpo; reteste do fluxo quebrado | ~~Fase 1~~ VERSAOROTINA + NUMTRANSITEM feitos |
| 2.2 | F5 restante: PCFILIAL→PARAMETRO, PCCest, DOTZ/POS, PCLIMCREDCOB, PCESTCRCOMPENSACAO | ✅ CEST/DOTZ/LimCred/POS + Hub + espelho PCFILIAL→PARAMETRO (sem senhas) + PCESTCRCOMPENSACAO na exportação; falta conferir no 1º teste em homologação | — |
| 2.3 | Venda assistida: V validar RI, M modificar, T lote (só o que o v36 exige no fluxo Jurunense) | ✅ Enter na grade inicia a venda (vbRI_Validos / vbLotes_Validos); V abre o `frmValidarRI` (conferência por bipagem + liberação com senha de supervisor); T abre o `frmInserirLotesPedido` (PCLOTE, `PCPEDI.NUMLOTE`); Finalizar recusa com as mensagens do 2030 enquanto faltar RI ou lote; M e "Liberar para modificar" ficam no lugar e avisam (rotina 4136 do WinThor não é chamada). Falta testar em homologação | — |

H touch / Y MyShop: só se a loja usar; senão permanecem desabilitados.

---

### Fase 3 — NFC-e (modelo 65) — estrutura pronta; emissão espera A1+CSC

**Insumos seus:** certificado A1 de homologação SEFAZ-PA + CSC + ambiente (homologação).
Código: `uPDV.Servico.NFCe` + `[NFCe]` no `.ini` + telas Config/Controle; com `Habilitado=N` a venda segue sem SEFAZ.

| # | Item | Critério de pronto |
|---|------|--------------------|
| 3.1 | Config ACBrNFe: A1+CSC da rotina 535 (PCFILIAL→PARAMETRO); .ini só PathSchemas/SSL | ✅ emissão usa certificado da 535 (não mais insumo A1+CSC no .ini) |
| 3.2 | Emissão no fechamento + DANFE + contingência | ✅ emissão/gravação CHAVE; DANFE bobina ligado (`ImprimirDANFE=S`); contingência parcial |
| 3.3 | PCVENDACONSUM local; F4 Controle NFC-e; cancelamento | ✅ consumidor + F4 (listas, cancelar/inutilizar ACBr, estorno PIX) |
| 3.4 | Impressão comprovantes (sangria/suprimento/reimpressão VA) | ✅ J/O na impressora Windows; VA TV8 + senha supervisor |

---

### Fase 3b — PIX Payment Hub (rotina 535) — conforme BIN 39

**Referência:** `docs/PIX-PAYMENT-HUB.md` + `PCINF2030MG.BIN` 39.00.00.048.
A rotina **535** parametriza filial/certificado/Hub — **não** impressora fiscal. PIX = carteira digital (`CARTEIRADIGITAL=S`), não SiTef.

**Insumos:** `UTILIZAPAYMENTHUB=S` e credenciais Hub na 535 (BDTESTE); rede até `HUBBASEURL`.

| # | Item | Critério de pronto |
|---|------|--------------------|
| 3b.1 | Carga Hub em `PARAMETRO` / contexto (login + F5 Oracle→local) | Flag e URL visíveis em Parâmetros (sem senha) |
| 3b.2 | Cliente `uPDV.Servico.PaymentHub` (token, link, status, refund) | Mensagens alinhadas ao BIN |
| 3b.3 | Fechamento: CODCOB digital → modal QR + polling | Dinheiro intacto; PIX só após APPROVED |
| 3b.4 | `NSUPAGDIGITAL` / `NUMTRANSPAGDIGITAL` local + PCPREST | Após gravaonline/W no Oracle |
| 3b.5 | `VINCULAPAGTONFE` no XML NFC-e | Tag 99 + NSU quando flag S |
| 3b.6 | Estorno Hub no cancelamento | Sem título órfão |

---

### Fase 4 — TEF SiTef 🔒 bloqueado até ambiente

**Insumos seus:** IP SiTef de testes, empresa, terminal, pinpad. Cartão/TEF — separado do PIX Hub.

| # | Item | Critério de pronto |
|---|------|--------------------|
| 4.1 | F9 no fechamento + `uFrmCliSiTefInterativo` / meios de pagamento | Autorização + CRECEBER/PCMEIOSPAGTO |
| 4.2 | Cancelamento TEF + administrativo | Fluxo do v36 |

---

### Fase 5 — Piloto e endurecimento

| # | Item | Critério de pronto |
|---|------|--------------------|
| 5.1 | Troca de grades por RxLib (TRxDBGrid), se instalada no Delphi 11 | Todas as telas com grade |
| 5.2 | Um dia de piloto em caixa de homologação vs WinThor | Relatório de divergências |
| 5.3 | Validação jurídica TOTVS (não bloqueia piloto técnico) | Pendência registrada |

---

## Ordem recomendada (resumo)

```
0. Merge PR 3
      ↓
1. Teste real homologação (com sua autorização)
      ↓
2. Bugs do teste + F5 restante + VA essencial
      ↓
3. NFC-e (quando A1 + CSC)
      ↓
3b. PIX Payment Hub / 535 (BIN 39)  ← em implementação
      ↓
4. TEF SiTef (quando ambiente de testes)
      ↓
5. RxLib (opcional) → piloto 1 dia → (TOTVS em paralelo)
```

---

## Decisões abertas (impedem ou alteram etapas)

| Decisão | Impacto | Status |
|---------|---------|--------|
| Exportar só PCDETALHECUPOM do dia no F5? | Evita duplicar sangrias no BDTESTE | Aguardando você |
| Autorização do 1º teste (escrita + .exe) | Libera Fase 1 | Concedida 09/12/2026 |
| ~22,7 mil produtos sem região/tributação: mostrar com aviso? | UX da bipagem | Aguardando você |
| NUMPEDECF na VA / commit antes da procedure | Ajuste fino Fase 1.7 | Confirmar no 1º teste |
| Certificado A1 + CSC homologação PA | Libera Fase 3 | Você fornece |
| Credenciais Payment Hub na 535 (filial de teste) | Libera teste da Fase 3b | Conferir BDTESTE / 535 |
| Ambiente SiTef de testes | Libera Fase 4 | Você fornece |

---

## Fora de escopo (permanecem no lugar, desabilitados)

Cheque (Q/H), orçamento (Ctrl+O), pedido normal (Ctrl+F12), Menu Fiscal / PAF-ECF, Leitura X e demais ECF.

---

## Histórico de atualização

| Data | O quê |
|------|--------|
| 15/12/2026 | PRs #3 e #4 na `main`. Reteste: espelho filial OK; SQL RI sem PCPEDI.EMBALAGEM; 3 pedidos com RI; CONSUMIDORFINAL como INTEGER. |
| 09/12/2026 | Plano criado. Fases 0–5. Próximo foco: Fase 1 (teste) após autorização; PR 3 em aberto. |
| 09/12/2026 | Fase 1 parcial: 1.1–1.4 e 1.8 OK (nota 128557 → WinThor 28340963). Pendente 1.5–1.7. Fix VERSAOROTINA. |
| 10/12/2026 | Fase 3b PIX Hub/535: doc `PIX-PAYMENT-HUB.md`; 535 = filial/Hub (não impressora); PIX antes do TEF no roadmap. |
