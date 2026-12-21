# Instalação do totem em um computador novo

O instalador leva o totem, o servidor da loja e as bibliotecas. No computador novo **não** é preciso
instalar Node.js, Delphi nem o WinThor.

## Gerar o instalador (neste PC de desenvolvimento)

1. Compile a API: `smartpos\api\compilar-api.bat`.
2. Em `autoservico\electron`, rode `npm install` e `npm run rebuild`.
3. Gere o pacote:

```bat
powershell -ExecutionPolicy Bypass -File autoservico\instalador\Gerar-Instalador.ps1
```

A pasta pronta fica em `autoservico\instalador\saida\Totem-Jurunense`. O zip ao lado serve para
levar de pendrive. Essa saída **não entra no git** (é grande e traz binários).

O gerador **não** copia `PDV2030.ini`, `PDV2030Api.ini`, certificado, senha nem o SQLite do totem.

## Instalar no computador novo

1. Copie a pasta `Totem-Jurunense` (ou descompacte o zip).
2. Dê dois cliques em `INSTALAR.bat`.
3. Clique em **Continuar**. O assistente passa da tela de boas-vindas para a pasta e segue até o fim.
4. Siga o assistente:
   - pasta (o padrão fica em `%LOCALAPPDATA%\Jurunense\Autosservico`);
   - serial do totem (`TOTEM-01`, `TOTEM-02`… cada totem com o seu);
   - tela do monitor;
   - servidor neste PC ou em outro computador;
   - se o servidor ficar neste PC: host, usuário e senha do WinThor.
5. No fim, clique em **Abrir o totem**.

## Primeira venda

1. Abra o painel `http://IP:9000/setup` (atalho **Painel da Loja**, se o servidor foi instalado aqui).
2. Entre com o usuário WinThor, libere o caixa do totem e mostre o QR.
3. No totem, leia o QR ou cole o texto `pdv2030://conectar?...`.
4. Espere a carga e entre com a matrícula e a senha do operador.

O atalho **Totem Jurunense** sobe o servidor (se estiver neste PC) e abre a tela cheia.
Se a opção de iniciar com o Windows ficou marcada, isso acontece sozinho ao ligar o computador.

## O que o instalador grava

| Pasta | Conteúdo |
|---|---|
| `Totem\` | programa, `autosservico.ini` e `dados\pdv2030.db` |
| `Api\` | `PDV2030Api.exe`, Instant Client, painel `/setup` e os `.ini` locais |

A carga do totem traz o cadastro inteiro. O `PDV2030.ini` guarda a configuração da API. O `PDV2030Api.ini` fica só com o `[ParametroCaixa]`.

Cartão no pinpad ainda não entra: no totem o pagamento real é o Pix do Hub, depois da rotina 535.
O `autosservico.ini` traz `ListarCarteiraDigital=N`, então o botão **Carteira digital** não aparece. A venda pode receber mais de uma forma até completar o total.
