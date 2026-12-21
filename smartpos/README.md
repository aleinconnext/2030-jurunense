# PDV 2030 Jurunense no smart POS Getnet

Projeto à parte do PDV Windows. A API **usa** as units de `src/` (domínio, repositórios e serviços).
O cartão Getnet grava NSU/autorização nesses repositórios; no caixa Windows o TEF continua no SiTef.

```
smartpos/
  simulador/index.html   protótipo clicável das telas (abre no navegador, sem servidor)
  api/                   webservice REST em Delphi 11 (Horse): ponte entre os POS e o WinThor, a SEFAZ e o Hub
  android/               app Android em Kotlin (Jetpack Compose): o caixa, com SQLite próprio
```

## Arquitetura: cada POS é um caixa, o servidor é só a ponte

```
POS 801 (SQLite) ─┐                                   ┌─ Oracle WinThor (PCNFSAID, PCPEDC, PCCAIXA…)
POS 802 (SQLite) ─┼─ Wi-Fi ─ PDV2030Api (sem banco) ──┼─ SEFAZ-PA (NFC-e, certificado da 535)
POS 803 (SQLite) ─┘          pool de conexões Oracle  └─ Payment Hub (PIX)
```

- **O banco fica no POS.** Cada POS tem um SQLite (`pdv2030.db`) com as tabelas e colunas do Firebird do
  caixa Windows: PARAMETRO, PRODUTO, EMBALAGEM, ESTOQUE, TABPR, TRIBUTACAO, CLIENTE, COBRANCA, PLANOPAGTO,
  EMPREGADO, NFSAID, SAIDAI, CRECEBER e PCDETALHECUPOM. A venda, o login do operador, a sangria, o
  suprimento e a numeração (PROXNUMAUX, PROXNUMCOO) acontecem ali, com ou sem rede.
- **O servidor não tem banco nem sessão.** Ele não guarda nada entre uma chamada e outra. Cada requisição
  pega uma conexão Oracle do pool (`ConexoesOracle`) e devolve no fim. Reiniciar o servidor não derruba
  nenhum POS. Vários POS chamam ao mesmo tempo sem disputar arquivo, porque não existe GDB no servidor.
- **Banco de passagem.** Para reaproveitar o código do PDV sem mexer em `src/`, cada requisição monta um
  SQLite em memória com as linhas que o POS mandou e chama os mesmos repositórios do caixa Windows
  (`TRepoVendaWinThor.Enviar`, `TRepoExportacao`, `TRepoCaixa`, `TRepoImportacao`). Esse banco some no fim
  da requisição.
- **Um caixa por POS, sem conflito.** O vínculo do aparelho (QR ou `[Terminais]` do `PDV2030.ini`) liga o número de série do POS a
  `NUMCAIXA;NUMCXFISCAL;CODFILIAL`. O servidor não inicia se dois terminais repetirem o caixa ou a série.
  Cada POS numera só a sua série da NFC-e, então dois POS nunca pegam o mesmo número. No WinThor, os
  números (PROXNUMTRANS, PROXNUMCAR) são reservados com `SELECT ... FOR UPDATE` dentro da transação, como
  já acontece com vários caixas Windows.
- **Registro do aparelho.** Na tela *Configurar*, o técnico põe o endereço do servidor, o número de série e
  a chave (se o .ini tiver `ChaveRegistro`). O app chama `POST /dispositivo/registro` e recebe um token
  assinado (HMAC com o `Segredo`, vale 30 dias, o app renova sozinho). O operador não faz login no servidor.

## Como funciona uma venda

1. **Login no POS.** Matrícula e senha do 2030 (a senha pode ser alfanumérica, como no `edSENHA` do
   frm00002), conferidas no EMPREGADO da carga (hash de `serial|codfunc|SENHA`, a senha em texto não
   sai do servidor). Grava PARAMETRO.CODFUNC/DTINICIO e põe a abertura do caixa na fila (PCCAIXA no WinThor).
2. **Itens, cliente e pagamento** no SQLite, com as regras do PDV: preço da região, fração, venda proibida,
   supervisor para desconto e cancelamento, troco só no dinheiro. Cartão pelo app de pagamento da Getnet;
   PIX e as outras carteiras digitais pelo servidor (Payment Hub da 535). O Hub não avisa sozinho: a API
   consulta o status e empurra a confirmação no WebSocket `GET /ws` (token do aparelho). O POS aplica o
   pagamento quando chega `{"tipo":"pagamento","status":"aprovado",...}`. Se o canal cair, volta a
   consultar `GET /pix/cobrancas/{id}`.
