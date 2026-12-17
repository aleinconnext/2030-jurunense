# Manual de Suporte — PDV 2030 Jurunense

Guia para o time de **suporte, implantação e parametrização**.  
Para o operador do caixa, use o [MANUAL-USUARIO.md](MANUAL-USUARIO.md).

**Programa:** `PDV2030.exe` (Win32)  
**Stack:** Delphi 11.3 · FireDAC · Firebird 2.5 local · Oracle WinThor · ACBr (NFC-e) · Payment Hub TOTVS (PIX)  
**Homologação Oracle:** `BDTESTE` / owner `TESTE` (não usar JURUTESTE — desatualizado)

---

## 1. Visão geral do ambiente

```
┌─────────────────┐     ON-LINE      ┌──────────────────────┐
│  PDV2030.exe    │ ───────────────► │  Oracle WinThor      │
│  (caixa Win32)  │   gravaonline /  │  (BDTESTE / prod)    │
│                 │   F5 / VA / W    └──────────────────────┘
│  Firebird 2.5   │
│  TSD_DADOS.GDB  │◄── cadastros locais, vendas off-line
└─────────────────┘
         │
         ├── SEFAZ-PA (NFC-e 65) via ACBr + A1 + CSC
         └── Payment Hub (PIX) — credenciais na rotina 535
```

O caixa **vende off-line** no Firebird e envia ao WinThor quando a rede está no ar.  
TEF SiTef ainda não está liberado (falta ambiente de testes).

---

## 2. Pré-requisitos por máquina de caixa

| Item | Detalhe |
|------|---------|
| SO | Windows 10/11 64-bit (aplicação **32-bit**) |
| Firebird | **2.5** instalado; `fbclient.dll` **32-bit** |
| Banco local | Cópia do `TSD_DADOS.GDB` do caixa (ODS 11.2) |
| Oracle Client | Instant Client (ou client completo) **32-bit** com `oci.dll` no path do `.ini` |
| Rede | Acesso ao host Oracle (ex. `10.1.1.241:1521`) e, para PIX, HTTPS até o Hub |
| Certificado | A1 `.pfx` + CSC/IdCSC SEFAZ-PA (só se NFC-e habilitada) |
| Pasta do PDV | Contém `PDV2030.exe`, `PDV2030.ini`, DLLs necessárias e, se houver, `Logo.png` / `Logo.jpg` |

### Checklist antes de instalar

- [ ] Firebird 2.5 rodando; serviço ou aplicativo aceita conexão local  
- [ ] `TSD_DADOS.GDB` no caminho definido no `.ini` (permissão de leitura/escrita)  
- [ ] `oci.dll` 32-bit testado (tnsping / EZConnect)  
- [ ] Usuário Oracle do caixa com privilégios de SELECT e, em produção, gravação das tabelas de venda  
- [ ] Número do caixa (`NUMCX` / `NUMCXFISCAL`) conferido em `PARAMETRO` e `PCCAIXA`  
- [ ] Backup do GDB antes do primeiro teste com escrita  

---

## 3. Instalação (passo a passo)

### 3.1 Copiar o programa

