# Manual do Usuário — PDV 2030 Jurunense

Manual de operação do frente de caixa (PDV) da Jurunense Home Center.  
As teclas e telas seguem o padrão do WinThor 2030; o que muda é a identidade visual (azul Jurunense) e o foco nas funções usadas na loja (NFC-e e venda assistida).

**Versão do programa:** PoC 0.2 (PDV2030-JURUNENSE)  
**UF / documento:** Pará (PA) — cupom NFC-e modelo 65 no caixa

---

## 1. Para que serve o sistema

O PDV faz duas coisas principais:

1. **Venda de balcão / autosserviço** — bipar produtos, fechar a venda, receber o pagamento e gravar o cupom no caixa. Com a internet no ar, a venda sobe para o WinThor. Sem internet, a venda fica no caixa e pode ser enviada depois (**W**).
2. **Venda assistida** — localizar um pedido feito no WinThor (TV7), conferir itens / forma / consumidor e finalizar (gera o TV8). A NF-e 55 continua sendo emitida pela rotina 1452 do WinThor; o PDV não emite NF-e.

---

## 2. Como entrar

1. Abra o programa `PDV2030.exe` (pasta do caixa).
2. Na tela de login informe:
   - **Matrícula** do operador
   - **Senha** (maiúsculas, como no WinThor)
   - **Base** (servidor Oracle), se houver mais de uma opção
3. Teclas:
   - **F6** — Entrar  
   - **F7** — Cancelar / sair  
   - **F8** — Parâmetros (uso de suporte; pede senha)  
   - **F2** — Conf.Senha / configuração ADM (uso de suporte)

Após o login, a tela principal mostra **CAIXA LIVRE** quando não há venda aberta.  
No rodapé aparecem: filial, número do caixa, **ON-LINE** ou **OFF-LINE**, operador e data.

> Não é possível sair do programa com uma venda aberta. Cancele a venda (**U**) ou finalize o pagamento (**S**) antes.

---

## 3. Início e fim do dia

| Tecla | Função | Quando usar |
|-------|--------|-------------|
| **F10** | Início do dia | No começo do expediente, antes da primeira venda |
| **F11** | Fim do dia | Mensagens iguais ao 2030 (caixa NFC-e; sem Redução Z de ECF) |

Não use **F10** / **F11** com venda aberta.

---

## 4. Venda de balcão (passo a passo)

### 4.1 Incluir produtos

1. Com o caixa livre, digite ou bipe o **código de barras** (ou código interno) e pressione **Enter**.
2. O item entra na lista do cupom (à direita) e o **Valor Total** é atualizado.
3. Para quantidade maior que 1: digite `N*` e depois o código.  
   Exemplo: `3*` + Enter + código → lança 3 unidades.

### 4.2 Cliente, vendedor e plano

| Tecla | Campo |
|-------|--------|
| **E** | Cliente |
| **R** | Vendedor |
| **A** | Volta o foco para o código de barras |

O plano de pagamento fica na lista da tela (ex.: **1-A VISTA**).

### 4.3 Cancelar item ou venda

| Tecla | Ação |
|-------|------|
| **I** | Cancelar item — informe o número SEQ do item e **Enter**. **Esc** desiste. Pode pedir senha de supervisor. |
| **U** | Cancelar a venda inteira — limpa a tela. Pode pedir senha de supervisor. |

### 4.4 Fechar a venda (pagamento)

1. Com itens na tela, pressione **S** (Fechamento da Venda).
2. Escolha a forma de pagamento na barra inferior (**F1** … **F10**).
3. Confira o **Vl. Pago**. Se precisar, ajuste o valor e pressione **Enter** (ou **P** para focar o campo e depois **Enter**).
4. Quando o valor pago cobrir o total, a venda é gravada:
   - **ON-LINE** → grava no caixa e envia ao WinThor  
   - **OFF-LINE** → grava só no caixa; use **W** depois para enviar

#### Formas de pagamento (barra do fechamento)

| Tecla | Uso típico |
|-------|------------|
| **F1** | Dinheiro (D) — único que aceita valor maior (troco) |
| **F2** … **F7**, **F10** | Demais cobranças cadastradas no caixa (conforme importação) |
| **F8** | Flexível — ainda não disponível nesta versão |
| **F9** | Com Payment Hub ligado: seleciona **PIX** (carteira digital). Sem Hub: TEF ainda não disponível |

É possível combinar formas (ex.: parte em dinheiro + parte em PIX), registrando cada uma com **Enter** até zerar o restante.

#### Outras teclas no fechamento

