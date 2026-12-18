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

## O que ainda falta

- **Compilação:** nada foi compilado ainda. Este ambiente não tem Delphi nem o Android SDK. A primeira
  compilação no seu PC pode apontar ajustes pequenos.
- **TEF:** os dados do cartão da Getnet (NSU, autorização, bandeira) chegam à API, mas ainda não são
  gravados no CRECEBER nem no grupo de cartão da NFC-e. É a mesma pendência do SiTef no PDV Windows.
- **Venda assistida:** pedidos com retirada imediata a conferir ou sem lote continuam no caixa Windows.
  A conferência (V) e a escolha de lote (T) ainda não têm tela no POS.
- **2ª via:** só a última nota da sessão. A reimpressão de qualquer nota (pelo XML) é o próximo passo.
- **Rede:** a API está em http na rede da loja. Para produção, use https.