1. Crie a pasta do caixa, por exemplo:  
   `C:\PDV2030\` ou a pasta já usada pelo WinThor no terminal.
2. Copie para essa pasta:
   - `PDV2030.exe` (e DLLs que acompanharem o release)
   - Modelo `config/PDV2030.ini.example` → renomeie/copie como **`PDV2030.ini`** na **mesma pasta do .exe**
3. **Nunca** coloque o `PDV2030.ini` preenchido no Git / pasta compartilhada pública (contém senhas).

### 3.2 Configurar o `PDV2030.ini`

Abra o `.ini` e preencha as seções abaixo. Modelo completo: `config/PDV2030.ini.example`.

#### `[Firebird]` — banco local

| Chave | Exemplo / regra |
|-------|-----------------|
| `Servidor` | `localhost` |
| `Porta` | `3050` |
| `Banco` | Caminho absoluto do `.GDB` |
| `Usuario` / `Senha` | Em geral `SYSDBA` + senha do Firebird |
| `VendorLib` | `...\Firebird_2_5\bin\fbclient.dll` (**32-bit**) |

#### `[Oracle]` — WinThor

| Chave | Exemplo / regra |
|-------|-----------------|
| `Banco` | EZConnect: `host:porta/serviço` (ex. `10.1.1.241:1521/BDTESTE`) |
| `Usuario` / `Senha` | Usuário do WinThor (homolog: owner **TESTE**) |
| `VendorLib` | Caminho do `oci.dll` **32-bit** (Instant Client). Se o caminho da máquina de origem não existir, o PDV resolve sozinho (`bin\instantclient\`, `C:\instantclient*`, PATH). Client **64-bit** (ex. Oracle Client for Microsoft Tools) **não** serve — o `.exe` é Win32. |

#### `[PDV]`

| Chave | Uso |
|-------|-----|
| `ModoSenha` | `TextoPlano` (produção) · `SemValidacao` **somente** homologação |
| `DiasPedidosVA` | Janela de busca de pedidos assistidos (padrão `30`) |
| `SenhaADM` | Senha do **F2** Conf.Senha no login (padrão 2030: `PCINF1979`) |
| `DirAtualizacao` | Opcional (campo da tela F2) |

#### `[WinThor]`

| Chave | Uso |
|-------|-----|
| `VersaoRotina` | Gravado em `VERSAOROTINA` (máx. **20** caracteres). Padrão: `PDV2030-JURUNENSE0.3` |

#### `[NFCe]` — emissão SEFAZ

| Chave | Uso |
|-------|-----|
| `Habilitado` | `N` = não chama SEFAZ (venda grava/envia normalmente). `S` = emite NFC-e |
| `Ambiente` | `H` homologação · `P` produção (se vazio, usa `PARAMETRO.AMBIENTE`) |
| `Certificado` / `SenhaCertificado` | Caminho do `.pfx` A1 e senha |
| `IdCSC` / `CSC` | Token CSC da SEFAZ-PA |
| `Serie` | Série NFC-e; vazio = usa `NUMCXFISCAL` |
| `PathSchemas` | Pasta XSD NFe do ACBr |
| `PathXML` / `PathPDF` | Saída; relativo ao `.exe` se vazio |
| `SSLLib` | `4` = WinCrypt (recomendado com A1 em arquivo) |
| `ImprimirDANFE` | `S` / `N` |

> PIX **não** se configura no `.ini`. Credenciais vêm de `PCFILIAL` / `PARAMETRO` (rotina **535**).

### 3.3 Primeira abertura

1. Execute `PDV2030.exe`.
2. Login: matrícula + senha do `EMPREGADO` local (**maiúsculas**).
3. Confira o rodapé: filial, caixa, **ON-LINE** ou **OFF-LINE**.
4. Se Oracle falhar, o caixa pode seguir **OFF-LINE** (venda local + **W** depois).

### 3.4 Compilação (somente desenvolvimento)

No PC com Delphi 11.3 + ACBr + RxLib:

```bat
tools\compilar-pdv.bat
```

Saída: `bin\PDV2030.exe`. Ajuste paths de ACBr/Rx no `.bat` se o ambiente for diferente.

---

## 4. Parametrização no WinThor / banco local

### 4.1 Caixa (`PARAMETRO` no Firebird)

Campos críticos (valores típicos da loja Jurunense caixa **802**, filial **8**):

| Campo | Esperado / observação |
|-------|------------------------|
| `NUMCX` / `NUMCXFISCAL` | Número do caixa (ex. 802) |
| `CODFILIAL` | Filial (ex. `8`) |
| `TIPOIMP` | **`E`** = NFC-e (não usar ramos de ECF) |
| `CODBANCO` | Banco do caixa (ex. 800) — sangria/suprimento |
| `TIPO` | Posição do caixa (`A` aberto, etc.) |
| `CODFUNC` / `DTINICIO` | Preenchidos no login / abertura |
| `SENHASANGSUPR` | `S` = pede supervisor em sangria/suprimento |
| `PROXNUMAUX` | Próximo número de nota local |
| `UTILIZAPAYMENTHUB` | `S` libera PIX via Hub |
| `HUBBASEURL`, `HUBUSERNAME`, `HUBPASSWORD`, `HUBCLIENTID`, `HUBCLIENTSECRET`, `HUBTOKEN`, `HUBAPI` | Espelho do Hub (atualizado do Oracle no login se on-line) |
| `VINCULAPAGTONFE` | `S` = no XML NFC-e, meio digital com NSU (`tPag=99`) |

**Consulta (somente SELECT em desenvolvimento):**

```sql
SELECT NUMCX, NUMCXFISCAL, CODFILIAL, TIPOIMP, CODBANCO, TIPO,
       UTILIZAPAYMENTHUB, HUBBASEURL, VINCULAPAGTONFE
  FROM PARAMETRO;
