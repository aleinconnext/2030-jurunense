# Testes funcionais do autosserviço

Ambiente de desenvolvimento: `Modo=demo`, sem gravar no WinThor.
Homologação: `Modo=loja`, API no ar, Oracle BDTESTE, só com autorização.

## Automáticos

```bat
cd autoservico\electron
npm test
```

Cobrem: arredondamento, CPF, chave NFC-e, cupom da gaiola, venda Pix demo, cartão, produto inexistente
e cupom de uso único.

## Roteiro na tela

| # | Ação | Resultado esperado |
|---|---|---|
| 1 | `npm start` (Electron em tela cheia na tela 2) | Tela “Compre rápido, sem fila.” Logo Jurunense, Letra maior, Chamar atendente. Vertical. |
| 2 | Toque para começar | Etapas Escanear → Pagar → Cupom → Retirar. Carrinho vazio. Finalizar desabilitado. |
| 3 | Simulador → Passar um produto qualquer | Item no carrinho, “Item adicionado”, total maior que zero. |
| 4 | Bipar EAN `789100010100` | “Água de coco Bom Dia 500 ml” entra (ou soma quantidade). |
| 5 | Bipar código inexistente | “Não reconhecemos este produto…” |
| 6 | Mais / menos / remover | Quantidade e total acompanham. Remover zera o item. |
| 7 | Pedir além do estoque | “Só temos N unidade(s) deste produto.” |
| 8 | Cancelar compra → Sim, cancelar | Volta ao início, carrinho limpo. |
| 9 | Finalizar → CPF opcional → Pix (demo, confirma sozinho) | QR na tela, depois cupom e GAIOLA. |
| 9b | Modo loja | Sem o painel do simulador. Carga, abertura e fila no SQLite `pdv2030.db`. |
| 10 | Simulador Pix = Eu confirmo | QR espera; **Confirmar Pix agora** fecha. |
| 11 | Simulador Pix = Expira | “O pagamento não foi concluído.” Tentar de novo / outra forma. |
| 12 | Cartão de débito, maquininha Aprova | “Siga as instruções da maquininha”, depois cupom. |
| 13 | Maquininha Recusa | Problema de pagamento, sem cupom. |
| 14 | Impressora sem papel | Aviso de que o pagamento já foi confirmado; **Usar o cupom na tela**. |
| 15 | Gaiola trava | “A gaiola não abriu”; pagamento não se repete. |
| 16 | Ler cupom na gaiola | “Cupom válido: gaiola abre.” Segunda leitura: cupom já usado. |
| 17 | Letra maior | Fonte aumenta. |
| 18 | Chamar atendente | “Atendente a caminho” / “Ok, vou esperar.” |
| 19 | 60 s sem toque no carrinho | Aviso de cancelamento; depois volta ao início. |
| 20 | `?layout=horizontal` | Mesmo fluxo no layout largo do segundo template. |

## Modo loja (API + Hub)

| # | Ação | Resultado esperado |
|---|---|---|
| L1 | `GET http://IP:9000/status` | API do SmartPOS no ar. |
| L2 | Totem em `Modo=loja` e serial no caixa | Registro ok; carga traz PRODUTO/EMBALAGEM. |
| L3 | Bipar produto da carga | Preço da região, não o catálogo demo. |
| L4 | Pix com Hub ligado na 535 | QR real (`demo: false`). Compra espera `aprovado`. |
| L5 | Hub desligado | Mensagem da rotina 535; cliente escolhe outra forma. |
| L6 | Fila | Depois da venda, `POST /totem/sync` reduz pendentes quando o WinThor aceita. |
| L7 | API fora | Pix do Hub recusa; demonstração continua no `Modo=demo`. |

## O que não entra neste roteiro

Sangria, login de operador na tela do cliente, venda assistida, ECF/PAF. Cancelar cupom já no WinThor
continua no caixa Windows.
