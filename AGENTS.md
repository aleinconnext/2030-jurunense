# AGENTS.md — memória do projeto PDV 2030 Jurunense

Este arquivo é a memória completa do projeto para assistentes de código (Cursor, Claude, etc.).
Leia inteiro antes de mexer em qualquer coisa. Idioma do projeto, do código, dos commits e das respostas: **português**.

> **Retomando o trabalho?** Leia primeiro `docs/CONTINUIDADE.md`: estado de cada PR, smart POS, como testar
> e pendências em aberto (atualizado em 18/12/2026). Ele é mais recente que as seções 6 e 7 abaixo.

---

## 1. O que é o projeto

Reescrita reduzida, em **Delphi 11.3 Alexandria (Architect)**, da rotina **2030 do WinThor (TOTVS/PC Sistemas)** —
o PDV/frente de caixa — para a **Jurunense** (lojas em Belém/PA). Só dois fluxos:

1. **Venda de balcão / autosserviço** (caixa): bipar → fechar → pagar → cupom **NFC-e modelo 65**.
2. **Venda assistida**: localizar pedido TV7 feito no WinThor → conferir itens/forma/consumidor → finalizar
   pela procedure Oracle `P_FATURA_AUTOSERVICO_VA` (gera o TV8). A NF-e 55 continua sendo emitida pela
   rotina 1452 do WinThor; o PDV não emite NF-e.

Decisões fixas do usuário (Alessandro):
- UF **PA**. NFC-e 65 no caixa. Caixa **vende off-line** (banco Firebird local) e envia ao WinThor quando on-line.
- TEF: **SiTef**. Componentes fiscais: **ACBr**. Acesso a dados: **FireDAC** (Firebird 2.5 local + Oracle WinThor).
- Nome do programa gravado nas notas: `[WinThor] VersaoRotina` do .ini (padrão `PDV2030-JURUNENSE0.3`, máx. 20 chars = `PCNFSAID.VERSAOROTINA`).
- **Sempre usar `docs/Rotina2030_v36-main` como referência** de telas e métodos (DFM, PAS, SQL, mensagens, teclas).

Repositório: `aleinconnext/2030-jurunense`. PRs 1–8, 10 e 11 mergeados na `main` (18/12/2026); o PR 9
(smart POS) está coberto pelo PR 11 e deve ser fechado sem merge. Situação de cada PR: `docs/CONTINUIDADE.md`.

---

## 2. Regras obrigatórias

### 2.1 Telas (regra "crucial" do usuário)
- **Toda tela nova reproduz a tela equivalente do 2030 original**: mesmos componentes (ou o equivalente VCL
  padrão mais próximo), mesmas posições `Left/Top`, tamanhos, `Anchors/Align`, ordem de tabulação, fontes,
  legendas, **teclas de atalho** e menu do botão direito. O operador não pode estranhar.
- Identidade **Jurunense**: fundo `clHotLight` → azul `#0E32C8` (`JURU_AZUL`), navy `#131D52`, vermelho `#FE3B1F`,
  logos Jurunense no lugar dos do fornecedor. Fonte Arial mantida. Cores em `src/ui/uPDV.UI.Tema.pas`.
- **Nunca desenhe tela do zero.** Gere o `.dfm` com `tools/conversor-dfm/converter.py` a partir do DFM original
  (ver seção 5). Ajuste manual em `.dfm` deve ir para o conversor (função `aj_<tela>`), senão se perde.
