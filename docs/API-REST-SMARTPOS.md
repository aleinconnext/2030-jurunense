# Avaliação: serviço REST em Delphi para um app Android (smart POS)

Data: 18/12/2026 · Base analisada: `main` em `923ec53` (PRs 1 a 7 mergeados).

Pergunta: dá para criar um serviço Web REST em Delphi com todas as funcionalidades do PDV, consumido por
um app Android rodando num smart POS, e fazer uma venda completa do início ao fim, emitindo e imprimindo
a NFC-e?

## 0. Decisões do Alessandro (18/12/2026) e o que foi feito

- **POS: Getnet.** Cartão pelo app de pagamento da Getnet (deeplink `getnet://pagamento/v3/payment`),
  impressão e câmera pela biblioteca PosDigital. Por isso o SiTef não entra no POS.
- **Projeto à parte**, sem mexer no PDV Windows: nada da seção 3 foi refatorado em `src/`. A API usa as units
  de `src/` como estão (com `ImprimirDANFE` desligado no servidor).
- **App em Kotlin nativo** (Jetpack Compose), não FMX nem Expo: a biblioteca da Getnet é Android nativo
  (AAR + AIDL), e o Kotlin usa direto, sem ponte.
- **Telas adaptadas ao POS** com a identidade da Jurunense e uma trilha Caixa → Itens → Cliente → Pagar → Nota.
- Código em `smartpos/` (simulador, API Delphi com Horse, app Android). Como rodar: `smartpos/README.md`.
- **Arquitetura revista (18/12/2026, pedido do Alessandro):** o servidor Delphi **não tem banco**. Cada POS é
  um caixa com o próprio SQLite (mesmas tabelas do Firebird), onde acontecem a venda, o login e a numeração.
  O servidor é só a ponte para o WinThor, a SEFAZ e o Payment Hub, sem sessão e com um pool de conexões
  Oracle, então vários POS não disputam nada no servidor. As seções 4 e 5 abaixo descrevem a primeira
  proposta (um GDB por terminal no servidor) e ficam como histórico; a arquitetura em vigor está em
  `smartpos/README.md`.

## 1. Resposta curta

**Sim, é viável, e boa parte do trabalho já está pronta.** O PDV foi escrito em camadas (domínio,
repositórios, serviços, telas), e quase toda a regra de negócio está fora das telas. O serviço REST reaproveita
os repositórios e serviços que já existem; o que é novo é a camada HTTP, a sessão por terminal e o app.

Três pontos mudam de lugar no smart POS e precisam de decisão:

| Ponto | No PDV desktop hoje | No smart POS |
|---|---|---|
| **Emissão da NFC-e** | ACBrNFe no caixa, com o A1/CSC da rotina 535 | **No servidor** (o mesmo `TServicoNFCe`). O app nunca vê o certificado. |
| **Impressão** | ReportBuilder (`uPDV.UI.Danfe`) na impressora do Windows | **No app**, pela impressora térmica embutida do POS (SDK do fabricante), a partir dos dados que o servidor devolve. |
| **Cartão (TEF)** | SiTef no Windows (ainda bloqueado) | **No app**, pelo SDK de pagamento do POS (m-SiTef/CliSiTef Android ou SDK da adquirente). O servidor só recebe NSU/autorização. |
| **PIX** | Payment Hub chamado pelo caixa | **No servidor** (o mesmo `TServicoPaymentHub`); o app só mostra o QR e consulta o status. |

## 2. O que já pode ser reaproveitado

