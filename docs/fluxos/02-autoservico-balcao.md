# Autoserviço e venda de balcão

A venda de balcão acontece inteira em `frm00001` (caption "Rotina do WinThor"). Não existe um form separado chamado autoserviço. O operador informa cliente, vendedor e plano, bipa os produtos e só então abre o fechamento.

Unit: `Unt00001.pas`. Fechamento: `Unt00300.pas`.

```mermaid
flowchart TD
    caixa["frm00001<br/>Rotina do WinThor"]
    prod["ufrm00100<br/>001 - Localizar Produto"]
    ambig["ufrmSelecionarProduto<br/>Localizar produto"]
    cli["cliente na própria tela<br/>código 1, 2 ou 3 = consumidor"]
    vend["ufrm00103<br/>Localizar Vendedor / RCA"]
    aut["frm00900<br/>Autorização"]
    conf["ufrmItemPedido<br/>Produtos Confirmados"]
    fecha["frm00300<br/>Fechamento da Venda"]
    cancela["Cancelar Venda"]

    caixa -->|"P pesquisa produto"| prod
    prod -->|escolhe o item| caixa
    caixa -->|"Enter em edCODBARRA"| ambig
    ambig -->|"F8 confirma"| caixa
    caixa --> cli
    caixa -->|"R pesquisa RCA"| vend
    vend --> caixa
    caixa -->|"operação que pede senha"| aut
    aut --> caixa
    caixa -->|"F7"| conf
    conf -->|ESC ou R| caixa
    caixa -->|"Fechar Venda"| fecha
    caixa --> cancela
    cancela --> caixa
```

## Passo a passo na tela do caixa

1. A tela mostra cliente, vendedor (RCA), plano de pagamento e o campo `edCODBARRA`.
2. Cliente, vendedor e plano são preenchidos antes dos itens. Códigos de cliente 1, 2 e 3 são consumidor final. O atalho de cliente reconstituído até aqui recarrega a query do código já informado; a tela `ufrm00101` ("Localizar Cliente") existe no fonte e entra no recorte como pesquisa, se o bip do código não bastar.
3. Enter em `edCODBARRA` com valor maior que zero dispara a abertura da venda e a pesquisa do produto (rotinas internas `0x2D3617C` e `0x2D2C940`). O item vai para a nota local (`NFSAID` e itens). Se o código casa com mais de um produto, abre `ufrmSelecionarProduto`.
4. A pesquisa explícita (atalho P) abre `ufrm00100` com o título "001 - Localizar Produto", desde que o parâmetro de pesquisa permita. `Unt00102` é uma segunda tela de produto no fonte original; a primeira versão fica com `ufrm00100`.
5. F7 abre `ufrmItemPedido` ("Produtos Confirmados") para consulta. ESC ou R devolvem ao caixa.
6. Cancelar último item e Cancelar Venda ficam no menu Transações da mesma tela. Se o último cupom emitido for de entrega futura (`PARAMETRO.ULTIMOCUPOMTV8 = S`), o cancelamento é bloqueado e o operador é orientado a devolver aquele cupom.
7. Fechar Venda executa `SpeedButton19Click` e só então abre `frm00300`.

## O que o Fechar Venda confere antes do pagamento

`SpeedButton19Click` não abre o fechamento se alguma destas falhar:

- a nota não tem itens (`qrySAIDAI_TOTALclVLTOTAL = 0` → "Nota fiscal sem itens.");
- cliente vazio ou código menor ou igual a zero;
- consumidor final (códigos 1, 2, 3) quando o parâmetro proíbe nota fiscal ou NF-e para esse cliente;
- plano de pagamento ausente em `PLANOPAGTO` do caixa, plano inválido, ou plano variável sem vencimentos;
- vendedor obrigatório e não localizado;
- profissional fora do tamanho aceito pela tabela (parâmetros `517` e `4140`), quando essa seleção está ligada;
- restrição em `PCPLPAGRESTRICAO`.

Com a validação aceita, o form `frm00300` abre modal, com o título ajustado para "Fechamento da Venda". O pagamento segue em [04-fechamento-e-pagamento.md](04-fechamento-e-pagamento.md).

## Atalhos desta tela que permanecem

| Atalho / menu | Destino |
|---|---|
| P | `ufrm00100` Localizar Produto |
| R | `ufrm00103` Localizar Vendedor |
| Enter no código de barras | inclui o item |
| F7 | `ufrmItemPedido` Produtos Confirmados |
| Iniciar Venda / Cancelar Venda / Cancelar Último Item | ações na própria `frm00001` |
| Fechar Venda | `frm00300` |
| Consultar Pedido de Venda Assistida | sai deste fluxo e entra em [03-venda-assistida.md](03-venda-assistida.md) |
