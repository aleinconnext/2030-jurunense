# PDV 2030 Jurunense no smart POS Getnet

Projeto à parte do PDV Windows. Nada em `src/` foi alterado: a API só **usa** as units de lá (domínio,
repositórios e serviços), então a regra de negócio é a mesma do caixa Windows e do 2030.

```
smartpos/
  simulador/index.html   protótipo clicável das telas (abre no navegador, sem servidor)
  api/                   webservice REST em Delphi 11 (Horse), roda no servidor da loja
  android/               app Android em Kotlin (Jetpack Compose) para o smart POS Getnet
```

## Como funciona uma venda

1. O operador entra com a matrícula e a senha do 2030. O app manda o número de série do POS, e a API abre
   o caixa daquele terminal (cada POS é um caixa, com o próprio banco Firebird no servidor).
2. Itens: bipa pelo campo, pela câmera do POS ou busca pelo nome.
3. Cliente: consumidor final ou CPF na nota.
4. Pagamento:
   - **Cartão:** o app abre o app de pagamento da Getnet (`getnet://pagamento/v3/payment`) e manda o NSU e
     a autorização para a API.
   - **PIX:** a API gera o QR pelo Payment Hub da rotina 535 e o app consulta o status a cada 3 s.
   - **Dinheiro:** com troco.
   - **Desconto e cancelamentos:** pedem a senha do supervisor quando o PARAMETRO exige, como no 2030.
5. Nota: a API grava no Firebird, emite a NFC-e (ACBr, certificado da 535), envia ao WinThor e devolve o
   DANFE pronto. O app desenha o cupom (58 mm) e imprime na térmica do POS (biblioteca PosDigital).

## 1. Simulador

Abra `smartpos/simulador/index.html` no navegador. Ele é só visual, com dados de exemplo, e mostra ao
lado as chamadas que o app faria à API.

## 2. API Delphi (`smartpos/api`)