| Tecla | Função |
|-------|--------|
| **P** | Focar valor pago |
| **D** | Desconto (pede senha de supervisor) |
| **F** | Frete |
| **E** | Despesas adicionais |
| **B** | Dados do cliente balcão (consumidor final CODCLI 1/2/3) |
| **O** | Observação da nota |
| **C** | Pesquisar preço |
| **V** | Lista de atalhos do fechamento |
| **U** ou **Esc** | Cancelar o fechamento e voltar à venda |

---

## 5. Pagamento PIX (Payment Hub)

Disponível quando a filial está com **Utiliza Payment Hub = Sim** (parametrização na rotina **535** do WinThor) e a cobrança **PIX** está cadastrada como carteira digital.

### Como pagar com PIX

1. Na venda, pressione **S**.
2. Pressione **F9** — a barra deve indicar cobrança **PIX**.
3. Confirme o valor no **Vl. Pago** e pressione **Enter**.
4. Abre a tela **Pagamento Instantâneo (PIX)** com o **QR Code** e o valor.
5. O cliente paga pelo app do banco.
6. Aguarde o status mudar de **pending** para **aprovado**. Só então o pagamento entra na venda.
7. Se o total estiver pago, a venda fecha normalmente.

### Cancelar o PIX

- Na tela do QR: **Esc** ou **Cancelar** — cancela a cobrança (e estorna no Hub se já houver aprovação nesta tela).
- No fechamento, **U** / **Esc** também pode estornar PIX já aprovado naquela tela antes de descartar.

> **Dica:** não feche o programa enquanto o QR estiver aguardando. Se a janela parecer “não respondendo” por alguns segundos, espere o retorno do Hub; se travar de vez, use **Esc** e tente de novo.

---

## 6. Enviar vendas off-line (tecla W)

Se o caixa estava **OFF-LINE** ou o envio falhou, as notas do dia ficam só no banco local.

1. Com o WinThor no ar (status **ON-LINE**), pressione **W**.
2. O sistema reenvia / valida as notas do dia ainda não confirmadas no WinThor.
3. Aguarde a mensagem de conclusão.

Faça o **W** antes do **F5** quando houver vendas pendentes de envio.

---

## 7. Atualizar cadastros (F5)

**F5** exporta movimentos do caixa (ex.: sangria/suprimento) e importa cadastros do WinThor para o banco local (produtos, preços, clientes, etc., conforme flags do caixa).

1. Sem venda aberta, pressione **F5**.
2. Se já houve carga no mesmo dia, o sistema pode perguntar se deseja forçar nova carga e quais grupos atualizar.
3. Aguarde o fim da carga. Em cargas grandes a tela pode demorar — não desligue o PC no meio.

---

## 8. Operações de caixa (sem venda)

| Tecla | Função | Observação |
|-------|--------|------------|
| **J** | Sangria | Pode pedir senha de supervisor. Informe banco e valor → **Imprimir**. |
| **O** | Suprimento | Mesmo fluxo da sangria. |
| **T** | Suspender o caixa | Bloqueia a tela. Só libera com a **senha do operador** logado (**Enter**). |

Sangria não pode ultrapassar o dinheiro disponível em caixa (regra do 2030).

---

## 9. Consultas úteis na venda

| Tecla | Função |
|-------|--------|
| **P** | Localizar produto (descrição ou código) |
| **C** | Pesquisar preço |
| **F7** | Produtos confirmados (itens da venda atual — só consulta) |
| **V** | Mostra a lista de atalhos |
| Botão **direito** do mouse | Menu principal (mesmas opções) |

---

## 10. Venda assistida (Ctrl+E)

1. Na tela principal, **Ctrl+E** abre a venda assistida (não abre com uma venda de balcão aberta).
2. **L** — localizar o pedido (TV7) no WinThor.
3. **Enter** na grade de pedidos — **inicia a venda** do pedido selecionado. A partir daí a tela libera os botões
   **V** e **T** conforme o pedido.
4. Conferir:
   - **I** — itens do pedido  
   - **O** — forma de pagamento  
   - **B** — dados do consumidor  
   - **C** — pesquisa de preço  
   - **V** — validar os produtos de **Retirada Imediata**: bipe o código de barras (ou o código do produto) de
     cada item; para confirmar uma quantidade diferente de 1, digite a quantidade e pressione `*`. Quem tiver
     permissão pode usar **Liberar a Conferência** (pede matrícula e senha de supervisor).
   - **T** — informar os **lotes** dos produtos controlados por lote: escolha o produto na grade de cima e dê
     duplo clique no lote; o mesmo duplo clique cancela um lote já informado. **Confirmar** só aceita com todos
     os itens com lote.
