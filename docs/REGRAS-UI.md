# Regras de interface do PDV 2030 reduzido

**Regra do projeto (definida em 08/12/2026):** toda tela do PDV novo reproduz a tela equivalente do
2030 original, com a identidade visual da Jurunense. O operador que já usa o 2030 não pode estranhar
a tela nova.

## O que deve ser igual ao 2030

- Os mesmos componentes visuais. Quando o componente original é de terceiros (Rx, Fnp, DevExpress,
  WinThor), usa-se o equivalente da VCL padrão mais parecido. A troca vai documentada na tabela abaixo.
- As mesmas posições (`Left`/`Top`), tamanhos, `Anchors`/`Align` e ordem de tabulação.
- As mesmas fontes, tamanhos de fonte, cores de texto e legendas.
- As mesmas teclas de atalho (letras, F-keys, Ctrl+E etc.) e o mesmo menu do botão direito.
- Funções do 2030 que ainda não existem no PDV reduzido ficam no mesmo lugar, desabilitadas.
  Não se remove botão nem se reorganiza a tela.

## O que muda (identidade Jurunense)

As cores seguem o design system em `docs/design_system` (pasta do projeto de engenharia reversa). Os logos do header e do login vêm de `assets/marca`.

| Elemento no 2030 | No PDV novo |
|---|---|
| Fundo `clHotLight` (#0066CC) das telas | Azul Jurunense #0E32C8 (`JURU_AZUL`), o tom da marca mais próximo |
| Logo do fornecedor (canto superior direito da tela de venda e do fechamento) | Ícone Jurunense `assets/marca/jota-b.png` |
| Área do logo da loja (`imgFOTO`) | Logo Jurunense; se houver `Logo.png`, `Logo.jpg` ou `Logo.bmp` na pasta do exe, ele é usado (como o 2030 fazia com `c:\winvarejo\compilados\Logo.*`) |
| Login: logo e degradê ciano do fornecedor | Logo Jurunense `assets/marca/logo-jurunense-negrito.png` e degradê em azul Jurunense claro |
| Login: "Distribuição e Varejo (Linha WinThor)" | "Frente de Caixa (PDV 2030)" |
| Textos em azul-marinho (#0F224E) e botões do login (#005F8C) | Navy Jurunense #131D52 (`JURU_NAVY`) |
| Grades zebradas (`aoZebrarGrid`) | Linhas alternadas em #F5F6FA e seleção em azul Jurunense |
| Alerta de servidor fora do ar | Vermelho Jurunense #FE3B1F |

A fonte continua Arial. O design system lista Arial como alternativa para uso interno, e é a fonte que o 2030 já usa.
As cores ficam em `src/ui/uPDV.UI.Tema.pas`.

## Mapeamento de componentes

| 2030 original | PDV novo | Observação |
|---|---|---|
| `TDBEdit` | `TEdit` | Preenchido pelo código (sem data-aware) |
| `TDBText` | `TLabel` (`AutoSize = False`) | |
| `TCurrencyEdit` (Rx) | `TEdit` alinhado à direita | Valor formatado `,0.00` pelo código |
| `TFnpNumericEdit` | `TEdit` com `NumbersOnly` | |
| `TDateEdit` (Rx) | `TDateTimePicker` | |
| `TRxRichEdit` | `TRichEdit` | |
| `TDBLookupComboBox` | `TComboBox` (`csDropDownList`) | |
| `TDBGrid` | `TRxDBGrid` (+ `TFDMemTable`/`TDataSource` via `TDesenhoGrade` ou query FireDAC) | Mesmas colunas, títulos e larguras; zebrado Jurunense |
| `TppReport` / pipelines ReportBuilder | mantidos no `.dfm` | DANFE NFC-e, Relatório de Vendas, TV8, gerenciais NFC-e |
| `TcxButton` (DevExpress) | `TBitBtn`; no login, `TSpeedButton` plano com a imagem da ação | Login: mesma imagem 48x48 do `cxImageList1` |
| `TcxGrid` + `TcxGridDBTableView` + `TcxGridLevel` (DevExpress) | `TRxDBGrid` (via `TDesenhoGrade`) | As colunas da view viram as `Columns` do grid com os mesmos títulos e larguras; os eventos da view vão para o `.json` e são ligados no código |
| `TPesquisarEditButton` (WinThor) | `TLabel` + `TEdit` (código) + `TSpeedButton` "..." + `TEdit` (descrição) | Mesmas posições do componente original |
| `TdxPNGImage` | `TPngImage` | |
| `TWallpaperRotinaPC` (WinThor) | `TPanel` + faixa de título `pnTituloRotina` (azul Jurunense, legenda da rotina em branco e botão "X" para fechar) | Mesma posição/Align; os controles filhos ficam onde estavam |
| `TSecretPanel` (Rx) | `TPanel` sem borda + `TLabel` `lblSecret` com as mesmas linhas | A rolagem do texto é feita por um `TTimer` criado no código |
| Componentes de dados, relatórios, ações, timers, ECF | Removidos do .dfm | A lógica fica nos serviços/repositórios |

Também foram retirados: o botão e o menu de desenvolvedor, memos ocultos de depuração e de ECF, e o
`PopupMenu` cruzado entre telas (os rótulos "Menu Fiscal" continuam no lugar).

## Telas

| Tela original | Unit nova | Situação na PoC |
|---|---|---|
| `frm00002` (Unt00002) – login | `uPDV.UI.Login` | Matrícula, senha, base; F6 Entrar, F7 Cancelar. **F8** Parâmetros (senha `Parâmetros` + consulta PARAMETRO). **F2** Conf.Senha (senha ADM no campo Senha → `uPDV.UI.SenhaADM`) |
| `ufrmsenhaADM` – F2 Conf.Senha | `uPDV.UI.SenhaADM` | Oracle (string/usuário/senha), troca senha ADM, testar conexão; grava `[Oracle]`/`SenhaADM` no .ini e pede reinício. Alterar tnsnames desabilitado |
| `frm00001` (Unt00001) – tela de venda | `uPDV.UI.Principal` | Layout completo. Lista do cupom (`RxRichEdit1`): cabeçalho Qtd./R$ Total, colunas monoespaçadas. **I** cancela item; **U** cancela venda. **F4** / menu Controle NFC-e; Utilitários → NFC-e → Configurações. Menu: Ctrl+E, Reconectar, S e W |
| `uFrmConfiguracaoNFCe` – Configurações NFC-e | `uPDV.UI.ConfigNFCe` | Mesmos campos/legendas do original (caminho, senha, IdToken/CSC, F5/F1/Esc); grava `[NFCe]` no .ini. Sem “Registrar DLL” |
| `ufrmControleNFCE` – F4 Controle NFC-e | `uPDV.UI.ControleNFCe` | Listas sem/com `CHAVENFCE`; estorno PIX Hub; cancelar (senha + ACBr) e inutilizar faixa. Transmissão real exige A1+CSC |
| `uFrmParametro` – M Parâmetros | `uPDV.UI.Parametros` | Senha `Parâmetros` (frm00900); consulta SELECT dos campos do caixa; F4 abre Config NFC-e. Sem escrita no Firebird |
| `frm00300` (Unt00300) – fechamento da venda | `uPDV.UI.Fechamento` | Vl. Pago (P), formas F1..F10 da barra (F1-D dinheiro, F2-CHP, F3-CAR...), U cancelar. D desconto (pede `frm00900`), F frete, E despesas; B dados do cliente balcão (CODCLI 1/2/3); O observação; C pesquisa de preço. F8 Flexível avisa; **F9** com Payment Hub (`UTILIZAPAYMENTHUB`) seleciona CODCOB PIX (carteira digital). `dbchkNFPaulista` oculto (PA) |
| (BIN 39) QR Payment Hub / PIX | `uPDV.UI.PagamentoHub` | Modal QR + polling; Esc estorna. Sem DFM no v36 — UI alinhada às mensagens do BIN 39 |
| `frm00900` (Unt00900) – senha de supervisor | `uPDV.UI.Autorizacao` | Matrícula + senha (EMPREGADO local, maiúsculas); Enter valida; Esc cancela. Usada no desconto do fechamento e na sangria/suprimento quando `SENHASANGSUPR = S` |
| `frmObservacao` (ufrmObservacao) – OBS no fechamento | `uPDV.UI.Observacao` | Memo (75 chars) + Confirmar/Cancelar; grava `NFSAID.OBS` (40). Tecla O ou botão &OBS |
| `fVendaAssistida` | `uPDV.UI.VendaAssistida` | Localizar (L), Finalizar (F), Cancelar (U), Itens do pedido (I), Forma de pagamento do pedido (O), Dados do consumidor (B), Pesquisa de preço (C), R/Esc fecham. Enter na grade inicia a venda e habilita Validar RI (V) e Lote (T) conforme o pedido; Modificar pedido (M) e Liberar para modificar só avisam (rotina 4136 do WinThor); Touch (H) e MyShop (Y) seguem desabilitados |
| `frmValidarRI` (ufrmValidarRI) – V Validar Retirada Imediata | `uPDV.UI.ValidarRI` | Grades "Itens à Confirmar"/"Itens Confirmados" com os itens `RI` de produto marcado para conferir no checkout; bipa por código de barras ou código do produto, `*` passa o valor digitado para "Qtde a Confirmar"; "Liberar a Conferência" pede senha de supervisor (frm00900, "Liberar RI sem conferência?"); C pesquisa preço, M avisa que a 4136 não é chamada, R/Esc fecham. O form era `inherited` de `ThrdBase` e virou `TForm`; o painel Menu Fiscal (PAF-ECF) fica no lugar, invisível |
| `frmInserirLotesPedido` (ufrmInserirLotesPedido) – T Lotes do pedido | `uPDV.UI.InserirLotesPedido` | `pnTIPOVENDA = 2` (venda assistida): produtos `RI` com `ESTOQUEPORLOTE = 'S'`, lotes do PCLOTE da filial de retirada e lotes já selecionados; duplo clique (ou Enter) inclui/cancela o lote gravando `PCPEDI.NUMLOTE/CODAGREGACAO` e `PCLOTE.QTRESERV`; Confirmar exige todos os itens com lote; Cancelar limpa os lotes do pedido. Os três `TcxGrid` (DevExpress) viraram `TRxDBGrid` pelo conversor |
| `frmItensPedido` (ufrmItensPedido) – I Itens do pedido | `uPDV.UI.ItensPedido` | Só consulta: filial, tipo de entrega, filial de retirada, produto, preço, quantidade e data de entrega do pedido (SELECT do .dfm original); Esc fecha |
| `frmFormaPagtoPedido` (ufrmFormaPagtoPedido) – O Forma de pagamento do pedido | `uPDV.UI.FormaPagtoPedido` | Só consulta: PCPRESTPEDIDO + PCCOB (cobrança, parcelas, vencimento, valor); Esc fecha |
| `frmClienteBALCAO` (ufrmClienteBALCAO) – B Dados Cliente Consumidor Final | `uPDV.UI.ClienteBalcao` | Só cliente 1, 2 ou 3. Razão social e CPF/CNPJ obrigatórios (dígito conferido), grava PCVENDACONSUM do TV7 (e do TV8 se já existir); Enter passa de campo. O PCVENDACONSUM local (destinatário da NFC-e) entra com a NFC-e |
| `frmReimpressaoVendaAssistida` – menu "Reimpressão da Venda Assistida" | `uPDV.UI.ReimpressaoVA` | Senha supervisor antes de abrir; Enter confere TV7/TV1 (F/M); imprime TV8; cupom RI NFC-e ainda depende de chave; C pesquisa preço; Esc fecha |
| `ufrmRelatorioVendas` – menu "Vendas do caixa" | `uPDV.UI.RelatorioVendas` | Por vendas / por contas a receber; reports `ppReport1/2/3` + `ppTermico`; Oracle SELECT; senha supervisor na impressão; off-line bloqueia |
| `uFrmDanfe` – DANFE NFC-e | `uPDV.UI.Danfe` | Bobina/A4/cancelamento (reports RB); QR via ACBrDelphiZXing; chamado após emissão se `[NFCe] ImprimirDANFE=S` |
| (reports) `ppRelatorioTV8` / A4 | `uPDV.UI.ReportsTV8` | Extraídos de `fVendaAssistida.dfm` |
| (reports) `ppRelatoriosNFCE` / A4 | `uPDV.UI.ReportsNFCe` | Extraídos de `Unt00001.dfm`; prontos para o Controle NFC-e |
| `frm00102` (Unt00102) – P Localizar Produto | `uPDV.UI.LocalizarProduto` | Descrição (`edDESCRICAO`) ou código (`Edit1`) + Enter pesquisa; Enter na grade devolve o código de barras ao campo da venda; Esc fecha. O `TFnpNumericEdit` da região virou `TEdit` numérico. O form herdava de `ThrdBase` e virou `TForm` com a fonte da base |
| `frm00100` (Unt00100) – C pesquisa de preço | `uPDV.UI.PesquisaPreco` | Código + Enter mostra descrição, embalagem, unidade, qt. por caixa e preço, com a foto do produto ou o logo da loja; Esc fecha. O DFM vem de `2030-eng-reversa\fontes` (não existe em `Rotina2030_v36-main`) |
| `frmItemPedido` (ufrmItemPedido) – F7 Produtos Confirmados | `uPDV.UI.ProdutosConfirmados` | Só consulta: itens da venda atual do último para o primeiro (Item, Cód. barra, Cód. prod., Descrição, Embalagem, QT, PVENDA); Esc ou R fecha |
| `frmSangria` / `frmSuprimento` (ufrmSangria, ufrmSuprimento) – J Sangria / O Suprimento | `uPDV.UI.Sangria` / `uPDV.UI.Suprimento` (lógica comum em `uPDV.UI.ValorCaixa`) | Banco (`dblcBANCO`, `TComboBox`) e valor (`ceValor`, `TEdit` 0,00 à direita); Enter passa de campo, Imprimir grava, Cancelar/Esc/X fecha. As duas classes herdam de `TFrmValorCaixa` (sem .dfm), que declara os componentes; cada uma carrega o seu .dfm convertido. Ver docs/OPERACAO-CAIXA.md |
| `frm00800` (Unt00800) – T Caixa Suspenso | `uPDV.UI.CaixaSuspenso` | Bloqueia o caixa até a senha do operador (Enter em `edSENHA`); 'Senha não Confere' mantém bloqueado; não fecha de outro jeito |
| (extensão Jurunense) – forçar carga no mesmo dia | `uPDV.UI.EscolherCarga` | F5 sem pendência ou menu Utilitários → escolher grupos (clientes, produtos, preços…; incremental desde ULTIMAATU*); F6 confirma, Esc cancela. Não existe tela equivalente no 2030 (lá só “carga completa”) |

## Como as telas são geradas

Os `.dfm` de `src/ui` saem do conversor `tools/conversor-dfm/converter.py`. Ele lê os DFMs do 2030 e os
assets do design system e de `assets/marca`, troca as classes pela tabela acima, aplica as cores e embute os logos.

```
REM ORIG padrão = docs\Rotina2030_v36-main (neste repo). Só sobrescreva se precisar.
set DESIGN_SYSTEM_ASSETS=C:\Users\alessandro\Downloads\2030-eng-reversa\docs\design_system\assets
python tools\conversor-dfm\converter.py src\ui
```

Referência de telas e métodos: **`docs/Rotina2030_v36-main`**. DFMs ausentes no v36 (fallback
`FONTES_2030` = `2030-eng-reversa\fontes`) só entram se não houver equivalente no v36.

Ele gera também um `.json` com a lista de componentes. `declaracoes.py <arquivo.json>` imprime as
declarações dos campos para colar na classe do form. Ajustes manuais num `.dfm` devem ir para o
conversor, senão se perdem na próxima geração.

Para uma tela nova (sangria, suprimento, fechamento, consulta de pedidos etc.), parta do DFM
equivalente do 2030 pelo mesmo conversor. Não desenhe a tela do zero.
