# F5 – Importação de Dados (frm20001): levantamento

Estado: **código escrito e compilado; ainda não rodado contra o banco** (o primeiro teste real da carga
depende de autorização). Os SELECTs do Oracle foram conferidos no WinThor de teste (só SELECT, 3 linhas de
cada, e as colunas batem com as tabelas do Firebird).

- Tela: `src/ui/uPDV.UI.Importacao.pas/.dfm` (frm20001 convertido; o GIF do TJvGIFAnimator virou
  TImage/TGIFImage; o Timer1 do original é um TTimer criado em código).
- Motor: `src/repositorios/uPDV.Repo.Importacao.pas`.
- Exportação do caixa que o F5 faz antes da carga: `src/repositorios/uPDV.Repo.Exportacao.pas`.
- Ligação: F5 e menu "Utilitário > NFC-e > Ativar carga completa" em `uPDV.UI.Principal`.

## Fluxo no 2030

- F5 (AtualizarDados1Click): se não está offline, chama TempoArquivosTimer. Sem venda aberta:
  1. `ExisteCargaPendente`: se `PARAMETRO.DATAHORAULTIMACARGA < Date`, ativa a carga do início do dia
     (marca todos os flags `ATUALIZA*` do PCCAIXA com 'S' e zera as datas DTINI/DTFIM);
  2. se algum flag do PCCAIXA (do caixa) está 'S', abre o frm20001 ("Importação de Dados - 2001").
