# Autosserviço Jurunense

Módulo de totem, no mesmo desenho do SmartPOS: o caixa fica no equipamento (SQLite + tela) e a API
Delphi da loja é a ponte para o WinThor, a SEFAZ e o Payment Hub.

O programa Rust `autosservico.exe` abre em **tela cheia**. No PC de teste a tela 2 já está na vertical
(`Tela=2` no `.ini`).

```
Totem (janela tela cheia)  →  autosservico.exe :9100  →  SQLite dados/pdv2030.db
                                      ↓ modo loja
                               PDV2030Api :9000  →  WinThor / SEFAZ / Payment Hub
```

O banco local segue o POS Android: `pdv2030.db`, `_CONFIG`, `_EVENTOS`, numeração em `PARAMETRO`.
No modo loja o totem registra, carrega o cadastro, abre o caixa, cobra Pix no Hub (HTTP e WebSocket),
emite NFC-e com o A1 da rotina 535 e sincroniza a fila.

Sangria, suprimento, venda assistida e login de operador ficam no POS de balcão; o totem não usa.

## Como rodar (demonstração)

Precisa do Rust (`rustc` / `cargo`) e do Microsoft Edge WebView2.

```bat
cd autoservico
cargo run
```

A janela abre em tela cheia na tela configurada. Use o **Simulador de equipamentos** para bipar, Pix,
maquininha, impressora e gaiola. O leitor de código de barras (teclado) também funciona na tela de
escaneamento.

Layout horizontal: acrescente `?layout=horizontal` só se abrir no navegador. O executável usa o layout
vertical do totem.

`TelaCheia=N` no `.ini` deixa a janela com borda, para depurar.

## Modo loja

1. Suba a API em `smartpos/api` (`smartpos/README.md`).
2. Copie `autosservico.ini.example` para `autosservico.ini` e ajuste URL, serial e caixa.
3. `Modo=loja`. Não use o caixa 802 se o PDV Windows estiver aberto.
4. `cargo run`. O totem registra, carrega, abre o caixa e cobra Pix no Hub.

O `.ini`, o SQLite e certificados não vão para o git. O A1 fica só na memória.

## Testes

```bat
cargo test
```

Roteiro de tela: `docs/TESTES-FUNCIONAIS.md`.  
Análise do protótipo: `docs/ANALISE-TEMPLATE.md`.  
Etapas: `docs/DESENVOLVIMENTO.md`.
