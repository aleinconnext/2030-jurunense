# F5 – Importação de Dados (frm20001): levantamento

Estado: **levantamento feito, código ainda não escrito**. A tela já foi convertida (`src/ui/uPDV.UI.Importacao.dfm`,
o GIF do TJvGIFAnimator virou TImage/TGIFImage); a unit `.pas` e o motor de carga são o próximo passo.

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

## Fora do primeiro corte (documentado, não importado)

Parâmetros PCFILIAL → PARAMETRO (inclui certificado/senhas), PCCest, DOTZ, adquirente/POS, PCLIMCREDCOB.