5. **F** — finalizar (gera o TV8 via procedure do WinThor; a NF-e 55 sai pela rotina 1452). Se faltar validar
   a retirada imediata ou informar lote, o sistema avisa e abre a tela correspondente.
6. **U** — cancelar a operação na tela (encerra a venda iniciada).
7. **R** ou **Esc** — fechar a tela de venda assistida.

**Reimpressão da venda assistida:** pelo menu (conferência do pedido; impressão do relatório TV8 quando disponível).

Ainda não disponíveis nesta versão: Modificar pedido (**M**) e "Liberar para modificar" (dependem da rotina 4136
do WinThor), Touch (**H**) e MyShop (**Y**).

---

## 11. NFC-e (resumo)

O caixa emite **NFC-e modelo 65** (não usa impressora fiscal ECF).

| Acesso | Uso |
|--------|-----|
| Menu / **F4** | Controle NFC-e (notas do dia; estorno de PIX da nota selecionada). Cancelar / inutilizar / reimprimir ainda em evolução. |
| Utilitários → NFC-e → Configurações | Caminho do certificado, senha, IdToken/CSC (uso de suporte/TI) |

A transmissão à SEFAZ depende do certificado A1 e do CSC de homologação/produção configurados. Sem isso, a venda ainda grava no caixa/WinThor, mas a NFC-e pode não autorizar.

---

## 12. Tabela rápida de atalhos (tela de venda)

| Tecla | Ação |
|-------|------|
| **Enter** | Lança o produto |
| **N*** | Quantidade (ex.: `2*`) |
| **A** | Foco no código de barras |
| **E** | Cliente |
| **R** | Vendedor |
| **S** | Fechar venda (pagamento) |
| **I** | Cancelar item |
| **U** | Cancelar venda |
| **P** | Localizar produto |
| **C** | Pesquisar preço |
| **F7** | Produtos confirmados |
| **J** | Sangria |
| **O** | Suprimento |
| **T** | Suspender caixa |
| **F5** | Atualizar dados / exportar caixa |
| **F10** | Início do dia |
| **F11** | Fim do dia |
| **W** | Validar / enviar notas ao WinThor |
| **Ctrl+E** | Venda assistida |
| **V** | Ajuda de atalhos |
| **Esc** | Limpar campo / sair do modo cancelar item |

---

## 13. O que ainda não está disponível

Funções do 2030 que aparecem na tela mas **ainda não funcionam** nesta versão (avisam na tela):

- TEF SiTef (cartão no pinpad) — ambiente de testes pendente  
- Cheque (**Q** / **H**)  
- Orçamento (**Ctrl+O**)  
- Pedido normal (**Ctrl+F12**)  
- Menu Fiscal / PAF-ECF / Leitura X  
- Flexível (**F8** no fechamento)  
- Algumas ações de NFC-e (cancelar/inutilizar/reimprimir completos)  
- Partes da venda assistida (modificar pedido, touch, MyShop)

---

## 14. Dicas e problemas comuns

| Situação | O que fazer |
|----------|-------------|
| Status **OFF-LINE** | Continue vendendo; depois, com rede no ar, use **W** e, se precisar, **F5**. |
| Produto não encontrado | Confira o código; rode **F5** para atualizar cadastro/preço. Alguns produtos sem região de preço não aparecem (igual ao 2030). |
| “Senha não Confere” | Senha em **maiúsculas**. No suspenso (**T**), use a senha do **mesmo** operador logado. |
| Sangria recusada | Valor maior que o dinheiro em caixa do operador no dia. |
| PIX não abre o QR | Verifique com o suporte se a filial usa Payment Hub (rotina 535) e se a cobrança PIX está cadastrada. |
| Venda gravada off-line | Anote o nº do cupom; envie com **W** assim que o WinThor estiver acessível. |
| Não consegue sair | Cancele (**U**) ou feche (**S**) a venda aberta. |

---

## 15. Contato de suporte

Em caso de erro de banco, certificado, PIX Hub ou carga **F5**, acione o suporte interno / TI da Jurunense com:

- Número do **caixa** e **filial** (rodapé da tela)  
- **Matrícula** do operador  
- Horário e número do **cupom** / mensagem de erro completa  
- Se estava **ON-LINE** ou **OFF-LINE**

---

*Documento para o operador do caixa. Detalhes técnicos de desenvolvimento estão em outros arquivos da pasta `docs/` (não necessários para o uso diário).*