3. **NFC-e.** O POS numera (PROXNUMAUX), monta e assina a nota com o certificado A1 da carga e manda ao
   servidor (`POST /nfce/autorizar`), que transmite com o ACBr.
   - *Autorizada:* imprime com o protocolo.
   - *Rejeitada:* a venda continua aberta e o número não é usado.
   - *Sem resposta* (Wi-Fi, servidor ou SEFAZ fora): o POS emite em contingência off-line (tpEmis 9) e
     imprime com "EMITIDA EM CONTINGÊNCIA". Quando a fila sobe, o servidor consulta a chave normal; se ela
     chegou a ser autorizada, cancela antes de transmitir a contingência.
4. **Gravação.** NFSAID, SAIDAI e CRECEBER no SQLite e um evento na fila `_EVENTOS`, na mesma transação.

## Fila de eventos (POS → WinThor)

Vendas, sangrias, suprimentos, aberturas e fechamentos entram na tabela `_EVENTOS` do POS. O
`Sincronizador` manda em ordem, em lotes de 20, para `POST /sync/eventos`, depois de cada venda, ao abrir o
menu e no bloco *Fila do servidor*.

- **Idempotente.** Cada evento tem um id (`venda-FILIAL-SERIE-NUMNOTA`). Se a rede cair antes da resposta e
  o POS mandar de novo, o servidor vê que a nota já está no WinThor e não duplica.
- **Em ordem.** O servidor para no primeiro evento que não passar. SEFAZ ou WinThor fora fica pendente e
  vai na próxima vez; recusa de regra fica com erro e a mensagem aparece no POS.
- **Venda:** o servidor transmite a contingência (se precisar), monta o banco de passagem com a venda e os
  cadastros usados nela, e grava no Oracle numa transação: `TRepoVendaWinThor.Enviar`, PCMEIOSPAGTO e
  PCDETALHECUPOM, com as datas da venda.
- **Sangria e suprimento:** PCDETALHECUPOM (A/U) e o "Comprovante Nao Fiscal" no PCMEIOSPAGTO, pelo
  `TRepoExportacao.ExportarSangriaSuprimento`.
- **Abertura e fechamento:** `TRepoCaixa.AtualizarPCCAIXA`.

## Carga de dados (o F5 do POS)

*Carga de dados* no menu (ou a primeira carga, no login de um POS novo) segue o F5 do PDV Windows: não
recopia o cadastro inteiro só porque o POS é novo. O servidor ativa a carga do dia se
`DATAHORAULTIMACARGA` for anterior a hoje e importa só os flags `ATUALIZA*` pendentes. No mesmo dia, se
não houver pendência, o POS pergunta e abre a escolha de grupos (clientes, produtos, preços, empregados,
planos/formas, fiscal ou completa), como `uPDV.UI.EscolherCarga`.

1. `POST /carga/plano`: o servidor olha os flags do PCCAIXA deste caixa e as datas da última carga que o POS
   mandou, e devolve as etapas. Os SELECTs são os mesmos do F5 (`TRepoImportacao`). Com
   `[Carga] LimiteRegistros` no `PDV2030.ini` vale para o totem e para o POS. Com valor > 0 (só teste local/homologação), cada tabela devolve no máximo essa quantidade de linhas. Na produção o limite fica em `0`.
   Em EMPREGADO o corte ordena primeiro o operador de caixa (CODFUNC > 0), senão o UNION devolvia só vendedor sem senha.
   Produto, preço, estoque e embalagem ficam nos mesmos códigos vendáveis. Formas, planos e tributação vão inteiros, para o PIX e o cartão existirem no caixa.
2. `POST /carga/pagina`: páginas das tabelas (ROW_NUMBER no Oracle). Na carga completa de uma tabela, cada
   uma entra numa cópia e só troca no fim, então uma carga interrompida não estraga a anterior. Na
   incremental, só o que mudou (e as exclusões).
3. `POST /carga/confirmar`: baixa os flags do PCCAIXA e devolve as datas novas (ULTIMAATU*).
   Data inválida no WinThor (ano fora do `TDateTime`) vai como nula e não aborta a carga.
   No SQLite de passagem o FireDAC lê data no formato `DateTime`: o `CURRENT_DATE` do
   `ConfirmaAtualizacao` grava o serial (ex.: 46376) e o formato `String` estourava na confirmação.
4. `GET /contexto`: PARAMETRO do caixa, dados do emitente, CSC, URLs da SEFAZ-PA e o certificado A1 da 535.
   O app importa o certificado no Android Keystore e apaga o .pfx e a senha logo depois.

## Rotas da API