- Funções do 2030 que ainda não existem ficam **no lugar, desabilitadas** (ou avisam "Função do 2030 ainda não
  disponível nesta versão do PDV."). Não remover botão, não reorganizar.
- Grades: hoje `TStringGrid` + `TDesenhoGrade` (Tema). **Pedido do usuário: trocar pelos grids da RxLib
  (TRxDBGrid)** — antes, confirmar que a RxLib está instalada no Delphi 11 do PC dele.
- Mapeamento de componentes e lista de telas: `docs/REGRAS-UI.md` (mantenha atualizado a cada tela).

### 2.2 Segurança e dados
- **Bancos**: durante o desenvolvimento só `SELECT`. Nenhuma escrita no Firebird ou no Oracle sem autorização
  explícita do usuário. Não executar o `PDV2030.exe` sem o usuário pedir.
- Oracle é **homologação**: `BDTESTE`, owner **TESTE** (o JURUTESTE é de 2023, desatualizado — não usar).
- **Nunca** versionar `bin\PDV2030.ini`, senhas, certificados ou dados pessoais. Credenciais só no .ini local.
  Mascarar nomes/CPF em qualquer extração.
- **Não colar no repositório código reconstruído do 2030** (engenharia reversa). Use-o como especificação e
  escreva código próprio; documente o comportamento em `docs/`.
- Não editar nada em `docs/Rotina2030_v36-main` nem em `2030-eng-reversa\fontes`.

### 2.3 Código e git
- Fontes **UTF-8 com BOM**, fim de linha LF. Units no padrão `uPDV.<Camada>.<Nome>.pas`.
- Toda unit nova entra no `src/PDV2030.dpr`.
- **Compilação limpa** (sem erros, warnings nem hints) antes de cada commit. Hint H2443 → incluir
  `FireDAC.Stan.Param` (ou a unit do inline) no `uses`.
- **Regra do usuário: toda alteração vai em commit + push + PR, sempre, sem pedir confirmação.** Commits em
  português, um por tela/parte. Não fazer push direto na `main`.

---

## 3. Onde pesquisar (fontes de verdade)

**Referência principal (obrigatória) para construção de telas e métodos:** `docs/Rotina2030_v36-main`
(DFMs, PAS, SQL embutido no .dfm, eventos, legendas, teclas e assinaturas). Parta sempre daí.

Complementos (só quando o corpo do método no v36 for stub ou a unit não existir lá):

| O quê | Onde |
|---|---|
| **Referência principal** — telas + métodos do 2030 | `docs/Rotina2030_v36-main` (neste repo) |
| Complemento de lógica (nomes + corpos reconstruídos) | `2030-eng-reversa\fontes` (ex.: `Unt00001`, `Unt00300`, `uSangria`) |
| Assembly comentado por unit | `2030-eng-reversa\fontes\analise\*.asm.txt` |
| Binário descompactado (strings SQL reais) | `2030-eng-reversa\binario\PCINF2030_unpacked.exe` |
| Design system Jurunense (cores, logos) | `2030-eng-reversa\docs\design_system` |
| Extrações (DDL Firebird, colunas Oracle, gravaonline, telas-fluxo) | `2030-eng-reversa\analise-poc\` |
| Banco Firebird local de trabalho | `database\TSD_DADOS.GDB` (`database/` no .gitignore) |
| Firebird 2.5 | `C:\Program Files (x86)\Firebird\Firebird_2_5` |
| Oracle Client 64-bit (python-oracledb thick) | `C:\Program Files\Oracle Client for Microsoft Tools` |

Observações de engenharia reversa:
- Endereços `0x2D...` nos comentários de `Rotina2030_v36-main` são do BIN 36.00.05.056 (MG), que não está no PC.
  O `PCINF2030_unpacked.exe` é outro build; na região do `Unt00001` a diferença é ~`+0x48614`.
- Campos do `dm00000` mapeados pela RTTI: `+0x7C` EMPREGADO.CODFUNC, `+0x98` EMPREGADO.CODVEND, `+0xDC` PARAMETRO.NUMCX,
  `+0xF4` TIPO, `+0xF8` TIPOIMP, `+0x16C` TIPOIMPANTERIOR, `+0x174` VERSAOSWEDA, `+0x190` USAGUARDIAO.
- O caixa da loja é **NFC-e**: `PARAMETRO.TIPOIMP = 'E'`. Ramos de **ECF** (Bematech/Daruma/Sweda, leitura X,
  Redução Z, PAF-ECF) **não se aplicam** — ficam de fora.

Documentação do próprio repo (leia antes de codar na área):
- `docs/CONTINUIDADE.md` — resumo para retomar: PRs, smart POS, teste e pendências.
- `docs/PLANEJAMENTO.md` — roadmap etapa por etapa (próxima fase, bloqueios, checklist do teste).
- `docs/ARQUITETURA.md` — camadas, como abrir e compilar.
- `docs/REGRAS-UI.md` — regra das telas, mapeamento de componentes, lista de telas prontas.
- `docs/VENDA-BALCAO.md` — gravação local da venda (NFSAID/SAIDAI/NFBASE/CRECEBER), envio ao WinThor
  (`prc_GRAVAONLINE`), W Valida Notas, abertura do caixa no login e F10 Início do Dia.
- `docs/OPERACAO-CAIXA.md` — sangria/suprimento, suspender, fim do dia, exportação PCVALECX/PCESTCR/PCMOVCR.
- `docs/IMPORTACAO-F5.md` — carga Oracle→Firebird (flags ATUALIZA* do PCCAIXA), o que ficou de fora.
- `docs/API-REST-SMARTPOS.md` — avaliação do serviço REST para o smart POS; o projeto em si fica em `smartpos/` (simulador, API Delphi/Horse, app Kotlin), ver `smartpos/README.md`.

---

## 4. Arquitetura

```
src/
  PDV2030.dpr                 programa (login → tela principal)
  dominio/      uPDV.Tipos (contexto, parâmetros), uPDV.Venda (TVendaBalcao, itens, pagamentos)
  infra/        uPDV.Config (lê PDV2030.ini), uPDV.Conexoes (Firebird local + Oracle WinThor)
  repositorios/ SQL: Cadastros, Produtos, Parametros, Operador, Caixa, VendaLocal, VendaWinThor,
                VendaAssistida, PedidoVA, Importacao, Exportacao
  servicos/     regras: Login, VendaBalcao, VendaAssistida, NFCe, PaymentHub
  ui/           forms (.pas + .dfm gerado), Tema (cores, TDesenhoGrade)
tools/conversor-dfm/          converter.py (DFM 2030 → DFM VCL Jurunense), declaracoes.py
config/PDV2030.ini.example    modelo do .ini (copiar para bin\PDV2030.ini, não versionar)
```

Padrões: forms sem data-aware (preenchidos pelo código); SQL só nos repositórios; transação por operação
(`Conexoes.Local`/`Conexoes.WinThor` StartTransaction/Commit/Rollback); `EPDVErro` para erros de negócio;
mensagens literais iguais às do 2030.

Compilar (cmd no PC, pasta `src`; inclui DCUs do ACBrNFe):
```
call "C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat"
dcc32 -B -Q -NSSystem;Xml;Data;Datasnap;Web;Soap;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;Winapi;System.Win;Data.Win;Bde -U"C:\Program Files (x86)\Embarcadero\Studio\22.0\lib\win32\release;D:\Delphi\componentes\ACBrLib\Lib\Delphi\LibD28\Win32\Release" -E..\bin -NU..\dcu PDV2030.dpr
```

---

## 5. Como criar uma tela nova (passo a passo)

1. **Ache a tela em `docs/Rotina2030_v36-main`**: tecla/menu em `Unt00001` → classe do form → `.dfm` / `.pas`
   correspondente. Só se a unit não existir no v36, use `2030-eng-reversa\fontes`.
2. **Leia a lógica primeiro no `.pas` do v36** (eventos, SQL do .dfm, mensagens, teclas). Se o corpo for stub,
   complete com `2030-eng-reversa\fontes\<unit>.pas` e `.asm.txt`, sem alterar o desenho/assinaturas do v36.
   No ramo NFC-e (`TIPOIMP 'E'`), ignore ECF.
3. **Gere o .dfm** pelo conversor a partir do DFM do v36: em `converter.py`,
   `processar('<orig>.dfm', 'Frm<Nome>', 'TFrm<Nome>', [componentes_a_remover], aj_<nome>, out + '/uPDV.UI.<Nome>')`
   e, se preciso, `aj_<nome>(r)`. Padrão de `ORIG_2030` = `docs/Rotina2030_v36-main`. Rode
   `python tools\conversor-dfm\converter.py src\ui`. `declaracoes.py <arquivo.json>` lista os campos.
4. **Escreva a unit** `src/ui/uPDV.UI.<Nome>.pas`: classe com os campos do .dfm, eventos ligados no código
   (`Preparar`), `class function Executar(...)` modal. SQL vai para um repositório; regra para um serviço.
5. **Ligue a tecla/menu** em `uPDV.UI.Principal` (ou na tela de origem) e atualize `MostrarAtalhos`.
6. Units novas no `.dpr`; compile limpo; atualize `docs/REGRAS-UI.md` (linha na tabela de telas) e o doc da área.
7. Commit em português + push + PR.

---

## 6. Estado atual (09/12/2026)

Pronto (compila limpo; **ainda não testado de verdade pelo usuário**):
- Login (frm00002) com abertura do caixa (PARAMETRO CODFUNC/DTINICIO/POSICAO, PCCAIXA.CODFUNCCX); sair bloqueia com venda aberta.
- Tela de venda (frm00001): bipar, N* quantidade, E cliente, R vendedor, U cancelar, F5, Ctrl+E venda assistida, V atalhos.
- **S** Fechamento (frm00300): dinheiro e formas F1..F10 (F8 Flexível/F9 TEF avisam), troco; D desconto (senha
  supervisor frm00900), F frete, E despesas com rateio nos itens; B cliente balcão (CODCLI 1/2/3, em memória);
  O observação; C pesquisa de preço; grava NFSAID/SAIDAI/NFBASE/CRECEBER/PCDETALHECUPOM/PCMEIOSPAGTO no
  Firebird e envia ao Oracle como `prc_GRAVAONLINE`. **W** reenvia as notas do dia (ValidaNFnoOracle).
- **F10** Início do Dia (NFC-e: DATAHORA_PRIMEIRODOCUMENTO_ECF em PARAMETRO e PCFILIAL). **F11** Fim do Dia igual ao 2030 (só mensagens).
- **P** Localizar produto (frm00102), **C** Pesquisa de preço (frm00100), **F7** Produtos confirmados (só consulta).
- **J** Sangria, **O** Suprimento (PCDETALHECUPOM 'A'/'U'), **T** Caixa suspenso (frm00800).
- **F5** Importação (frm20001): exporta o caixa (sangria/suprimento → PCVALECX/PCESTCR/PCMOVCR, PCDETALHECUPOM, PCMEIOSPAGTO)
  e carrega cadastros Oracle→Firebird conforme flags ATUALIZA* do PCCAIXA. "Ativar carga completa".
- Venda assistida: L localizar, F finalizar (P_FATURA_AUTOSERVICO_VA, cria PCCARREG antes), U cancelar, I itens, O forma de
  pagamento, B consumidor (PCVENDACONSUM), C preço, Reimpressão (confere; não imprime).
  **Enter na grade inicia a venda** e levanta os requisitos do pedido: **V** Validar Retirada Imediata
  (frmValidarRI: itens RI com CONFERENOCHECKOUT 'S', bipagem, "Liberar a Conferência" com senha frm00900) e
  **T** Lotes (frmInserirLotesPedido: PCLOTE da filial de retirada, grava PCPEDI.NUMLOTE/CODAGREGACAO e
  reserva PCLOTE.QTRESERV). O Finalizar recusa enquanto faltar RI ou lote, com as mensagens do 2030.

## 7. O que falta (ordem sugerida)

1. **Primeiro teste real em homologação** (precisa de autorização do usuário; fazer cópia do `TSD_DADOS.GDB` antes):
   login → F10 → venda S em dinheiro → conferir Firebird e PCNFSAID/PCMOV/PCPREST/PCEST no BDTESTE → W off-line →
   F5 → sangria/suprimento → venda assistida. Conferir se o **PCEST.QTESTGER baixa sozinho** (o 2030 não chama PKG_ESTOQUE).
2. ~~**Fechamento completo**~~ (parcial): D/F/E + rateio + frm00900 + B + O/C + SENHASANGSUPR.
   Ainda falta: políticas PCSIS4161, ConfirmaDinheiro (VA), vencimentos customizados, reimpressão com senha.
3. ~~**PCMEIOSPAGTO** local~~: venda (`Cupom Fiscal`) e sangria/suprimento (`Comprovante Nao Fiscal`) alimentam
   a tabela; o F5 já exportava.
4. **NFC-e** com ACBrNFe: estrutura no fechamento, F4 Controle (lista + cancelar/inutilizar ACBr + estorno PIX),
   Configurações, PCVENDACONSUM, `CHAVENFCE`, DANFE bobina. Certificado A1+CSC vêm da **rotina 535**
   (`PCFILIAL` → `PARAMETRO`), não do `.ini`. Falta: cert cadastrado na 535 em homologação + contingência
   off-line completa; PathSchemas continua no `.ini`.
5. **PIX Payment Hub (rotina 535)** — código pronto (`docs/PIX-PAYMENT-HUB.md`). **Teste E2E** depende de
   credenciais Hub na 535 + rede `HUBBASEURL`.
6. **TEF SiTef** (F9 cartão). **Bloqueado**: ambiente SiTef de testes (IP, empresa, terminal). Separado do PIX Hub.
7. F5 complementar (CEST/DOTZ/LimCred/POS) ✅; espelho PCFILIAL→PARAMETRO sem senhas (login + F5) ✅;
   PCESTCRCOMPENSACAO na exportação ✅ — falta conferir os dois no 1º teste em homologação.
8. Venda assistida: V validar RI ✅ (frmValidarRI: Enter na grade inicia a venda, conferência por bipagem,
   liberação com senha de supervisor), T lote ✅ (frmInserirLotesPedido: PCLOTE + PCPEDI.NUMLOTE/CODAGREGACAO
   e PCLOTE.QTRESERV) — faltam os dois no 1º teste em homologação; M modificar e "Liberar para modificar"
   ficam no lugar e avisam (dependem da rotina 4136 do WinThor, que o PDV não chama). Falta H touch,
   Y MyShop. Reimpressão TV8 ✅ (com senha supervisor).
9. Trocar grids por **RxLib** (TRxDBGrid) em todas as telas.
10. Piloto de 1 dia em homologação vs WinThor. Validação jurídica TOTVS (não bloqueia).

Fora de escopo (ficam desabilitados no lugar): cheque (Q/H), orçamento (Ctrl+O), pedido normal (Ctrl+F12),
Menu Fiscal/PAF-ECF, Leitura X e demais funções de ECF.

## 8. Decisões e pendências abertas

- Enviar ou não as **7.886 linhas antigas de PCDETALHECUPOM** do banco local (vieram da cópia de produção) — recomendado:
  só as do dia, para não duplicar sangrias no BDTESTE. Aguardando o usuário.
- Autorização do primeiro teste real (F5 grava PCCAIXA no BDTESTE e regrava o Firebird; B grava PCVENDACONSUM).
- ~22,7 mil produtos não aparecem na venda por falta de região de preço/tributação (igual ao 2030). Decidir se mostra com aviso.
- NUMPEDECF da venda assistida ainda não confirmado; confirmar no 1º teste se o commit antes da procedure é necessário.

## 9. Fatos úteis do banco

- Caixa 802 da filial '8' (NUMCX = NUMCXFISCAL = 802), banco do caixa CODBANCO 800, PARAMETRO.TIPOIMP 'E', VALIDAX 'S'.
- EMPREGADO.SENHA em MAIÚSCULAS; EMPREGADO.CODFUNC = PCEMPR.MATRICULA. PCCARREG.DTFECHA = data do dia. pnnumnotafiscal = 0.
- Numeração local: NUMNOTA = PARAMETRO.PROXNUMAUX (pula números existentes em NFSAID); NUMCUPOM = NUMNOTA.
- Valores fixos da venda NFC-e: ESPECIE 'NF', CODFISCAL 512, CONDVENDA 1, SERIEECF 'X', NUMSERIEEQUIP 'NotaFiscal',
  POSICAO 'L', DOCEMISSAO 'CE'; CODST 5 → SITTRIBUT 00, CFOP 5102; ST → SITTRIBUT 60, PERICM 0, CODECF 'FF', CFOP 5405.
- `NUMTRANSITEM` = `DFSEQ_PCMOVCOMPLE.NEXTVAL`; se a sequence estiver atrás do MAX (restore BDTESTE), o PDV
  consome NEXTVAL até ultrapassar PCMOV/PCMOVCOMPLE (sem ALTER SEQUENCE no meio da venda).
