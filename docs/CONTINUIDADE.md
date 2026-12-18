# Continuidade do projeto — PDV 2030 Jurunense

Resumo para retomar o trabalho em qualquer assistente (Cursor, Claude). Complementa o `AGENTS.md`
(regras, arquitetura, como criar telas) e o `docs/PLANEJAMENTO.md` (roadmap e resultados de teste).
Conferido contra o GitHub em **18/12/2026** (main em `fb693fa`).

## 1. Onde está o código e como retomar

- Repositório: https://github.com/aleinconnext/2030-jurunense. Trabalho sempre em branch + PR contra a `main`.
- Cópia local do Alessandro: `C:\Users\alessandro\Downloads\2030-jurunense`.
- Antes de retomar: ler `AGENTS.md` (raiz) e `.cursor/rules/pdv2030.mdc`, e rodar `git log` na `main`,
  porque outro assistente pode ter avançado depois deste resumo.
- Referência de telas e regras: `docs/Rotina2030_v36-main` (só na cópia local; a pasta está no `.gitignore`;
  original em `C:\Users\alessandro\Downloads\2030-eng-reversa\docs\Rotina2030_v36-main`) e o design system
  (`docs/design_system` no repo; original em `2030-eng-reversa\docs\design_system`). Regras de tela: `docs/REGRAS-UI.md`.
- Banco de homologação: **BDTESTE** (Oracle, owner **TESTE**). Firebird local em `database\TSD_DADOS.GDB`
  (cópia do original; `database/` fica fora do git).

## 2. Estado dos PRs (conferido no GitHub em 18/12/2026)

| PR | Situação | Conteúdo |
|----|----------|----------|
| 1 | mergeado | Login, F10 início do dia, venda de balcão no Firebird + envio ao WinThor, W, P, C, F7, J, O, T, F11 |
| 2 | mergeado | Carga/exportação F5 e telas da venda assistida (I, O, B, reimpressão) |
| 3 | mergeado | Fechamento completo: D/F/E, senha de supervisor, cliente balcão |
| 4 | mergeado | PIX Payment Hub, DANFE simulado, F4 Controle NFC-e, F5 complementar |
| 5 | mergeado | Correções do reteste em homologação (CONSUMIDORFINAL, SQL de retirada imediata) |
| 6 | mergeado | NFC-e com certificado A1/CSC lidos da rotina 535 |
| 7 | mergeado | Harness `TesteNFCe535` (emissão com o certificado da 535) |
| 8 | mergeado | VendorLib/Instant Client na pasta do exe (corrige o Oracle OFF-LINE em outro PC) |
| 9 | **aberto, fechar sem merge** | Smart POS. Base `fix/oracle-vendorlib-deploy`; o conteúdo já está na `main` pelo PR 11 |
| 10 | mergeado | Funcionalidades prontas do PDV + correção do OFF-LINE + `TesteVendaPix.dproj` (sem smart POS) |
| 11 | mergeado | Pasta `smartpos/` (simulador, API Delphi/Horse, app Android) na `main` |

O que ainda falta no PDV Windows:
- **TEF SiTef** (F9 cartão): bloqueado pelo ambiente SiTef de testes (IP, empresa, terminal).
- **NFC-e**: código pronto (emissão, DANFE bobina, F4 cancelar/inutilizar). Falta o certificado A1 + CSC
  cadastrados na rotina 535 da filial em homologação e a contingência off-line completa.
- **PIX Hub**: código pronto; teste ponta a ponta depende das credenciais do Hub na 535.
- Restos do fechamento: políticas PCSIS4161, ConfirmaDinheiro (VA), vencimentos customizados.
- Venda assistida: M modificar (depende da rotina 4136), H touch, Y MyShop ficam no lugar e avisam.
- Trocar as grades por **RxLib** (TRxDBGrid) em todas as telas.
- Não compilado/testado em ambiente real: a API Delphi do smart POS (`smartpos/api`) e a variante Getnet do app.

## 3. Smart POS Getnet: arquitetura aprovada (18/12/2026)

