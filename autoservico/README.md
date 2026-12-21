# Autosserviço Jurunense

Módulo de totem, no mesmo desenho do SmartPOS: o caixa fica no equipamento (SQLite + tela) e a API
Delphi da loja é a ponte para o WinThor, a SEFAZ e o Payment Hub.

O programa Electron em `electron/` abre em **tela cheia**. O layout segue a orientação do monitor:
vertical no totem em pé e horizontal quando a tela é mais larga do que alta (`Tela=2` no `.ini`).
O fundo navy preenche o monitor inteiro, na vertical e na horizontal.

```
Totem (janela tela cheia)  →  Electron :9100  →  SQLite dados/pdv2030.db
                                      ↓ modo loja
                               PDV2030Api :9000  →  WinThor / SEFAZ / Payment Hub
```

O banco local segue o POS Android: `pdv2030.db`, `_CONFIG`, `_EVENTOS`, numeração em `PARAMETRO`.
No modo loja o totem registra o serial, carrega o cadastro, pede login do operador (hash de
`serial|matrícula|SENHA`), abre o caixa, cobra Pix no Hub (HTTP e WebSocket `/ws`), emite NFC-e com o
A1 da rotina 535 e sincroniza a fila.

O cliente bipa e paga. Enquanto o totem lê o produto, gera o Pix ou emite a nota, a tela mostra que está trabalhando. Se o cliente tocar de novo, aparece o aviso **Não precisa tocar de novo. Aguarde.** Na tela do Pix e do cartão, o totem avisa que a confirmação é automática. Se a resposta atrasar, aparece o aviso para tentar de novo ou chamar o atendente. Cancelar item ou venda, carga do dia, carga seletiva, parâmetros e logout ficam no botão **Caixa**,
com matrícula e senha do atendente. `CANCELARITEM` e `CANCELARVENDA` vêm do WinThor: `S` libera o
atendente; qualquer outro valor pede o supervisor, como no 2030. Logout pede a senha do operador e
bloqueia com venda aberta.

O cliente bipa o código de barras. Não há simulador de equipamentos. Cartão só entra quando a
maquininha do totem estiver ligada; até lá o pagamento real é o Pix do Hub.

## Instalar em um computador novo

O caminho fácil é o instalador. Ele leva o totem, o servidor da loja e as bibliotecas. No PC novo
não precisa de Node.js nem de Delphi.

1. Neste PC de desenvolvimento: `powershell -ExecutionPolicy Bypass -File autoservico\instalador\Gerar-Instalador.ps1`
2. Copie `autoservico\instalador\saida\Totem-Jurunense` para o computador novo.
3. Dê dois cliques em `INSTALAR.bat` e siga o assistente.
4. No totem, leia o QR do painel `/setup` e entre com o operador.

O passo a passo completo está em `docs/INSTALACAO.md`. A pasta `saida` não entra no git.

## Como rodar no desenvolvimento

Precisa do Node.js 22, do npm e da API `PDV2030Api` no ar.

1. Suba a API em `smartpos/api` (`smartpos/README.md`).
2. Copie `electron/autosservico.ini.example` para `electron/autosservico.ini`. Deixe `Conexao` vazio e informe o serial do totem.
3. `Modo=loja`. Não use o caixa 802 se o PDV Windows estiver aberto.
4. `cd autoservico\electron`, `npm install`, `npm run rebuild` e `npm start`.
5. Na primeira vez o totem pede o QR do caixa. No PC da loja abra `http://IP:9000/setup`, libere o caixa e mostre o QR. Passe o QR no leitor ou cole a connection string `pdv2030://conectar?...`. O totem registra na API Delphi com a URL assinada do QR. Se esse IP não responder neste PC, usa `127.0.0.1` na mesma porta, grava a string no `.ini` e carrega os dados.

O totem registra, carrega e mostra a abertura do caixa. Depois do login, o cliente compra e paga o Pix
do Hub. A compra só fecha quando o Hub confirma (`aprovado`), pelo WebSocket ou pelo GET de status.
Para trocar o caixa, entre em **Caixa** e use **Ler QR do caixa**.

O `.ini`, o SQLite e certificados não vão para o git. O A1 fica só na memória.

O executável escolhe o layout pela orientação do monitor: vertical no totem em pé e horizontal
quando a tela é mais larga do que alta. No navegador, `?layout=horizontal` ou `?layout=vertical`
força um dos dois. O layout vertical do totem não muda.

`TelaCheia=N` no `.ini` deixa a janela com borda, para depurar.

`npm run rebuild` recompila o SQLite para o Electron. Rode de novo se o `npm start` reclamar do módulo nativo.

## Testes

```bat
cd autoservico\electron
npm test
```

Os testes automáticos usam catálogo local. O roteiro de homologação (carga, login, Pix do Hub) está em
`docs/TESTES-FUNCIONAIS.md`.  
Análise do protótipo: `docs/ANALISE-TEMPLATE.md`.  
Etapas: `docs/DESENVOLVIMENTO.md`.