| Camada | Units | Situação para o REST |
|---|---|---|
| Domínio | `uPDV.Tipos`, `uPDV.Venda` (`TVendaBalcao`, itens, pagamentos, rateio, impostos) | Reaproveita como está. Vira o JSON da venda. |
| Repositórios | `Cadastros`, `Produtos`, `Parametros`, `Operador`, `Caixa`, `VendaLocal`, `VendaWinThor`, `VendaAssistida`, `PedidoVA`, `Importacao`, `Exportacao` | Sem dependência de VCL. Reaproveita. |
| Serviços | `Login`, `VendaBalcao`, `NFCe`, `PaymentHub`, `VendaAssistida` | Reaproveita, com 2 ajustes (seção 3). |
| Infra | `uPDV.Config`, `uPDV.Conexoes` | Ajuste pequeno (seção 3). |
| Telas | `src/ui/*` | Não vão para o servidor. Servem de especificação para as telas do app. |

## 3. O que precisa mudar no código atual

1. **Impressão acoplada ao serviço.** `uPDV.Servico.VendaBalcao` chama `TFrmDanfe.ImprimirBobina`
   (ReportBuilder/VCL) dentro do `Finalizar`. Passar a impressão para fora do serviço (o desktop imprime depois
   de receber o resultado; o servidor devolve os dados do DANFE). Mudança pequena e boa para os dois lados.
2. **FireDAC com cursor de VCL.** `uPDV.Conexoes` usa `FireDAC.VCLUI.Wait`. No serviço, trocar por
   `FireDAC.ConsoleUI.Wait` (ou tornar a unit configurável) e usar pool de conexões (`FDManager`, pooled).
3. **Contexto de um só caixa.** Hoje `TContextoPDV` é o caixa logado na máquina, e o Firebird local tem um
   `PARAMETRO` por caixa (NUMCX, série, PROXNUMAUX). No servidor, cada smart POS vira um caixa:
   - **Recomendado:** um banco Firebird por terminal no servidor (`database\CX<NUMCX>.GDB`), com o mesmo schema
     do 2030. Mantém a numeração, o envio ao WinThor e o "W - Valida Notas" sem mudar nenhuma tabela.
   - A sessão REST (token) guarda: terminal → NUMCX → conexão daquele banco → operador logado.
4. **Regras que ainda estão nas telas.** Parte da orquestração está nos forms, principalmente
   `uPDV.UI.Principal` (20 chamadas a repositório/serviço), `uPDV.UI.Fechamento` (desconto com senha de
   supervisor, troco, formas F1..F10), `uPDV.UI.VendaAssistida`, `uPDV.UI.ControleNFCe`. Essas regras
   precisam descer para serviços (por exemplo `TServicoFechamento`, `TServicoAutorizacao`), para o desktop e o
   REST usarem a mesma lógica. É o maior trabalho de refatoração.

## 4. Arquitetura proposta

```
 Smart POS (Android)                     Servidor da loja (Windows)                 Central
 ┌──────────────────────┐   HTTPS/JSON   ┌───────────────────────────────┐         ┌──────────┐
 │ App PDV2030 Mobile   │ ─────────────▶ │ PDV2030 API (Delphi, serviço  │ ──────▶ │ Oracle   │
 │ - telas da venda     │                │ Windows)                      │ FireDAC │ WinThor  │
 │ - leitor de código   │ ◀───────────── │ - mesmos repositórios/serviços│         └──────────┘
 │ - TEF (SDK do POS)   │                │ - Firebird por terminal       │ ──────▶ SEFAZ-PA (NFC-e)
 │ - impressora térmica │                │ - ACBrNFe + certificado 535   │ ──────▶ Payment Hub (PIX)
 └──────────────────────┘                └───────────────────────────────┘
```

- **Servidor:** projeto novo `src/PDV2030Api.dpr` (serviço Windows/console), no mesmo repositório, usando
  as units de `dominio`, `infra`, `repositorios` e `servicos`.
- **Framework HTTP:** recomendo o **Horse** (open source, leve, middleware de JWT/CORS/JSON prontos, roda como
  serviço Windows). Alternativa: **RAD Server**, que vem com o Delphi 11 Architect, mas a licença de implantação
  precisa ser confirmada com a Embarcadero. DataSnap não recomendo para projeto novo.
