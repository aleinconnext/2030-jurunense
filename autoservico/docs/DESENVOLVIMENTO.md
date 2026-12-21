# Passo a passo de desenvolvimento do módulo de autosserviço

Cada etapa abaixo entrega código, teste e tela conferida. Escrita no Firebird/Oracle e execução do
`PDV2030.exe` continuam dependendo de autorização. A API Delphi (`PDV2030Api`) entra no modo loja.

## Etapa 1 — Executável e tela do totem

Instalação em computador novo: `docs/INSTALACAO.md` (`INSTALAR.bat`). O roteiro abaixo é o do desenvolvimento.

1. Instalar Node.js no PC do totem.
2. `cd autoservico\electron`, `npm install`, `npm run rebuild` e `npm start`.
3. A janela abre em tela cheia na tela 2. `Tela` e `TelaCheia` ficam no `.ini`. Monitor em pé usa o layout vertical; monitor deitado usa o horizontal, sem alterar o vertical.
4. Conferir início, escanear, pagar, cupom e gaiola. Na compra, cada espera longa mostra o andamento (leitura, Pix, nota) para o cliente não achar que o totem travou. O segundo toque durante essa espera mostra **Não precisa tocar de novo. Aguarde.**

## Etapa 2 — Catálogo e regras da venda

1. Bipar EAN ou código interno.
2. Recusar produto inexistente, venda proibida, combustível/lubrificante e estoque insuficiente.
3. Somar quantidade no mesmo item; estoque baixa ao finalizar.

Pronto quando `npm test` passa nos casos de produto e estoque.

## Etapa 3 — Carga, login e Payment Hub

1. Copiar `autosservico.ini.example` para `autosservico.ini`.
2. `Modo=loja` e serial do totem. O caixa vem do QR; não use 802 se o PDV Windows estiver aberto.
3. Subir `PDV2030Api`. Na primeira vez o totem lê o QR de `/setup` (connection string `pdv2030://conectar?...`) e registra com essa string, como o Android. A URL assinada segue no corpo; se o IP do QR não responder neste PC, o totem usa `127.0.0.1` na mesma porta.
4. Carga (`POST /totem/preparar` na subida), depois do registro pelo QR.
5. Login: matrícula e senha do 2030, conferidas no EMPREGADO da carga (hash de `serial|codfunc|SENHA`).
6. Pix chama `POST /pix/cobrancas`; a API acompanha o Hub e avisa no WebSocket `/ws`.
   O totem também consulta `GET /pix/cobrancas/{id}` se o canal cair.
   `[Totem] ListarCarteiraDigital=N` esconde o botão **Carteira digital**. Com `S`, o botão volta quando a carga tiver carteira.
   A tela de pagamento aceita valor parcial. Cada forma entra na venda e, se ainda faltar, o totem volta para escolher outra forma, como o POS Android. A NFC-e só sai quando o saldo zera.
7. NSU e transação entram no pagamento, como no POS (`NUMTRANSPAGDIGITAL` / `NSUPAGDIGITAL`).
8. Parâmetros do WinThor (`CANCELARITEM`, `CANCELARVENDA`, `CONSUMIDORFINAL`, `CODVENDEDOR`,
   `SOLICITACPFCNPJECF`, Hub) chegam na carga. O menu **Caixa** consulta esses valores e grava no
   `.ini` só o que é do totem (ocioso, Pix, gaiola e listar Carteira digital).
9. Login do caixa (atendente), carga do dia e carga seletiva (clientes, produtos, preços, empregados, planos/formas, fiscal ou completa), cancelar item/venda e logout com senha. Se o dia não tiver pendência, o totem pergunta e abre a escolha dos grupos, como o POS Android. **Escolher grupos** abre a lista com **Atualizar** visível. A carga do totem e do POS usa o mesmo `[Carga] LimiteRegistros` do `PDV2030.ini`. Com `0`, traz o cadastro inteiro. Se o totem reiniciar, a tela volta ao login do operador.

Pronto quando o QR do Hub aparece e a compra só fecha depois de `aprovado`. Sem credencial na 535 a API
devolve a mensagem da rotina.

## Etapa 4 — Cartão

O pinpad do totem (Getnet ou o TEF da loja) ainda não está ligado. No modo loja o cartão recusa e pede
Pix. Quando o pinpad entrar, grava NSU/autorização no mesmo JSON da venda.

## Etapa 5 — NFC-e, SQLite e WinThor

O banco é `dados/pdv2030.db`, no mesmo desenho do POS Android (`_CONFIG`, `_EVENTOS`, PARAMETRO).
No modo loja o totem aplica a `estrutura` do `/contexto`, guarda o A1 só na memória, monta e assina
a NFC-e 4.00, tenta `/nfce/autorizar` e, sem resposta, emite em contingência (`tpEmis` 9). A venda,
a abertura do caixa e a fila `_EVENTOS` sobem em `POST /sync/eventos`. Token vencido (401) registra
de novo.

## Etapa 6 — Gaiola e impressora

Cupom `ZN-…` de uso único. Impressora e trava da gaiola no equipamento real fecham o fluxo de retirada.

## Etapa 7 — Piloto

Um totem, um caixa PCCAIXA próprio, homologação BDTESTE, conferir PCNFSAID/PCMOV depois da fila.
