# Passo a passo de desenvolvimento do módulo de autosserviço

Cada etapa abaixo entrega código, teste e tela conferida. Escrita no Firebird/Oracle e execução do
`PDV2030.exe` continuam dependendo de autorização. A API Delphi (`PDV2030Api`) só entra no modo loja.

## Etapa 1 — Executável e tela do totem

1. Instalar Node.js no PC do totem.
2. `cd autoservico\electron`, `npm install`, `npm run rebuild` e `npm start`.
3. A janela abre em tela cheia na tela 2 (vertical). `Tela` e `TelaCheia` ficam no `.ini`.
4. Conferir início, escanear, pagar, cupom e gaiola com o simulador.

Pronto quando o fluxo da demonstração fecha sem a API.

## Etapa 2 — Catálogo e regras da venda

1. Bipar EAN ou código interno.
2. Recusar produto inexistente, venda proibida, combustível/lubrificante e estoque insuficiente.
3. Somar quantidade no mesmo item; estoque baixa ao finalizar.

Pronto quando `npm test` passa nos casos de produto e estoque.

## Etapa 3 — Payment Hub

1. Copiar `autosservico.ini.example` para `autosservico.ini`.
2. `Modo=loja`, URL da API, serial do totem e caixa no PCCAIXA (não use 802 se o PDV Windows estiver aberto).
3. Subir `PDV2030Api` e registrar o totem (serial ou QR de `/setup`).
4. Carga (`POST /totem/carga` ou a preparação automática).
5. Pix e carteira digital chamam `POST /pix/cobrancas`; o totem consulta `GET /pix/cobrancas/{id}` até `aprovado`.
6. NSU e transação entram no pagamento, como no POS (`NUMTRANSPAGDIGITAL` / `NSUPAGDIGITAL`).

Pronto quando o QR do Hub aparece e a compra só fecha depois de `aprovado`. Sem credencial na 535 a API
devolve a mensagem da rotina.

## Etapa 4 — Cartão

No protótipo a maquininha é um passo da tela. No Electron, débito e crédito aprovam no simulador.
A integração com o pinpad do totem (Getnet ou o TEF da loja) entra depois, gravando NSU/autorização
no mesmo JSON da venda.

## Etapa 5 — NFC-e, SQLite e WinThor

O banco é `dados/pdv2030.db`, no mesmo desenho do POS Android (`_CONFIG`, `_EVENTOS`, PARAMETRO).
No modo loja o totem aplica a `estrutura` do `/contexto`, guarda o A1 só na memória, monta e assina
a NFC-e 4.00, tenta `/nfce/autorizar` e, sem resposta, emite em contingência (`tpEmis` 9). A venda,
a abertura do caixa e a fila `_EVENTOS` sobem em `POST /sync/eventos`. Token vencido (401) registra
de novo. O Pix do Hub também chega pelo WebSocket `/ws`.

## Etapa 6 — Gaiola e impressora

Cupom `ZN-…` de uso único. Impressora e trava da gaiola no equipamento real substituem o simulador.

## Etapa 7 — Piloto

Um totem, um caixa PCCAIXA próprio, homologação BDTESTE, conferir PCNFSAID/PCMOV depois da fila.
