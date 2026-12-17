# PDV 2030 reduzido: arquitetura e estado da PoC

Reescrita do PDV WinThor rotina 2030 só com venda de balcão/autosserviço e venda assistida.
Delphi 11 Alexandria (11.3 Architect), Win32, VCL + FireDAC + ACBr. Sem ODAC, Rx, Fnp, TMS, JVCL nem BDE.

A referência de telas e métodos fica em `docs/Rotina2030_v36-main` (DFMs/PAS do 2030). Não se copia o
código dela para `src/`; usa-se como especificação. Corpos stub no v36 podem ser completados com
`2030-eng-reversa\fontes` / `.asm.txt`.

## Como abrir

1. Abra `src/PDV2030.dpr` no RAD Studio 11. O IDE cria o `.dproj` e o `.res`.
2. Plataforma Win32.
3. Copie `config/PDV2030.ini.example` para a pasta do executável como `PDV2030.ini` e preencha:
   - Firebird 2.5 local (`TSD_DADOS.GDB`) com `fbclient.dll` 32-bit.
   - Oracle WinThor de **homologação** com Instant Client **32-bit** (`oci.dll` + dependências) na **mesma pasta do `.exe`**.
   O `PDV2030.ini` está no `.gitignore` e nunca deve ser versionado.

## Camadas

```
src/
  dominio/       uPDV.Tipos: records e constantes, sem banco nem tela
  infra/         uPDV.Config (ini), uPDV.Conexoes (FireDAC: Firebird local + Oracle WinThor)
  repositorios/  SQL isolada: Parametros, Operador (Firebird), VendaAssistida (Oracle)
  servicos/      Regras: Login, VendaAssistida (faturamento TV7 -> TV8)
  ui/            Telas montadas em código: Login, Principal, VendaAssistida
```

## Estado das etapas (plano em `plano-poc-2030.md`)

| # | Etapa | Estado |
|---|---|---|
| 0 | Ambiente | Firebird 2.5 e Oracle de teste acessíveis. Falta certificado/CSC (SEFAZ-PA) e SiTef Demo |
| 1 | Schema real | Feito. Todas as tabelas e colunas do catálogo existem nos dois bancos |
| 2 | Login + parâmetros | **Código pronto, não compilado/testado**. Senha: ver pendências |
| 3 | Venda de balcão | A fazer |
| 4 | Pagamento (dinheiro/TEF SiTef) | A fazer |
| 5 | NFC-e mod. 65 (ACBrNFe) + contingência | Estrutura pronta; emissão quando A1+CSC no .ini |
| 6 | Venda assistida | **Serviço de faturamento pronto, não compilado/testado** |
| 7 | Sangria/suprimento/fechamento | A fazer |

## Faturamento da venda assistida

Reproduz o que o 2030 faz (evidências no catálogo, seção 7):

1. **Fase 1 (commit):** trava `PCPEDC` (`FOR UPDATE NOWAIT`) → reserva `PCCONSUM.PROXNUMCAR` em transação própria
   (carga do TV7 e, se houver itens RI, carga RI) → `PCCARREG` com destino `VENDA CHECK OUT 2030` →
   `PCPEDC`/`PCPEDI` com `NUMCAR` e `POSICAO = 'M'`.
2. **Fase 2:** `P_FATURA_AUTOSERVICO_VA` (21 parâmetros). `pnNUMPEDECF = -2` se o pedido só tem itens RI, `-1` caso
   contrário. `pnNUMSERIEECF = 'NotaFiscal'` (NFC-e). Confere se o TV8 foi gerado (`PCPEDC.NUMPEDENTFUT = TV7`) e faz commit.
3. **Erro:** rollback, lê `PCCARREG.OBSFATUR` e desfaz a fase 1 (pedido volta para `'L'`).

A NF-e mod. 55 continua pela rotina 1452 do WinThor.

## Confirmado (08/12/2026)

- Senha do operador: `EMPREGADO.SENHA` em texto maiúsculo. A senha digitada é convertida para maiúsculas.
- `PCCARREG.DTFECHA` = data do dia.
- `EMPREGADO.CODFUNC = PCEMPR.MATRICULA`.
- `pnnumnotafiscal = 0`: em `FATURAMENTO_VA.definirnumnota` ele só é usado quando `PCPEDC.TIPOVENDA = 'VA'`.
  Com `SERIEECF = 'X'` e CONDVENDA 7, o número da nota é o `pnNUMCUPOM` (NFC-e), se > 0, ou o `NUMTRANSVENDA`.

## Pendências para validar em homologação

- **Commit da fase 1:** inferido porque a procedure grava `OBSFATUR` em transação autônoma. Confirmar no teste.
- Validação de itens RI, forma de pagamento do pedido e emissão da NFC-e da parte RI antes da fase 2.