Projeto à parte em `smartpos/` (não mexer em `src/`, só ler). Cada POS é um caixa completo. Detalhes em
`smartpos/README.md`; as seções 4 e 5 de `docs/API-REST-SMARTPOS.md` são histórico.

- **Servidor PDV2030 API (Delphi + Horse)**: sem banco próprio nem sessão. Ponte com o WinThor (Oracle, pool),
  a SEFAZ-PA (ACBr) e o Payment Hub (PIX). Token HMAC por serial.
- **Banco no POS**: SQLite com o mesmo modelo do Firebird, para vender off-line. Venda, sangria/suprimento e
  numeração da NFC-e acontecem no aparelho; NFC-e em contingência (tpEmis 9) emitida no POS.
- **Um caixa por POS**: `[Terminais] SERIAL=NUMCAIXA;NUMCXFISCAL;CODFILIAL` no `PDV2030Api.ini`.
  O servidor recusa números repetidos.
- **Envio ao WinThor**: fila `_EVENTOS` no POS → `/sync/eventos`, em ordem e idempotente
  (chave filial, caixa, série, número). Carga pelas rotas `/carga/*`.
- **App Android em Kotlin/Compose**: variantes `simulado` (APK de teste, gerado pelo GitHub Actions na release
  `smartpos-apk`) e `getnetDebug` (exige a `libposdigital-*.aar`, fora do repositório).

## 4. Como testar o smart POS em homologação

Atenção: grava de verdade no BDTESTE e transmite à SEFAZ-PA em homologação. Roteiro completo em
`smartpos/PRIMEIRO-TESTE-REAL.md`.

1. **Compilar**: `git pull` na `main`. Em `smartpos\api`, `boss install` e depois `compilar-api.bat`
   (gera `smartpos\api\bin\PDV2030Api.exe`).
2. **Configurar**: copiar `PDV2030Api.ini.example` para `bin\PDV2030Api.ini`. `ConfigPDV` aponta para o
   `PDV2030.ini` do PDV Windows (BDTESTE, `Ambiente=H`); `Segredo` = texto longo; em `[Terminais]`,
   `SIMULADOR-01=NUMCAIXA;NUMCXFISCAL;FILIAL` com um caixa que nenhum caixa Windows use.
3. **Ligar**: rodar o exe e abrir `http://localhost:9000/status`.
4. **App**: instalar `pdv-smartpos-simulado.apk` num celular no mesmo Wi-Fi; em Configurar, `http://IP:9000`
   e o serial `SIMULADOR-01`.
5. **Primeira venda**: entrar, confirmar a primeira carga, vender em dinheiro. Esperado: NFC-e autorizada,
   nota no PCNFSAID do BDTESTE e a fila do servidor em 0.

## 5. Pendências em aberto

- [ ] Fechar o PR 9 sem merge (conteúdo já na `main`).
- [ ] Compilar a API Delphi do smart POS e corrigir os erros da primeira compilação.
- [ ] Concluir o 1º teste do PDV Windows em homologação: passo 1.7 (venda assistida L → F) e conferir
      `PCDETALHECUPOM.IMPORTADO` depois do F5 (ver `docs/PLANEJAMENTO.md`, Fase 1).
- [ ] Decidir se as 7.886 linhas antigas de PCDETALHECUPOM vão ao WinThor (recomendado: só as do dia).
- [ ] Certificado A1 e CSC da SEFAZ-PA cadastrados na rotina 535 da filial de homologação.
- [ ] Credenciais do Payment Hub na 535, para o teste do PIX.
- [ ] Ambiente SiTef de testes, para o cartão.
- [ ] Impressão térmica Getnet: compilar a variante `getnetDebug` com o .aar.
- [ ] Confirmar o NUMPEDECF da venda assistida.
- [ ] Validação jurídica com a TOTVS (não bloqueia o desenvolvimento).

Decidido (não reabrir): nome do programa nas notas = `[WinThor] VersaoRotina` do .ini, padrão
`PDV2030-JURUNENSE0.3` (máx. 20 caracteres).
