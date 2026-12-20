# Autosserviço Jurunense

Módulo de totem, no mesmo desenho do SmartPOS: o caixa fica no equipamento (SQLite + tela) e a API
Delphi da loja é a ponte para o WinThor, a SEFAZ e o Payment Hub.

A tela segue os protótipos em `template/` (vertical 1080×1920 e horizontal). O hosting é o programa
Rust `autosservico`.

```
Totem (navegador)  →  autosservico.exe :9100  →  SQLite dados/autosservico.db
                              ↓ modo loja
                       PDV2030Api :9000  →  WinThor / SEFAZ / Payment Hub
```

## Como rodar (demonstração)

Precisa do Rust (`rustc` / `cargo`).

```bat
cd autoservico
cargo run
```

Abra `http://127.0.0.1:9100`. Use o **Simulador de equipamentos** para bipar, Pix, maquininha,
impressora e gaiola.

Layout horizontal: `http://127.0.0.1:9100/?layout=horizontal`.

## Modo loja

1. Suba a API em `smartpos/api` (`smartpos/README.md`).
2. Copie `autosservico.ini.example` para `autosservico.ini` e ajuste URL, serial e caixa.
3. `Modo=loja`. Não use o caixa 802 se o PDV Windows estiver aberto.
4. `cargo run`. O totem registra, carrega o cadastro e cobra Pix no Hub.

O `.ini`, o SQLite e certificados não vão para o git.

## Testes

```bat
cargo test
```

Roteiro de tela: `docs/TESTES-FUNCIONAIS.md`.  
Análise do protótipo: `docs/ANALISE-TEMPLATE.md`.  
Etapas: `docs/DESENVOLVIMENTO.md`.
