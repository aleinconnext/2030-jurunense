# Testes funcionais do autosserviço

Homologação: `Modo=loja`, API no ar, Oracle BDTESTE. Carga, login, Pix do Hub e envio da venda gravam
no WinThor; rode só com autorização.

## Automáticos

```bat
cd autoservico\electron
npm test
```

Cobrem: arredondamento, CPF, chave NFC-e, cupom da gaiola, venda Pix de catálogo local, cartão de
catálogo local, produto inexistente, cupom de uso único, login com o mesmo hash do POS Android,
login do caixa, parâmetros locais, cancelamento com supervisor, logout com senha, leitura da
connection string do QR e os grupos da carga seletiva.

## Roteiro na tela (loja)

| # | Ação | Resultado esperado |
|---|---|---|
| 1 | `GET http://IP:9000/status` | API do SmartPOS no ar. |
| 2 | `npm start` com `Modo=loja` e `Conexao` vazio | Tela **Configurar o caixa**. Sem painel de simulador. |
| 2a | Ler ou colar o QR de `/setup` | Aceita a connection string com quebra de linha, registra na API (localhost se o IP do QR não responder) e segue para a carga. |
| 3 | Esperar a carga | Matrícula e senha habilitadas. Abertura do caixa. |
| 4 | Login com operador da carga | Tela “Compre rápido, sem fila.” |
| 5 | Senha errada | “Senha inválida.” |
| 6 | Toque para começar | Carrinho vazio. Finalizar desabilitado. |
| 6a | Segundo toque enquanto a compra abre ou o produto é lido | Aviso **Não precisa tocar de novo. Aguarde.** A operação segue uma vez só. |
| 7 | Bipar produto da carga | Preço da região, não o catálogo local. |
| 8 | Bipar código inexistente | “Não reconhecemos este produto…” |
| 9 | Finalizar → Pix | QR real do Payment Hub. A tela espera a confirmação. |
| 10 | Pagar o QR no aplicativo do banco | WebSocket (ou GET) devolve `aprovado`. Se ainda faltar valor, a tela volta para outra forma. A compra fecha quando o saldo zera. |
| 10a | `ListarCarteiraDigital=N` | A tela de pagamento não mostra **Carteira digital**. Com `S`, o botão aparece. |
| 11 | Cartão | “A maquininha do totem ainda não está ligada. Pague com Pix.” |
| 12 | Cupom e gaiola | Cupom `ZN-…` de uso único. |
| 13 | Fila | `POST /totem/sync` reduz pendentes quando o WinThor aceita. |
| 14 | Hub desligado na 535 | Mensagem da rotina 535; cliente escolhe outra forma. |
| 15 | Chamar atendente | “Atendente a caminho”. |
| 16 | Cliente tenta cancelar item | Sem botão de exclusão. O pedido vai para o atendente. |
| 17 | **Caixa** com matrícula e senha | Menu: carga do dia, carga seletiva, parâmetros, cancelar item/venda, logout. **Escolher grupos** abre a lista e o botão **Atualizar** fica visível. A carga seletiva atualiza só os grupos marcados. Produtos também trazem os preços da região. A carga do totem e do POS usa o mesmo `[Carga] LimiteRegistros` do `PDV2030.ini`. Com `0`, traz o cadastro inteiro. |
| 18 | `CANCELARITEM`/`CANCELARVENDA` ≠ `S` | Pede matrícula e senha do supervisor. Senha errada: “Usuário/Senha não Autorizado”. |
| 19 | Logout com venda aberta | Recusa. Sem venda, pede a senha do operador. |
| 20 | Totem reiniciado com a tela do caixa ainda aberta | Volta para o login do operador. A carga não fica no aviso “Faça o login do operador” com o botão Escolher grupos. |

## O que não entra neste roteiro

Sangria, venda assistida, ECF/PAF. Cancelar cupom já no WinThor continua no caixa Windows.