| Uso | Rota |
|---|---|
| Sem token | `GET /status`, `POST /dispositivo/registro` |
| Contexto e carga | `GET /contexto`, `POST /carga/plano`, `/carga/pagina`, `/carga/confirmar` |
| NFC-e | `POST /nfce/autorizar`, `/nfce/consultar`, `/nfce/cancelar` |
| Fila | `POST /sync/eventos` |
| PIX / Hub | `POST /pix/cobrancas`, `GET /pix/cobrancas/{id}`, WebSocket `/ws` |
| WebSocket | `GET /ws` com `Authorization: Bearer <token>` (ou `?token=`). Avisa `tipo=pagamento` quando o Hub confirma PIX, cartão ou outra carteira. O POS mantém um canal só: retorno de um socket já cancelado não abre outro, senão o caixa conectava e desconectava a cada 3 segundos. |
| Venda assistida | `GET /va/pedidos?codfunc=`, `GET /va/pedidos/{n}`, `POST /va/pedidos/{n}/faturar` |

Todas, menos as duas primeiras e o handshake do `/ws` (o token vai no cabeçalho ou na query), com `Authorization: Bearer <token>`. Erros: 401 token vencido (o app
registra de novo), 403 aparelho fora do `[Terminais]`, 422 regra de negócio, com `{"erro": "..."}`.

## Como rodar

### API Delphi (`smartpos/api`)

