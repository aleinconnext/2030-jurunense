# Fechamento e pagamento

O autoserviço paga em `frm00300`. A venda assistida paga na própria `frmVendaAssistida`. As telas de consumidor, dinheiro, cartão e TEF servem aos dois.

```mermaid
flowchart TD
    auto["frm00001<br/>Fechar Venda já validado"]
    fecha["frm00300<br/>Fechamento da Venda"]
    va["frmVendaAssistida<br/>Vl.Pago e Vl.Troco na própria tela"]
    cli["frmClienteBALCAO<br/>Dados Cliente Consumidor Final"]
    obs["ufrmObservacao<br/>Observação"]
    din["ufrmConfirmaDinheiro<br/>Confirmar Valor em Dinheiro"]
    cart["frm01200<br/>Forma de pagamento - Cartões"]
    tef["FrmCliSiTefInterativo<br/>SiTef"]
    aut["frm00900<br/>Autorização"]
    ecf["Emissão ECF<br/>ACBr"]
    nfce["frmControleNFCE<br/>Controle NFC-e"]

    auto --> fecha
    fecha -->|"B"| cli
    fecha -->|observação| obs
    fecha -->|dinheiro| din
    fecha -->|cartão| cart
    cart -->|TEF| tef
    va -->|"B"| cli
    va -->|cartão TEF do pedido| tef
    fecha -->|senha de supervisor| aut
    va -->|senha de supervisor| aut
    cli --> fecha
    cli --> va
    obs --> fecha
    din --> ecf
    tef --> ecf
    din -.-> nfce
    tef -.-> nfce
    ecf --> caixa["volta a frm00001"]
    nfce -.-> caixa
```

`frmControleNFCE` está tracejado de propósito: só entra se a primeira versão emitir NFC-e. O caminho desenhado para já é o ECF.

## Fechamento do autoserviço

Unit `Unt00300.pas`. Caption "Fechamento da Venda". Abre modal no fim de `SpeedButton19Click`, depois das validações de item, cliente, plano, vendedor e profissional.

O que a tela mostra:

| Campo | Função |
|---|---|
| Subtotal, outras despesas, despesa adicional, frete, desconto | compõem o valor a pagar |
| Vl. a Pagar, Vl. Pago, Vl. Troco | recebimento |
| Nota Fiscal Paulista | checkbox na tela; a geração do arquivo paulista fica fora desta versão |

Botões que permanecem:

| Controle | Destino |
|---|---|
| B, hint "Dados Cliente Balcão" | `frmClienteBALCAO` |
| Observação | `ufrmObservacao` |
| U - Cancelar | fecha sem concluir e volta ao caixa |
| F - Salvar | o DFM traz a caption "nao usar mais este botao". A versão nova não usa esse botão |

Os métodos de `Unt00300.pas` estão vazios neste fonte. O desenho acima usa o DFM e as telas de cobrança que `Unt00001` já abre no fluxo de cartão (`frm01200.ShowModal`). A ligação fina de cada tecla do fechamento é trabalho da implementação, não está em Pascal compilável hoje.

## Pagamento da venda assistida

Não passa por `frm00300`. Valor pago e troco ficam em `edVLPAGO` e `edVLTROCO` na consulta. A tecla P informa o valor. F11 é recusada enquanto a venda não começou ("Venda não foi iniciada!").

O finalizar executa `P_FATURA_AUTOSERVICO_VA`. Se a cobrança do pedido for TEF, o mesmo diálogo SiTef atende. O comprovante de TV8 é o relatório já embutido na tela (`ppRelatorioTV8`), não uma tela nova.

## Telas satélite

### Dados do consumidor — `ufrmClienteBALCAO`

Caption "Dados Cliente Consumidor Final". Razão social e CPF/CNPJ vão para `PCVENDACONSUM` / `PCCLIENT`. O binário exige razão social e documento, valida o CPF/CNPJ e, acima de um valor configurado, torna o documento obrigatório. Para NFC-e, CNPJ é recusado com o aviso de vender como NF-e. Na primeira versão, com emissão por ECF, essa trava de NFC-e não se aplica.

### Dinheiro — `ufrmConfirmaDinheiro`

Mostra o valor que veio no pedido e pede o novo valor em dinheiro. Ok confirma, Cancelar volta.

### Cartão — `frm01200`

Caption "Selecionar forma de pagto e pressionar Enter - Cartões". O operador escolhe a cobrança (operadora, tipo de operação TEF, parcelas, NSU). Enter confirma.

### TEF — `uFrmCliSiTefInterativo`

Caption "SiTef". Instruções na própria tela: Esc volta, Enter confirma, F1 sai. É o diálogo interativo do pinpad.

### Autorização — `frm00900`

Caption "Autorização". Pede matrícula e senha quando a operação exige supervisor. Pode interromper o fechamento ou a venda assistida e, ao cancelar, devolve à tela de baixo.

### Observação — `ufrmObservacao`

Texto livre confirmado ou cancelado no fechamento do autoserviço.

## Emissão

| Caminho | Quando | Situação nesta proposta |
|---|---|---|
| ECF, via ACBr já instalado | tipo de impressão de cupom | entra na primeira versão |
| NFC-e, `frmControleNFCE` | F4 no caixa, e também o cancelamento quando o documento fiscal do caixa é NFC-e | ramo opcional. Falta `pcnNFe` no Delphi 11 desta máquina |
| Recebimento não fiscal | ordem de serviço TV7 na venda assistida, quando não há cupom | entra junto com a venda assistida, porque o finalizar já trata esse retorno |
| Comprovante TV8 | depois do `P_FATURA_AUTOSERVICO_VA` | relatório ReportBuilder na própria `frmVendaAssistida` |