- Menu "Ativar carga completa": recusa com venda aberta ("Não é possivel realizar carga com a venda aberta,
  cancele ou finalize a venda para realizar !"); senão marca todos os flags e abre o frm20001.
- O frm20001 roda as cargas em ordem; cada uma só roda se o seu flag está 'S'. Ao terminar com sucesso faz
  `UPDATE PCCAIXA SET <flag> = 'N'` (e, nos flags com data, `<flag>DTINI = <flag>DTFIM = TRUNC(SYSDATE)`).

## Cargas (flag → tabela local)

| Flag PCCAIXA | Origem Oracle | Destino Firebird | Gravação |
|---|---|---|---|
| ATUALIZACESTABASICA | PCFORMPROD, PCPRECOCESTAC, PCPRECOCESTAI | mesmas | DELETE + INSERT |
| ATUALIZAPLANO | PCPLPAG (+PCPRAZOADICIONAL, PCPLPAGRESTRICAO) | PLANOPAGTO, PCPRAZOADICIONAL, PCPLPAGRESTRICAO | DELETE + INSERT / UPSERT |
| ATUALIZAFORMAPG | PCCOB, PCOPERADORACARTAO, PCBANCO (TIPOCXBCO 'C') | COBRANCA, PCOPERADORACARTAO, PCBANCO | UPSERT / DELETE + INSERT |
| ATUALIZAEMPREGADO | PCEMPR + PCUSUARI (setores do caixa), PCPROFISSIONAL | EMPREGADO, PCPROFISSIONAL | DELETE + INSERT |
| ATUALIZALAYOUT | PCDOCC/PCDOCI (CODFISCAL 512, 'AS') | DOCC, DOCI | DELETE + INSERT |
| ATUALIZASETOR | PCSETOR | SETOR (SETOR ← DESCRICAO) | DELETE + INSERT |
| ATUALIZATRIBUTACAO | PCTRIBUT | TRIBUTACAO | DELETE + INSERT |
| ATUALIZACFO | PCCFO | CFO | DELETE + INSERT |
| ATUALIZAPRODUTO (datas) | PCPRODUT+PCEST+PCMARCA+PCPRODFILIAL; PCTABPR ou PCTABTRIB | PRODUTO, TABPR / PCTABTRIB, PCPRECOPROM | UPSERT |
| ATUALIZAPRECOREGIAO / ATUALIZAPRECOEMBALAGEM (datas) | PCTABPR/PCEMBALAGEM/PCEST | EMBALAGEM, ESTOQUE | UPSERT |
| ATUALIZACLIENTE (datas) | PCCLIENT (+PCPRACA, PCUSUARI, PCCIDADE, PCPAIS, PCPREST), PCCOBCLI | CLIENTE, PCCOBCLI | UPSERT |
| ATUALIZAPCCOMISSAOPLPAG / ...USUR | PCCOMISSAOPLPAG / PCCOMISSAOUSUR | mesmas | DELETE + INSERT |
| (sempre) | PCLIB (CODTABELA 4) | PCBANCOCAIXA (permissão 131) | DELETE + INSERT |

Nos flags com data: DTINI nulo = carga completa (sem filtro de data); com DTINI = só os registros alterados de
DTINI até hoje.

## Regras de mapeamento conferidas (local × Oracle, só SELECT)

- PRODUTO: CODEPTO2/CODSEC2 ← CODEPTO/CODSEC; PERCOMINT ← PCOMINT1; INDESCALARELEVANTE ← RELEVANTE.
- TRIBUTACAO: CODTRIBUT ← CODST; ALIQICMS ← CODICM; PERBASERED ← PERCBASERED; CODFISCALEST(PF) ← CODFISCAL(PF).
- EMPREGADO: CODFUNC ← MATRICULA; USUARIO ← USUARIOBD; SENHA ← senha decriptada; TELEFONE ← FONE; CODVEND ← CODUSUR.
- CLIENTE: CPFCNPJ ← CGCENT; ENDERECO/BAIRRO/CIDADE/ESTADO/CEP/TELEFONE/IE ← campos *ENT; CODVEND ← CODUSUR1;
  CODSUP ← CODSUPERVISOR; VLDISP = LIMCRED − títulos em aberto.
- EMBALAGEM: ignora CODAUXILIAR ≤ 0; embalagem inativa é apagada; CODBARRA ← CODAUXILIAR; preço de
  `PCTABPR.PVENDA<QUALPRECO>` (sem sufixo quando QUALPRECO é '0' ou vazio); com venda por embalagem e
  QTUNIT da embalagem > 0: QTUNIT = QTUNIT da embalagem e PVENDA = PVENDA × QTUNITemb / QTUNITprod (2 casas);
  senão QTUNIT = 1.
- Tributação por UF (`PARAMETRO.USATRIBUTACAOPORUF = 'S'`, caso desta filial): PCTABTRIB da filial, todas as UFs.

## Como o PDV reduzido faz

- **F5**: com o WinThor no ar, primeiro a exportação do caixa (abaixo); depois, sem venda aberta,
  `ExisteCargaPendente` e, se houver carga, a tela "Importação de Dados - 2001". Com venda aberta o F5 não
  abre a carga (como no 2030). No fim, recarrega planos, cliente e status.
  **Extensão Jurunense:** no mesmo dia, se não houver flag `ATUALIZA* = 'S'`, o F5 pergunta se deseja
  forçar uma nova carga e abre `uPDV.UI.EscolherCarga` (só clientes, clientes+produtos, preços,
  empregados, planos/formas, fiscal ou completa). Os flags escolhidos vão com 'S':
  **cliente** incremental desde `ULTIMAATUCLI`; **produto/preço** com datas nulas (carga completa
  da TABPR/EMBALAGEM — o Firebird local costuma ficar sem preço/tributação e o bip falha).
- **Forçar carga** (menu Utilitários, antes "Ativar carga completa"): mesma tela de escolha; com venda
  aberta recusa com a mensagem do 2030; off-line avisa "Rotina está trabalhando offline!".
- **ConfirmaAtualizacao(flag, valor, dtinício)** (literais e disassembly de 0x2A52318):
  `UPDATE PCCAIXA SET <flag> = '<valor>'` e, nos 4 flags com data:
  - 'S' com data: `<flag>DTINI = DECODE(<flag>DTINI, NULL, NULL, :DTINICIO)`,
    `<flag>DTFIM = DECODE(<flag>DTFIM, NULL, NULL, TRUNC(SYSDATE))` (carga completa pendente continua completa);
  - 'S' sem data: DTINI e DTFIM nulos (carga completa);
  - 'N': DTINI = DTFIM = `TRUNC(SYSDATE)` e, no Firebird, `PARAMETRO.ULTIMAATUCLI|ULTIMAATUPROD|ULTIMAATUPRECO`
    = hoje.
- **AtivarCargaInicioDia** marca 'S' em CLIENTE, PRODUTO, CESTABASICA, PRECOEMBALAGEM, PRECOREGIAO,
  EMPREGADO, FORMAPG, PLANO, PCCOMISSAOPLPAG e PCCOMISSAOUSUR (não marca LAYOUT, SETOR, TRIBUTACAO nem CFO).
  Cliente, produto e os dois preços vão com a data da última atualização (ULTIMAATUCLI, ULTIMAATUPROD,
  ULTIMAATUPRECO): a carga do início do dia é incremental, não completa.
- **Ordem** (Timer1Timer): Clientes (+PCCOBCLI), Cesta básica (PCFORMPROD, PCPRECOCESTAC, PCPRECOCESTAI), Plano
  (PLANOPAGTO, PCPRAZOADICIONAL, PCPLPAGRESTRICAO), Forma de pagamento (COBRANCA, PCOPERADORACARTAO, PCBANCO),
  Empregados (+PCPROFISSIONAL), Layout (DOCC, DOCI), Setor, Tributação, CFO, Produto (PCPRECOPROM, PRODUTO,
  TABPR ou PCTABTRIB), Preço (por região ou por embalagem: ESTOQUE + EMBALAGEM), Comissões e Permissão 131
  (PCBANCOCAIXA, sempre). No 2030 o cliente roda numa thread em paralelo; aqui roda primeiro.
- **Transação**: cada tabela é uma transação no Firebird (DELETE + INSERT ou UPDATE OR INSERT ... MATCHING).
  Uma carga com erro é desfeita, o flag continua 'S' no PCCAIXA e a mensagem aparece no fim; as outras seguem.
- **DATAHORAULTIMACARGA** é gravada no início da carga; o valor anterior vai como `:DTULTIMACARGA` no filtro
  de promoção vigente das cargas de preço.
- **lblTabela** mostra a carga em andamento ('Produto...', 'Produto (1200)').

## Exportação do caixa (F5)

- **Sangria/suprimento** → PCVALECX + PCESTCR + PCMOVCR (ver docs/OPERACAO-CAIXA.md).
- **PCDETALHECUPOM** (rotina em 0x2D552F8): linhas do dia com `EXPORTOU` nulo são inseridas no PCDETALHECUPOM
  do WinThor (se ainda não existirem) e marcadas `EXPORTOU = 'S'` no Firebird.
- **PCMEIOSPAGTO** (0x2D54B48): totais do dia; existe no Oracle → `UPDATE SET VALOR = :VALOR`, senão INSERT.
  O fechamento da venda acumula no Firebird (`TIPODOC = 'Cupom Fiscal'`) e a sangria/suprimento usa
  `TIPODOC = 'Comprovante Nao Fiscal'` / `CODCOB = 'D'`. No 2030 com `TIPOIMP` E/A/M o `GRAVARMEIOSPAGTO`
  não grava; aqui gravamos para o F5 exportar.

## Inferências (não estão literalmente no binário)

- SELECT do Oracle de **clientes**: o 2030 carrega clientes numa thread cujo SELECT não aparece entre os
  literais; foi montado com o de-para que está no binário (CGCENT → CPFCNPJ, *ENT → endereço, CODUSUR1 →
  CODVEND, CODSUPERVISOR → CODSUP, VLAPAGAR → VLDISP) e PCPRACA/PCUSUARI/PCCIDADE. VLDISP = LIMCRED − soma
  dos títulos de PCPREST sem DTPAG. Carga completa traz só clientes sem DTEXCLUSAO (456 mil no WinThor de
  teste); incremental, os cadastrados/alterados/com compra no período. DTPRIMCOMP, CODIBGE_ENTREGA,
  NOMECIDADE_ENTREGA e NOMEPAIS_ENTREGA não são preenchidos.
- SELECT de **tributação por estado/região** (PCTABTRIB da filial / PCTABPR da região de tributação ou da
  filial): só o UPDATE OR INSERT do Firebird está no binário.
- Segunda parte (UNION) do **preço por região** com múltiplas embalagens: o compilador funde literais iguais,
  então parte do texto foi reconstruída espelhando a primeira parte.
- Flag que liga o filtro de filial do plano = `PARAMETRO.USAPLANOFILIAL`; flag do UNION das embalagens =
  `PARAMETRO.PRECOREGIAOMULTIPLASEMBALAGENS`.
- **Profissional**: o 2030 escolhe entre PCPROFISSIONAL e PCUSUARI (TIPOVEND 'P') por um parâmetro ligado à
  rotina 4140; aqui vai sempre PCPROFISSIONAL.
- Texto maior que a coluna local é cortado no tamanho da coluna (o 2030 daria erro de conversão).
- DTOFERTAINI/DTOFERTAFIM vão como data (o 2030 lia texto 'YYYY/MM/DD').

## Cargas complementares (sempre no F5, como Permissão 131)

| Destino Firebird | Origem Oracle | Observação |
|---|---|---|
| PCLIMCREDCOB | PCLIMCREDCOB | Limite de crédito por cobrança |
| PCDOTZC | PCDOTZC | Programa DOTZ |
| PCCEST / PCCESTPRODUTO | mesmas | CEST fiscal |
| PCEQUIPAMENTOPOS | PCEQUIPAMENTOPOS | Equipamento POS |
| PARAMETRO (Hub) | PCFILIAL | Só bloco Payment Hub / 535 (já no login + F5) |
| PARAMETRO (filial) | PCFILIAL + PARAMFILIAL | Emitente da NFC-e e parâmetros de venda (já no login + F5) |

### Espelho PCFILIAL → PARAMETRO

`TRepoParametros.AtualizarFilialDoWinThor` roda no login (depois do bloco Hub) e no F5, antes das demais
cargas. Um `SELECT` em `PCFILIAL` complementado por `PARAMFILIAL.OBTERCOMOVARCHAR2` (mesmo padrão do Hub)
alimenta um `UPDATE PARAMETRO` com:

- **emitente**: EMPRESA (FANTASIA, senão RAZAOSOCIAL), CPFCNPJ (CGC), IE, ENDERECO, BAIRRO, CIDADE,
  ESTADO (UF), CEP, TELEFONE, CODIBGECIDADE (CODMUN) e REGIME (parâmetro da 535; sem ele, deduzido de
  OPTANTESIMPLESNAC);
- **venda**: USAVENDAASSISTIDA, VALIDARRI, PAINELTOUCH, CODCONTCLI, CANCELARITEM, CANCELARVENDA,
  ULTIMOCUPOMTV8, NUMREGIAOTRIBUTACAO (NUMREGIAO), USATRIBUTACAOPORUF, USAPLANOFILIAL,
  PRECOREGIAOMULTIPLASEMBALAGENS, UTILIZAVENDAPOREMBALAGEM, QUALPRECO, PRECOPOREMBALAGEM,
  CONCILIARAUTOMATICO, CONTROLARABERTURACX, CONSUMIDORFINAL, CODVENDEDOR, AMBIENTE, TIPOIMPNFCE,
  PESQUISAPRODUTO, PERMITIPESQUISAPRECO.

Regras:

- Coluna sem valor no Oracle **não apaga** a configuração local: o `UPDATE` usa
  `COALESCE(CAST(:PARAM AS ...), COLUNA)` e o parâmetro vai nulo quando o SELECT vem vazio/zerado.
- Se `PARAMFILIAL` falhar, cai num SELECT só com colunas de `PCFILIAL` (o resto fica como está).
- **Não** são espelhados: senhas, certificados, campos do Hub (ficam no `AtualizarHubDoWinThor`), nem o
  estado do caixa — CODFUNC, POSICAO, DTINICIO, DTFIM, PROXNUMAUX, PROXNUMCOO, NUMNOTAULT, ULTIMAATU*,
  DATAHORAULTIMACARGA, NUMCX, NUMCXFISCAL, SERIE, CODBANCO e TIPOIMP.

## Ainda fora / parcial

- Adquirente de cartão (PCADQUIRENTECARTAO) além do POS.
- Mensagem de cobrança com descrição maior que 16 caracteres (só faz sentido no ECF).
- Erro "Qde unit.Embalagem(Venda) zerado ou nulo" do preço por região: aqui a embalagem sem venda por
  embalagem vai com QTUNIT 1.