Precisa: Delphi 11.3, ACBr (os mesmos do PDV Windows) e o [Horse](https://github.com/HashLoad/horse).

```bat
cd smartpos\api
boss install                        :: ou: git clone https://github.com/HashLoad/horse modules\horse
compilar-api.bat                    :: gera bin\PDV2030Api.exe e copia as DLLs do Oracle do bin\ do PDV
copy PDV2030.ini.example bin\PDV2030.ini
copy PDV2030Api.ini.example bin\PDV2030Api.ini
```

No `PDV2030.ini` fica tudo o que a API precisa: `[Oracle]`, `[NFCe]`, `[Servidor]` (`Porta` e `Segredo`),
`[Cobrancas]` e `[Carga]`. O `PDV2030Api.ini` fica só com o `[ParametroCaixa]` (`TIPOIMP`, `CODBANCO`,
`SENHASANGSUPR`, `VALORMAIORSANGRIA`). A lista de caixas do `/setup` vem do PCCAIXA e o vínculo do
aparelho vai para `PDV2030Api.vinculos.json`.
A cada início, e de novo ao montar o QR, a API lê o IPv4 atual da máquina e grava esse endereço
em `http://IP:Porta` dentro do QR de `/setup`.

O painel `/setup` é um app React com [shadcn/ui](https://ui.shadcn.com/) em `smartpos/setup-ui`.
O build vai para `smartpos/api/www` e a API Horse serve esses arquivos. Para gerar de novo:

```bat
cd smartpos\setup-ui
npm install
npm run build
```

`compilar-api.bat` também roda esse build quando o `node_modules` já existe.

Rode `bin\PDV2030Api.exe` e teste `GET http://localhost:9000/status`. Abra **`http://IP:9000/setup`**
no PC, no tablet ou no celular: o painel empilha a lista de caixas em cartões abaixo de 768 px.
O cabeçalho usa a logo Jurunense e os ícones Lucide.
Login com usuário/senha do WinThor (permissão na **rotina 551** via rotina 530 / `PCCONTRO`), escolha a
filial e gerencie os caixas do **PCCAIXA** daquela loja. A tela tem pesquisa e filtros com autocomplete. Ao editar um
caixa, o formulário traz todos os campos do PCCAIXA em abas com ícone (identificacao, documento, equipamento, TEF, carga e ECF), com o controle certo de cada campo (data, numero, Sim/Nao e listas); **Salvar** grava no WinThor. Em cada filial há **Rotina 535**, só leitura: emitente, certificado A1/CSC e Payment Hub. Senha, CSC, client secret e o arquivo do certificado não aparecem. As acoes mostram um aviso de carregamento enquanto esperam a API. Liberar/bloquear,
desvincular aparelho e o QR continuam no POS.
O código é uma connection string (`pdv2030://conectar?url=...&numcx=...&sig=...`): o POS lê, valida a
assinatura HMAC e se registra sozinho. Persistência do POS: `PDV2030Api.caixas.json` (liberado/bloqueado)
e `PDV2030Api.vinculos.json`.

### App Android (`smartpos/android`)

Abra a pasta `smartpos/android` no Android Studio. O visual segue o autosserviço Electron
(`autoservico/electron/renderer/app.css`): fundo navy, faixas azul e vermelha, fonte Montserrat,
botão branco, cartão branco e etapas em pílula. Duas variantes:

- **simuladoDebug:** emulador, celular ou Sunmi sem o app Pagamento da Getnet. Venda, carga, NFC-e, PIX e
  sincronização usam a API da loja e o SQLite `pdv2030.db`. No Sunmi (serviço `woyou.aidlservice.jiuiv5`)
  a bobina imprime o DANFE da NFC-e depois que o pagamento é confirmado. Cartão Getnet recusa neste
  flavor. O botão **Câmera** da venda abre a câmera traseira e lê código de barras ou QR do produto.
  Na abertura, o app pede as permissões que ainda faltam. Em **Configurar → Ler QR**, a câmera em retrato lê o QR do `/setup` (a connection string
  `pdv2030://conectar?...`); no emulador a URL da LAN vira `http://10.0.2.2:9000`. Sem câmera: **Colar texto do QR**.
  Depois de atualizar a API, abra de novo o QR no `/setup`: o desenho antigo saía vazio.
- **getnetDebug:** POS da Getnet. Copie a AAR PosDigital (`posdigital-*.aar` ou `libposdigital-*.aar`)
  para `android/app/libs/` (não vai para o git). Em **Configurar → Ler QR**, tenta a câmera PosDigital e,
  se falhar, o ZXing. Cartão de crédito/débito pelo deeplink `getnet://pagamento/v3/payment` (parâmetros
  no Bundle, `callerId` UUID, valor com 12 dígitos). Crédito à vista não manda `creditType`; parcelado
  lojista manda `creditMerchant` e `installments`. O serial do terminal vem de `getnet://pagamento/v1/getinfos`
  (`numserie`). NSU, autorização e bandeira entram na NFC-e (grupo `card`, CNPJ Getnet) e no WinThor
  (`PCPREST.NSUTEF` / `CODAUTORIZACAOTEF`). Com o pagamento confirmado o POS emite a NFC-e e imprime o
  cupom: PosDigital no Getnet (`init`, `setGray(5)`, `addImageBitmap`, `print` / `printAndRemovePaper`)
  ou a impressora Sunmi quando o PosDigital não está no aparelho.
  O app Pagamento continua imprimindo as vias do cartão (`allowPrintCurrentTransaction=false`).
  No PDV Windows o TEF continua no SiTef.
  O repositório `Getnet-Brasil/app-test-sdk-android` é o SDK da Plataforma Digital (e-commerce:
  `getnetpd.aar`) e não entra no POS.

### Operação

O POS não entra em modo de exemplo. Sem QR/registro, o login pede a configuração. Login e venda usam
os cadastros da carga (matrícula e senha do 2030). PIX vai ao Payment Hub pela API. A NFC-e é assinada
com o certificado A1 da rotina 535 trazido pela carga.

### APK de teste

O GitHub Actions (`.github/workflows/smartpos-apk.yml`) compila a variante simulado a cada push nesta
branch e publica em [smartpos-apk](https://github.com/aleinconnext/2030-jurunense/releases/download/smartpos-apk/pdv-smartpos-simulado.apk).

## Riscos e o que conferir no primeiro teste

- **Compilação da API:** este ambiente não tem Delphi. Conferir os nomes da API do ACBr usados na
  transmissão, consulta e cancelamento (`TpEmisToStr`, `Consulta.Protocolo`, `EnvEvento`), os tipos do
  FireDAC no SQLite em memória e o savepoint das transações aninhadas do `TRepoVendaWinThor`.
- **Carga paginada:** o ROW_NUMBER roda sobre dados vivos. Uma alteração no WinThor no meio da carga pode
  pular ou repetir uma linha; a próxima carga normal corrige.
- **PCDETALHECUPOM da venda:** como no Windows, a linha com COO 0 entra uma vez por cobrança por dia.
- **Sangria:** o POS não confere o saldo do caixa antes da retirada.
- **Cancelamento de venda já no WinThor** não existe no POS (fica no caixa Windows).
- **Chave normal x contingência:** se a SEFAZ autorizou a nota normal e não respondeu, o servidor cancela a
  chave normal antes de mandar a contingência. Conferir esse caminho em homologação.
- **TEF:** no POS Getnet o cartão passa pelo app Pagamento; NSU, autorização e bandeira entram na NFC-e e no PCPREST. No PDV Windows o TEF continua no SiTef.
- **Venda assistida e PIX** precisam do servidor no ar. Retirada imediata a conferir (V) e lote (T)
  continuam no caixa Windows.
- **Rede:** a API está em http na rede da loja. Para produção, use https.