- **App:** **Delphi FireMonkey para Android** (mesma linguagem, reaproveita `uPDV.Venda` para cálculo local).
  A integração com o SDK do POS (impressora e pagamento) é feita por Intent/JNI. Se o fabricante só tiver
  exemplo em Kotlin/Java, um app Kotlin também consome a mesma API.
- **Segurança:** HTTPS na rede da loja, login do operador (EMPREGADO, como hoje) gera token JWT curto,
  cadastro do terminal (número de série do POS ↔ NUMCX). Senhas e certificado nunca vão ao app.

## 5. Endpoints da venda completa

| Etapa (tecla no 2030) | Endpoint |
|---|---|
| Registro do terminal | `POST /terminais/registrar` (serial do POS → NUMCX) |
| Login (frm00002) + abertura do caixa | `POST /sessao/login` → token, operador, caixa, parâmetros |
| Início do dia (F10) | `POST /caixa/inicio-dia` |
| Bipar / P localizar / C preço | `GET /produtos/{codigo}`, `GET /produtos?busca=`, `GET /produtos/{codigo}/preco` |
| E cliente, R vendedor, B cliente balcão | `GET /clientes?busca=`, `GET /vendedores`, CPF no corpo da venda |
| Venda em andamento (itens, N* qtde, U cancelar) | `POST /vendas` → `POST/DELETE /vendas/{id}/itens` (venda guardada no servidor, para não perder se o app cair) |
| S fechamento: D desconto (senha supervisor), F frete, E despesas | `POST /vendas/{id}/desconto` (com autorização), `GET /vendas/{id}/totais` |
| Formas de pagamento | `GET /cobrancas` |
| PIX (Payment Hub) | `POST /vendas/{id}/pix` → QR; `GET /vendas/{id}/pix/{tx}` status |
| Cartão (TEF no POS) | `POST /vendas/{id}/pagamentos` com NSU, autorização, bandeira, rede, CNPJ da credenciadora |
| Finalizar | `POST /vendas/{id}/finalizar` → grava Firebird, emite NFC-e, envia ao WinThor; devolve nº, chave, protocolo, QR e o DANFE |
| Reimpressão / F4 controle NFC-e | `GET /nfce/{numnota}/danfe`, `POST /nfce/{numnota}/cancelar`, `POST /nfce/inutilizar` |
| W valida notas | `POST /caixa/validar-notas` (também roda sozinho por timer no servidor) |
| J sangria, O suprimento, T suspender, F11 fim do dia | `POST /caixa/sangria`, `/caixa/suprimento`, `/caixa/suspender`, `/caixa/fim-dia` |
| Venda assistida (Ctrl+E): L, I, O, B, V, T, F | `GET /va/pedidos`, `GET /va/pedidos/{n}/itens`, `/forma`, `PUT /consumidor`, `POST /validar-ri`, `POST /lotes`, `POST /va/pedidos/{n}/faturar` |
| F5 importação | Fica **no servidor** (uma carga para todos os terminais), não no app. |

## 6. Emissão e impressão da nota no POS

1. O app chama `finalizar`. O servidor faz a mesma sequência de hoje: grava no Firebird → `TServicoNFCe.Emitir`
   (ACBr, A1/CSC da 535) → grava `CHAVENFCE/PROTOCOLONFCE/QRCODENFCE` → envia ao WinThor (`prc_GRAVAONLINE`).
2. O servidor devolve o DANFE NFC-e em JSON estruturado (cabeçalho da filial, itens, totais, pagamentos,
   chave, protocolo, URL de consulta, texto do QR Code) e também uma versão já formatada em texto/ESC-POS
   (o `ACBrPosPrinter`/`ACBrNFeDANFeESCPOS` gera isso no servidor).
3. O app imprime na térmica do POS (58 mm na maioria dos modelos) pelo SDK do fabricante, desenhando o QR
   Code localmente. Layout igual ao DANFE de bobina que já está em `uPDV.UI.Danfe`.
