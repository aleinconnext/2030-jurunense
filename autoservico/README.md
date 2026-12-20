# Autosserviço Jurunense

Módulo de totem, no mesmo desenho do SmartPOS: o caixa fica no equipamento (SQLite + tela) e a API
Delphi da loja é a ponte para o WinThor, a SEFAZ e o Payment Hub.

O programa Electron em `electron/` abre em **tela cheia**. No PC de teste a tela 2 já está na vertical
(`Tela=2` no `.ini`). O layout e o fluxo seguem `template/jurunense-autosservico-vertical.html`.

```
Totem (janela tela cheia)  →  Electron :9100  →  SQLite dados/pdv2030.db
                                      ↓ modo loja
                               PDV2030Api :9000  →  WinThor / SEFAZ / Payment Hub
```

O banco local segue o POS Android: `pdv2030.db`, `_CONFIG`, `_EVENTOS`, numeração em `PARAMETRO`.
No modo loja o totem registra, carrega o cadastro, abre o caixa, cobra Pix no Hub (HTTP e WebSocket),
emite NFC-e com o A1 da rotina 535 e sincroniza a fila.

Sangria, suprimento, venda assistida e login de operador ficam no POS de balcão; o totem não usa.

## Como rodar (demonstração)

Precisa do Node.js 22 e do npm.

```bat
cd autoservico\electron
npm install
npm test
npm run rebuild
npm start
```

A janela abre em tela cheia na tela configurada. Use o **Simulador de equipamentos** para bipar, Pix,
maquininha, impressora e gaiola. O leitor de código de barras (teclado) também funciona na tela de
escaneamento.

Layout horizontal: acrescente `?layout=horizontal` só se abrir no navegador. O executável usa o layout
vertical do totem.

`TelaCheia=N` no `.ini` deixa a janela com borda, para depurar.

`npm run rebuild` recompila o SQLite para o Electron. Rode de novo se o `npm start` reclamar do módulo nativo.

## Modo loja

1. Suba a API em `smartpos/api` (`smartpos/README.md`).
2. Copie `electron/autosservico.ini.example` para `electron/autosservico.ini` e ajuste URL, serial e caixa.
3. `Modo=loja`. Não use o caixa 802 se o PDV Windows estiver aberto.
4. `npm start`. O totem registra, carrega, abre o caixa e cobra Pix no Hub.

O `.ini`, o SQLite e certificados não vão para o git. O A1 fica só na memória.

## Testes

```bat
cd autoservico\electron
npm test
```

Roteiro de tela: `docs/TESTES-FUNCIONAIS.md`.  
Análise do protótipo: `docs/ANALISE-TEMPLATE.md`.  
Etapas: `docs/DESENVOLVIMENTO.md`.