```

### 4.2 Payment Hub / PIX (rotina 535)

A rotina **535** no WinThor parametriza filial + certificado + Hub. **Não** é tela de impressora.

1. Em `PCFILIAL` / `PARAMFILIAL`: `UTILIZAPAYMENTHUB = S` e URLs/usuário/senha/client do Hub.
2. Em `COBRANCA` (local e Oracle): cobrança **PIX** com `CARTEIRADIGITAL = 'S'`  
   (ex.: `CODCOB = PIX`, `CODCOBSEFAZ = 17`, `NOMECARTEIRADIGITAL = pix`).
3. No PDV: login on-line espelha Hub em `PARAMETRO` → no fechamento **F9** seleciona PIX → QR + polling até `APPROVED`.

Mensagens típicas se faltar parâmetro:

- *Filial não parametrizada para utilizar Hub de pagamentos. Configure na rotina 535.*
- *Filial não está com "Utiliza Payment Hub=Sim" e credenciais válidas na rotina 535.*

Detalhes de API: [PIX-PAYMENT-HUB.md](PIX-PAYMENT-HUB.md).

### 4.3 NFC-e

1. Certificado A1 e CSC na **535** / arquivos no caixa.
2. Preencher `[NFCe]` no `.ini` e `Habilitado=S`.
3. Conferir CNPJ/IE/endereço da filial (mesmo cadastro da 535).
4. Homologação SEFAZ-PA antes de produção (`Ambiente=H`).

Sem A1+CSC, mantenha `Habilitado=N`: a venda continua gravando no Firebird/Oracle.

### 4.4 Operadores e senhas

| Onde | Regra |
|------|--------|
| `EMPREGADO.SENHA` (Firebird) | Texto **maiúsculo**; o PDV converte a digitação |
| `EMPREGADO.CODFUNC` | = `PCEMPR.MATRICULA` |
| Supervisor (desconto, cancelar item/venda, sangria) | Tela de autorização; matrícula + senha de empregado com permissão |
| F2 no login | Senha ADM do `.ini` (`SenhaADM`) digitada no campo Senha |

Carga de empregados: flag `ATUALIZAEMPREGADO` no **F5**.

### 4.5 PCCAIXA (flags de carga)

O **F5** exporta o caixa e importa cadastros conforme flags `ATUALIZA*` em `PCCAIXA` do caixa.  
Lista completa: [IMPORTACAO-F5.md](IMPORTACAO-F5.md).

Extensão Jurunense: no mesmo dia, sem flag pendente, o F5 pergunta se força carga e quais grupos (clientes, produtos, preços, etc.).

---

## 5. Procedimentos de suporte no dia a dia

### 5.1 Checklist de abertura de um caixa novo / reinstalação

1. Backup do `TSD_DADOS.GDB`  
2. Instalar Firebird 2.5 + client Oracle 32-bit  
3. Copiar `.exe` + criar `PDV2030.ini`  
4. Testar login (ON-LINE)  
5. **F10** Início do dia  
6. **F5** carga (produtos/preços/formas) se bip falhar  
7. Venda teste em **dinheiro** → conferir Firebird (`NFSAID`) e Oracle (`PCNFSAID` / `NUMTRANSVENDA`)  
8. Se Hub ativo: venda teste **PIX** (F9) até QR  
9. Se NFC-e liberada: conferir autorização e pasta XML  

### 5.2 Caixa OFF-LINE

- Vendas gravam só no Firebird (`JAVALIDOU` não marcado).  
- Com rede de volta: **W** (Valida notas) → depois **F5** se precisar exportar sangria/meios.  
- Não apague o GDB sem backup: é a fonte das vendas pendentes.

**OFF-LINE logo após copiar a pasta `bin` para outro PC:** o `.ini` costuma trazer `VendorLib=C:\instantclient_...\oci.dll` da máquina antiga. Nesse PC novo o Oracle “funcionando” quase sempre é **64-bit** — o PDV não carrega. Solução: Instant Client **32-bit** instalado (ou pasta em `bin\instantclient\`) e reiniciar; o PDV atualiza o `VendorLib` sozinho se achar um `oci.dll` Win32. Clique no indicador OFF-LINE / “Reconectar no Oracle” para ver o diagnóstico.

### 5.3 Venda não sobe ao WinThor

1. Rodapé está ON-LINE?  
2. Rodar **W**.  
3. Conferir se a nota já existe em `PCNFSAID` (NUMNOTA + CODFILIAL + CAIXA + DTSAIDA).  
4. Ver erros ORA no log/mensagem (gatilhos inválidos em BDTESTE já ocorreram — ver [VENDA-BALCAO.md](VENDA-BALCAO.md)).  
5. `VERSAOROTINA` ≤ 20 caracteres.  

### 5.4 Produto não bipa / sem preço

- Rodar **F5** com produto/preço (carga completa de preço se o local estiver “seco”).  
- ~22 mil produtos podem ficar sem região de preço/tributação (comportamento igual ao 2030).  

### 5.5 Sangria / suprimento / F5

- Sangria (**J**) / suprimento (**O**) → `PCDETALHECUPOM` local + `PCMEIOSPAGTO`.  
- **F5** exporta para `PCVALECX` / `PCESTCR` / `PCMOVCR` no Oracle.  
- Preferir exportar **só movimentos do dia** se o GDB veio de cópia antiga com milhares de linhas históricas (risco de duplicar no BDTESTE).  

### 5.6 PIX: QR ok, status fica pending

- Normal até o cliente pagar no app.  
- Se a UI “não responde”: polling HTTP na thread da tela — aguardar ou **Esc** (estorna se necessário).  
- Estorno de nota já gravada: **F4** Controle NFC-e → estornar PIX da nota (quando aplicável).  

### 5.7 Venda assistida

- **Ctrl+E** → **L** localizar TV7 → **Enter** na grade inicia a venda → **F** finaliza
  (`P_FATURA_AUTOSERVICO_VA`, cria `PCCARREG`).  
- NF-e 55: rotina **1452** no WinThor, não no PDV.  
- Exige Oracle ON-LINE.  
- “É necessário validar os itens de Retirada Imediata…”: o pedido tem item `RI` de produto com
  `PCPRODUT.CONFERENOCHECKOUT = 'S'` e o caixa está com `PARAMETRO.VALIDARRI`. Conferir pelo **V** (bipagem) ou
  liberar com senha de supervisor.  
- “É necessário validar os itens de Lote…”: há item `RI` de produto com `PCPRODUT.ESTOQUEPORLOTE = 'S'` sem
  `PCPEDI.NUMLOTE`. Informar pelo **T** (grava `PCPEDI.NUMLOTE`/`CODAGREGACAO` e reserva `PCLOTE.QTRESERV`).  
- **M** modificar pedido / “Liberar para modificar”: dependem da rotina **4136** do WinThor; o PDV só avisa.  

---

## 6. Telas de suporte no próprio PDV

| Acesso | Uso |
|--------|-----|
| Login **F8** | Parâmetros (senha `Parâmetros`) — consulta `PARAMETRO` |
| Login **F2** | Conf.Senha ADM — Oracle / senha ADM / testar conexão; grava `[Oracle]` no `.ini` e pede reinício |
| Menu **M** / Parâmetros | Consulta parâmetros do caixa; F4 abre Config NFC-e |
| Utilitários → NFC-e → Configurações | Edita `[NFCe]` no `.ini` |
| **F4** Controle NFC-e | Notas do dia sem chave; estorno PIX |
| Utilitários → forçar carga | Escolha de grupos (extensão Jurunense) |

---

## 7. Segurança e boas práticas

| Faça | Não faça |
|------|----------|
| Manter `PDV2030.ini`, `.pfx`, senhas e CSC só na máquina do caixa | Versionar `PDV2030.ini`, certificados ou dumps com CPF |
| Backup do GDB antes de carga completa / teste de escrita | Usar `ModoSenha=SemValidacao` em produção |
| Homologar em **BDTESTE** / TESTE | Apontar caixa de teste para produção sem autorização |
| Mascarar CPF/nome em prints enviados ao time | Rodar scripts de UPDATE/DELETE no Oracle sem autorização |
| Rotacionar senhas se o `.ini` vazou (chat, ticket, Git) | Compartilhar `HUBPASSWORD` / client secret em e-mail aberto |

Escrita em Firebird/Oracle e execução do `.exe` em homologação: seguir a política interna (no projeto de desenvolvimento, só com autorização explícita).

---

## 8. Problemas conhecidos (homologação)

| Sintoma | Causa / ação |
|---------|----------------|
| `ORA-12899` em `VERSAOROTINA` | Texto > 20 chars — usar padrão `PDV2030-JURUNENSE0.3` |
| `ORA-00001` em PCMOV / PCMOVCOMPLE | Sequence `DFSEQ_PCMOVCOMPLE` atrás do MAX — o PDV consome NEXTVAL até passar do MAX |
| `ORA-00001` em `PCVALECX_PK` no F5 | Sequence de vale atrás do MAX — mesmo padrão no export |
| `ORA-04098` gatilhos inválidos | Ambiente BDTESTE — desabilitar gatilhos quebrados no TESTE (não é bug do PDV) |
| F5 longo “trava” a UI | Carga grande (cobrança/produtos); aguardar; não matar o processo no meio |
| `PCDETALHECUPOM.IMPORTADO` ainda `N` após export | Pode atrasar enquanto a carga segura o Firebird — conferir após o F5 terminar |

---

## 9. Matriz rápida: o que está pronto × bloqueado

| Função | Situação | Bloqueio típico |
|--------|----------|-----------------|
| Login, venda dinheiro, W, F5, sangria/suprimento, VA | Código pronto | Teste real / autorização |
| PIX Payment Hub | Código pronto; QR testado | Credenciais 535 + rede Hub; pagamento real APPROVED |
| NFC-e ACBr | Estrutura pronta | A1 + CSC SEFAZ-PA no `.ini` |
| TEF SiTef | Não liberado | IP/empresa/terminal SiTef de testes |
| ECF / Menu Fiscal / Leitura X | Fora de escopo (TIPOIMP E) | — |

---

## 10. Documentos relacionados

| Documento | Público |
|-----------|---------|
| [MANUAL-USUARIO.md](MANUAL-USUARIO.md) | Operador de caixa |
| [ARQUITETURA.md](ARQUITETURA.md) | Desenvolvimento / abertura do projeto |
| [VENDA-BALCAO.md](VENDA-BALCAO.md) | Gravação local + gravaonline |
| [OPERACAO-CAIXA.md](OPERACAO-CAIXA.md) | F10/F11, sangria, suspenso |
| [IMPORTACAO-F5.md](IMPORTACAO-F5.md) | Flags e exportação |
| [PIX-PAYMENT-HUB.md](PIX-PAYMENT-HUB.md) | API Hub / campos 535 |
| [PLANEJAMENTO.md](PLANEJAMENTO.md) | Roadmap e checklist de teste |
| [REGRAS-UI.md](REGRAS-UI.md) | Telas e mapeamento UI |
| `config/PDV2030.ini.example` | Modelo de configuração |
| `AGENTS.md` (raiz) | Memória completa do projeto (devs/agentes) |

---

## 11. Modelo de coleta de dados no chamado

Peça ao operador / loja:

1. Filial e **número do caixa** (rodapé)  
2. Matrícula do operador e horário  
3. ON-LINE ou OFF-LINE  
4. Número do cupom / `NUMNOTA` / mensagem de erro **completa**  
5. Se foi dinheiro, PIX ou assistida  
6. Print da tela (sem expor CPF completo)  
7. Em falha de rede/Oracle: resultado de ping / EZConnect do suporte  
8. Em NFC-e: ambiente H/P e se o XML foi gerado na pasta configurada  

---

*Manual interno de suporte e implantação. Atualizar quando mudar `.ini`, Hub, NFC-e ou procedimento de F5/W.*