4. **Contingência:** se a SEFAZ cair, o servidor emite em contingência off-line (tpEmis 9) e imprime "EMITIDA
   EM CONTINGÊNCIA", transmitindo depois. Isso já está listado como pendente no desktop e serve aos dois.

## 7. Riscos e limites

- **Off-line:** hoje o caixa vende sem WinThor porque o banco é local. No modelo REST o POS depende da rede da
  loja até o servidor; o servidor continua vendendo sem o WinThor (mesmo Firebird + "W"). Se o Wi-Fi da loja
  cair, o POS para. Mitigação: servidor na própria loja e Wi-Fi dedicado. Venda 100% off-line dentro do POS
  é outro projeto (banco no Android + NFC-e no aparelho) e não recomendo agora.
- **Telas:** a regra do projeto pede a mesma posição dos componentes do 2030. Isso não cabe numa tela de 5 a
  6 polegadas em pé. Proposta: manter a identidade Jurunense, os mesmos nomes, mensagens, sequência e
  atalhos (como botões), mas com layout adaptado ao POS. **Precisa do seu ok.**
- **TEF:** depende do modelo do POS e da adquirente. Os smart POS mais comuns (Gertec GPOS, PAX, Positivo/
  Ingenico, Sunmi) têm SiTef Android (m-SiTef) ou SDK próprio. O ambiente SiTef de testes continua sendo
  bloqueio, como no desktop.
- **Certificado A1/CSC da 535 em homologação:** mesmo bloqueio do desktop.
- **Licença:** confirmar com a TOTVS se o uso da gravação direta no Oracle por um serviço muda algo na
  validação jurídica já pendente.

## 8. Etapas sugeridas

| # | Etapa | Depende de |
|---|---|---|
| 1 | Refatorar: tirar a impressão do `TServicoVendaBalcao`, descer regras do Fechamento/Principal/VA para serviços, `Conexoes` sem VCL | — |
| 2 | Projeto `PDV2030Api` com Horse: terminal, login, produtos, venda, finalizar com pagamento em dinheiro | 1 |
| 3 | NFC-e no servidor + DANFE em JSON/ESC-POS | 2, certificado 535 |
| 4 | App FMX Android: login, venda, fechamento em dinheiro, impressão na térmica | 2, modelo do POS |
| 5 | PIX (Payment Hub) no app | 4, credenciais Hub |
| 6 | Cartão pelo SDK do POS (m-SiTef ou adquirente) | 4, ambiente SiTef |
| 7 | Sangria, suprimento, fim do dia, W, reimpressão/cancelamento | 2 |
| 8 | Venda assistida no app | 2 |
| 9 | Piloto em homologação com 1 POS | todas |

A etapa 1 também melhora o PDV desktop. As etapas 2 e 3 dá para começar sem o POS em mãos (testando com
Postman). Para a etapa 4 é preciso saber **qual smart POS** a Jurunense vai usar.

## Fontes

- [Integração com CliSiTef Android (Fiserv)](https://docs.apis-fiserv.com/latam/docs/integracao-com-clisitef-android)
- [CliSiTef Android em terminais APOS (Fiserv)](https://docs.apis-fiserv.com/latam/lang-pt_BR/docs/integracao-com-clisitef-android-integration-with-apos-termin)
- [Guia m-SiTef no Android (fórum ACBr)](https://www.projetoacbr.com.br/forum/topic/87613-sitef-guia-para-integra%C3%A7%C3%A3o-com-m-sitef-no-android/)
- [FireMonkey com smart POS Android (fórum ACBr)](https://www.projetoacbr.com.br/forum/topic/75910-firemonkey-com-smartpos-maquineta-android-cielo-rede-stone-rede-pagseguro-ou-outras-formas/)
- [Impressão de NFC-e em Windows e Android (fórum ACBr)](https://www.projetoacbr.com.br/forum/topic/78350-impress%C3%A3o-de-nfc-e-em-windows-e-android/)
