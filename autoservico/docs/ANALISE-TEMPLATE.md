# Análise do protótipo de autosserviço

Arquivos: `template/jurunense-autosservico-vertical.html` (totem 1080×1920) e
`template/jurunense-autosservico.html` (layout horizontal). Os dois são o mesmo aplicativo React
empacotado; a versão vertical só muda o CSS (`#root` 1080×1920 e etapas em coluna).

## O que o protótipo é

Totem de autoatendimento da Jurunense, identidade navy `#131d52`, azul `#0e32c8` e vermelho `#fe3b1f`.
O cliente faz a compra sozinho:

1. Tela inicial: “Compre rápido, sem fila.” / “Toque para começar”.
2. Escanear: leitor de código de barras, carrinho, quantidade, remover, total.
3. Pagar: Pix, cartão de débito, crédito parcelado, carteira digital.
4. Cupom: comprovante com código `ZN-{filial}-{numero}` e QR.
5. Retirar: “GAIOLA 01”, cupom vale uma vez.
6. Encerrar: “Obrigado pela compra!”

Ajuda: **Chamar atendente**. Ociosidade no carrinho e no pagamento
cancela a compra depois do aviso. Sem formas liberadas: “Este totem está sem formas de pagamento…”.

O HTML sozinho é demonstração: Pix confirma sozinho, maquininha é simulada, o catálogo vinha de uma
API de demonstração (`produtos`, estoque, cupom da gaiola). Sem essa API a tela abre, mas o fluxo real
precisa do hosting.

## Relação com o SmartPOS

O SmartPOS (`smartpos/`) já é um caixa: SQLite local, carga Oracle pela API Delphi, NFC-e, fila
`_EVENTOS` e Payment Hub (`POST /pix/cobrancas`, `GET /pix/cobrancas/{id}`, WebSocket `/ws`).

O autosserviço reusa essa ponte. Diferenças:

| SmartPOS | Totem |
|---|---|
| Operador no caixa | Cliente sozinho depois do login do atendente; o caixa reabre com senha para cancelar, carga e logout |
| Login, sangria, venda assistida | Login na abertura; sangria e VA ficam no POS |
| Cartão Getnet no Android | Maquininha do totem ainda não ligada; Pix do Hub |
| Sem gaiola | Retirada na gaiola com cupom de uso único |
| App Kotlin | Executável Electron em tela cheia, SQLite pdv2030.db |

## O que o Electron cobre

- Serve a UI. O executável usa o layout vertical no monitor em pé e o horizontal no monitor deitado. `?layout=vertical` ou `?layout=horizontal` força um dos dois.
- Banco SQLite do totem, no mesmo papel do SQLite do POS.
- Modo loja: registro, carga, login, contexto, Hub e fila, iguais ao POS.
- Payment Hub pelo servidor (o totem não guarda senha do Hub).
- Parâmetros do WinThor na carga; menu do caixa para carga, cancelamento e logout, no padrão dos totens de autosserviço (atendente entra com senha; supervisor quando o parâmetro pede).
- Janela em tela cheia na tela configurada (padrão: tela 2). O fundo navy e as faixas ocupam 100% da largura e da altura do monitor.

