# PIX / Payment Hub (rotina 535) — BIN 39.00.00.048

Especificação extraída de `docs/39.00.00.048_PCINF2030MG/PCINF2030MG.BIN`.
O v36 (`docs/Rotina2030_v36-main`) **não** contém o Hub; para esta feature o BIN 39 é a referência.

## O que a rotina 535 é (e não é)

A 535 **não** configura impressora fiscal. No 2030 ela é a origem de:

- Cadastro da filial (CGC, IE, IM, endereço, UF, CEP, CODMUN, CODPAIS, fantasia, razão)
- Certificado A1 / token CSC (`Certificado\%s_A1.pfx`, “Campos obrigatórios rotina 535!”) —
  **é esta a fonte da emissão NFC-e** (não o `.ini` `[NFCe]` Certificado/IdCSC/CSC)
- **Payment Hub** em `PCFILIAL` / `PARAMFILIAL` (e espelho local em `PARAMETRO`)

No PDV Jurunense: login/F5 chama `AtualizarCertificadoDoWinThor` (BLOB + senha decrypt + Id/Token CSC
→ `PARAMETRO`). Na emissão, o ACBr materializa `bin\Certificado\<CNPJ>_A1.pfx` e usa o CSC da 535.

Mensagens literais do BIN:

- `Filial não parametrizada para utilizar Hub de pagamentos. Configure na rotina 535.`
- `Certificado A1 não informado na rotina 535.`
- `Certificado Digital não configurado e/ou não encontrado na rotina 535.`
- Labels: `"Usuário"/"Senha"/"Acess Token URL" Rotina 535/Auto-Serviço` (+ params 4261/4262 na rotina 132)

## Campos (PARAMETRO local / PCFILIAL)

| Campo | Uso |
|-------|-----|
| `UTILIZAPAYMENTHUB` | `S` libera PIX/carteira digital |
| `HUBBASEURL` | Base da API (ex.: `https://raas.varejo.totvs.com.br/pay-hub/transacting`). No BDTESTE fica em `PARAMFILIAL`, não em `PCFILIAL` |
| `HUBUSERNAME` / `HUBPASSWORD` | OAuth (password grant; senha com `DECRYPT` no Oracle) |
| `HUBCLIENTID` / `HUBCLIENTSECRET` | OAuth client |
| `HUBTOKEN` | Token cache ou URL auxiliar |
| `HUBAPI` | Endpoint de token, se distinto da base |
| `VINCULAPAGTONFE` | `S` → no XML NFC-e o meio digital vira tag `99` + NSU |

Cobranças elegíveis: `COBRANCA.CARTEIRADIGITAL = 'S'` (ex.: `CODCOB=PIX`, `CODCOBSEFAZ=17`, `NOMECARTEIRADIGITAL=pix`).

## API (strings no BIN)

| Método | Rota |
|--------|------|
| Token | URL em `HUBTOKEN` (RAC `.../connect/token`); OAuth `grant_type=password` + user/pass/client → `access_token` |
| Carteiras | `GET api/v2/payment/link/methods/availables` (pode 404 no ambiente atual) |
| Criar link/QR | `POST api/v2/payment/link` com `amount`, `currency=BRL`, `paymentMethod`, `externalBusinessUnitId`, `externalPosId`, `externalTransactionId` (sem `.`) |
| Status | `GET api/v2/payment/link/{externalBusinessUnitId}/pos/{externalPosId}/transaction/{processorTransactionId}` |
| Estorno | `POST api/v2/payment/refund` |
| Auxiliar | `/api/pagamentopix/v1/` (`paymentLink`, `paymentInvoice/pdf`) |

Headers: `Authorization: Bearer …`, `Content-Type: application/json;charset=UTF-8`.

Status observados: `APPROVED`, `PENDING`, `CANCELLED`.  
UI: `Obtendo Qrcode…`, `\qrcode_*.png` / `data:image/png;base64`, `Aguardando confirmação pagamento`, `erro ao gerar qrcode`.

Persistência: `CRECEBER` / `PCPREST` → `NUMTRANSPAGDIGITAL`, `NSUPAGDIGITAL` (+ `PROCESSADORTRANSPAGDIGITAL` quando houver).

## Fluxo no PDV Jurunense

1. Login carrega Hub de `PARAMETRO` (e, se WinThor on-line, atualiza a partir de `PCFILIAL`).
2. Fechamento: se cobrança `CARTEIRADIGITAL=S` e `UTILIZAPAYMENTHUB=S` → modal QR + polling.
3. Só após `APPROVED` o pagamento entra na venda; grava NSU/NUMTRANS no CRECEBER.
4. NFC-e: se `VINCULAPAGTONFE=S` e há NSU digital → `tPag=99` com autorização = NSU; senão usa `CODCOBSEFAZ` (17 = PIX).
5. Cancelar fechamento com PIX já aprovado → `refund` antes de descartar.
6. Cancelar cupom já gravado com NSU digital → `refund` (serviço + repositório).

## Bloqueios

- Credenciais válidas na **535** (homologação) e rede até `HUBBASEURL`.
- Autorização do usuário para testes com escrita / `.exe`.
- Não versionar senha, token, certificado.

## Painel da API

No `/setup` da API Delphi, cada filial tem a opção **Rotina 535**. A consulta é só leitura (`GET /setup/filiais/:codigo/535`) e mostra emitente, situação do certificado A1/CSC e os campos do Payment Hub. Senha, CSC, client secret e o BLOB do certificado não saem na resposta.

## Units

- `uPDV.Servico.PaymentHub` — cliente HTTP
- `uPDV.UI.PagamentoHub` — modal QR/polling
- Campos em `uPDV.Tipos` / `uPDV.Venda`; carga em `uPDV.Repo.Parametros`