Precisa: Delphi 11.3, ACBr e ReportBuilder (os mesmos do PDV Windows) e o
[Horse](https://github.com/HashLoad/horse).

```bat
cd smartpos\api
boss install                        :: ou: git clone https://github.com/HashLoad/horse modules\horse
compilar-api.bat                    :: gera bin\PDV2030Api.exe
copy PDV2030Api.ini.example bin\PDV2030Api.ini
```

No `PDV2030Api.ini`:
- `[Servidor] ConfigPDV`: um `PDV2030.ini` igual ao do caixa Windows (Oracle, NFC-e, VersaoRotina).
- `[Terminais]`: o número de série de cada POS e o banco Firebird do caixa dele. Prepare o banco como o de um
  caixa novo: copie o `TSD_DADOS.GDB`, ajuste o `PARAMETRO.NUMCX` e rode a carga F5.
- `[Cobrancas]`: o CODCOB de cada forma de pagamento.

Rode `bin\PDV2030Api.exe` e teste com `GET http://localhost:9000/status`.

Rotas principais (todas com `Authorization: Bearer <token>`, menos status e login):

| Etapa | Rota |
|---|---|
| Login / caixa | `POST /sessao/login`, `GET /sessao`, `POST /sessao/logout`, `POST /caixa/inicio-dia` |
| Produtos | `GET /produtos/{codigo}`, `GET /produtos?busca=` |
| Venda | `POST /vendas`, `GET/DELETE /vendas/atual`, `POST /vendas/atual/itens`, `PUT/DELETE /vendas/atual/itens/{seq}` |
| Cliente e desconto | `PUT /vendas/atual/consumidor`, `POST /vendas/atual/desconto` |
| Pagamento | `POST /vendas/atual/pagamentos`, `POST/GET /vendas/atual/pix` |
| Nota | `POST /vendas/atual/finalizar`, `GET /nfce/ultima` |
| Caixa | `POST /caixa/sangria`, `/caixa/suprimento`, `/caixa/validar-notas` |
| Venda assistida | `GET /va/pedidos`, `GET /va/pedidos/{n}`, `POST /va/pedidos/{n}/faturar` |

Quando a API pede a senha do supervisor, ela responde `403`, e o app repete a chamada com
`"supervisor": {"matricula": 123, "senha": "..."}` no corpo.

## 3. App Android (`smartpos/android`)

Abra a pasta `smartpos/android` no Android Studio. Ele tem duas variantes (Build Variants):

- **simuladoDebug:** roda no emulador do Android Studio ou em qualquer celular. O cartão é aprovado
  num diálogo e o cupom aparece na tela. No emulador, o servidor do seu PC é `http://10.0.2.2:9000`.
- **getnetDebug:** para o POS da Getnet. Copie a `libposdigital-*.aar` do portal de desenvolvedores da
  Getnet para `android/app/libs/` (não vai para o git). O POS precisa ter o app de pagamento da Getnet.

O endereço da API e o número de série ficam na tela **Configurar** do login.

## Arquitetura com vários POS na loja

A ideia é repetir o que já funciona hoje com vários caixas Windows. Cada POS é um caixa do 2030, e o servidor da loja faz o papel do PC de cada caixa.

```
POS 1 ─┐                          ┌─ CX801.GDB (PARAMETRO NUMCX 801) ─┐
POS 2 ─┼─ Wi-Fi da loja ─ PDV2030Api ─┼─ CX802.GDB (PARAMETRO NUMCX 802) ─┼─ Oracle WinThor
POS 3 ─┘   (HTTP, LAN)    (servidor)  └─ CX803.GDB (PARAMETRO NUMCX 803) ─┘   (quando online)
```

- **Um caixa por terminal.** O `[Terminais]` do `PDV2030Api.ini` liga o número de série do POS (o que o `getinfos` da Getnet devolve) a um GDB próprio. Cada GDB tem seu PARAMETRO (NUMCX, NUMCXFISCAL, PROXNUMAUX) e seu PCCAIXA no WinThor, igual a um caixa Windows. Os GDBs saem da mesma carga F5 de hoje.
- **Sem colisão de numeração.** A API recusa iniciar se dois terminais apontarem para o mesmo GDB. Também recusa o login (409) se o mesmo NUMCX já estiver aberto em outro POS. A série da NFC-e é o NUMCXFISCAL de cada GDB: a `Serie` do `[NFCe]` do .ini é ignorada no servidor, porque é comum a todos os POS.
- **Cadastro do terminal.** Um POS novo só entra depois que o suporte põe o número de série dele no `[Terminais]`. O número de série vem do aparelho, então não precisa de código de pareamento. Se depois quiser trocar o POS de caixa sem editar o .ini, dá para pôr uma tela de pareamento na API.
- **Sessão por terminal.** Cada POS tem sua sessão, com conexões próprias ao GDB e ao Oracle. As requisições do mesmo POS rodam uma de cada vez, e os POS diferentes rodam em paralelo. Um login novo no mesmo POS derruba a sessão anterior.
- **Envio ao WinThor.**
  - Cada venda é gravada primeiro no GDB do caixa e enviada ao Oracle logo em seguida, com o mesmo código do PDV (`TServicoVendaBalcao`).
  - Os números do Oracle (PROXNUMTRANS, PROXNUMCAR) são reservados com `SELECT ... FOR UPDATE` dentro da transação. Assim, dois POS enviando juntos esperam um pelo outro e não pegam o mesmo número, como já acontece com vários caixas Windows.
  - O reenvio automático (o "W") roda no servidor a cada 5 minutos, um terminal de cada vez.
- **Queda de rede.**
  - *Internet ou WinThor fora:* o POS continua vendendo. A venda fica no GDB e a NFC-e sai pelo servidor (em contingência, se a SEFAZ estiver fora, como no PDV). O reenvio automático manda tudo quando o Oracle voltar.
  - *Wi-Fi da loja ou o servidor fora:* o POS vende sozinho, pelo SQLite (veja abaixo), com NFC-e em contingência emitida no próprio POS. Mesmo assim, o servidor deve ficar num PC com nobreak e IP fixo, e o Wi-Fi precisa cobrir a área dos POS.
- **DLLs.** A API usa o mesmo esquema do PDV (`fix/oracle-vendorlib-deploy`): Instant Client e fbclient.dll 32-bit na pasta do exe. O `compilar-api.bat` copia as DLLs do `bin\` do PDV.

## SQLite no POS e venda off-line

O POS guarda um espelho do GDB do seu caixa num SQLite (`pdv2030.db`), com os mesmos nomes de tabela e de coluna do Firebird. Assim a venda off-line vira NFSAID, SAIDAI e CRECEBER iguais às do PDV.

- **Carga de dados (o F5 do POS).** No menu, *Carga de dados* chama `POST /sync/carga`: o servidor roda a mesma importação do F5 (`TRepoImportacao`, depois do `ExportarCaixa`) no GDB do caixa. Depois o app baixa só as tabelas que o POS usa (`GET /sync/schema` e `GET /sync/tabelas/{tabela}`, em páginas de 3.000): PARAMETRO (sem o certificado), PRODUTO, EMBALAGEM, ESTOQUE da filial, TABPR da região, TRIBUTACAO, CLIENTE, COBRANCA, PLANOPAGTO e EMPREGADO. NFSAID, SAIDAI e CRECEBER vêm só com a estrutura. Cada tabela entra numa cópia e só troca no fim, então uma carga interrompida não estraga a anterior.
- **Senhas.** A senha do operador não sai do servidor. O EMPREGADO do POS recebe um hash SHA-256 de `serial|codfunc|SENHA`, que só serve naquele aparelho.
- **Contexto fiscal.** `GET /sync/contexto` manda o emitente, o CSC, as URLs da SEFAZ-PA e o certificado A1 da 535. O app importa o certificado no Android Keystore e apaga o .pfx e a senha logo depois. A resposta traz um QR Code de teste calculado pelo ACBr, que o app confere com o seu.
- **Venda sem servidor.** Quando o servidor não responde, o app pergunta se quer seguir off-line. A venda usa as mesmas regras de preço e tributação do PDV, e a NFC-e 4.00 sai em contingência off-line (tpEmis 9), assinada no POS. O XML foi validado contra o XSD oficial (nfe_v4.00) e a assinatura conferida nos testes. O cupom sai com "EMITIDA EM CONTINGÊNCIA".
- **Fila de envio.** Cada venda off-line fica na tabela `_FILA`. Quando a rede volta (ao abrir uma venda nova ou pelo bloco *Vendas off-line*), o app manda as vendas em ordem para `POST /sync/vendas`. O servidor grava no GDB com o mesmo número de nota, transmite o XML do POS sem mexer (o ACBr não reassina), e envia ao WinThor. A rota é idempotente: reenviar a mesma nota não duplica.
- **Numeração.** O POS usa o PROXNUMAUX do seu caixa. Enquanto há fila, ele fica com o maior entre o local e o do servidor. A venda nova no servidor só abre com a fila vazia.

### Modo demonstração

Na tela de login, *Testar em modo demonstração (sem servidor)* cria um banco à parte (`pdv2030-demo.db`) com 10 produtos de exemplo (código de barras 7896005800012, por exemplo). Operador **1**, senha **1**; supervisor **2**, senha **2**. A NFC-e é de homologação, assinada com uma chave de teste, e o cupom sai com "DEMONSTRAÇÃO - SEM VALOR FISCAL". Nada vai para o servidor.

### APK de teste

O GitHub Actions (`.github/workflows/smartpos-apk.yml`) compila a variante simulado a cada push nesta branch e publica o APK em [smartpos-apk](https://github.com/aleinconnext/2030-jurunense/releases/download/smartpos-apk/pdv-smartpos-simulado.apk).

## O que ainda falta

- **Compilação:** nada foi compilado ainda. Este ambiente não tem Delphi nem o Android SDK. A primeira
  compilação no seu PC pode apontar ajustes pequenos.
- **TEF:** os dados do cartão da Getnet (NSU, autorização, bandeira) chegam à API, mas ainda não são
  gravados no CRECEBER nem no grupo de cartão da NFC-e. É a mesma pendência do SiTef no PDV Windows.
- **Venda assistida:** pedidos com retirada imediata a conferir ou sem lote continuam no caixa Windows.
  A conferência (V) e a escolha de lote (T) ainda não têm tela no POS.
- **2ª via:** só a última nota da sessão. A reimpressão de qualquer nota (pelo XML) é o próximo passo.
- **Rede:** a API está em http na rede da loja. Para produção, use https.
- **Vendas off-line no WinThor:** o envio ao Oracle reaproveita o código do PDV. Ele grava TIPOEMISSAO '1', e PCMEIOSPAGTO e PCDETALHECUPOM ficam com a data do envio, não a da venda. O reenvio automático (W) só olha as notas do dia.
- **Off-line no POS:** sangria, suprimento, PIX e venda assistida precisam do servidor.
