# Smart POS: primeiro teste real (app + servidor Delphi)

Ambiente: Oracle de homologação (BDTESTE, owner TESTE) e SEFAZ-PA em homologação. O teste grava de verdade no BDTESTE
(PCNFSAID, PCPEDC/PCPEDI, PCMOV, PCPREST, PCMEIOSPAGTO, PCDETALHECUPOM, PCCAIXA).

## 1. Compilar a API no PC (Delphi 11.3)
1. `git pull` na `main` (o smart POS entrou pelo PR 11).
2. Na pasta `smartpos\api`: `boss install` (ou `git clone https://github.com/HashLoad/horse modules\horse`).
3. Confira se o `bin\` do PDV já tem as DLLs do Oracle (oci.dll e instantclient, via `tools\preparar-bin-deploy.ps1`).
4. Rode `compilar-api.bat`. Gera `smartpos\api\bin\PDV2030Api.exe` e copia as DLLs.
   É a primeira compilação: se der erro, mande o texto do erro (o mais provável é em nomes da API do ACBr).

## 2. Configurar
1. `copy PDV2030Api.ini.example bin\PDV2030Api.ini` e edite:
   - `[Servidor] ConfigPDV=` caminho do `bin\PDV2030.ini` do PDV Windows (Oracle BDTESTE e `[NFCe] Ambiente=H`).
   - `Segredo=` um texto longo qualquer. `ChaveRegistro=` vazio no teste.
   - `[Terminais]`: uma linha por aparelho, `SERIAL=NUMCAIXA;NUMCXFISCAL;CODFILIAL`.
     Use um caixa de teste que exista no PCCAIXA da filial e que NENHUM caixa Windows esteja usando (ex.: `SIMULADOR-01=801;801;1`, ajustado para a filial 8).
   - `[Cobrancas]` com os CODCOB do WinThor (D, CAR, PIX...).
2. Rode `bin\PDV2030Api.exe`. No navegador do PC: `http://localhost:9000/status` deve responder com "ponte (sem banco no servidor)".
3. Libere a porta 9000 no Firewall do Windows e anote o IP do PC na rede (ipconfig).
4. Certificado A1 e CSC precisam estar na rotina 535 da filial (é de lá que o POS recebe).

## 3. Instalar o app
- Celular Android qualquer: APK simulado https://github.com/aleinconnext/2030-jurunense/releases/download/smartpos-apk/pdv-smartpos-simulado.apk
  (cartão aprovado na tela, cupom aparece na tela). Mesmo Wi-Fi do PC.
- POS Getnet de verdade: Android Studio, variante `getnetDebug`, com a `libposdigital-*.aar` em `smartpos\android\app\libs\`.

## 4. Registrar o aparelho
No login, toque em **Configurar**: servidor `http://IP-DO-PC:9000`, número de série igual ao do `[Terminais]`
(no simulado, `SIMULADOR-01`), chave em branco. Salvar deve mostrar "Aparelho registrado".

## 5. Primeira carga
Toque em **Entrar** (sem matrícula vale): o app oferece a **primeira carga**. Pode levar minutos.
Ao fim, confira o resumo (PRODUTO, EMPREGADO etc. com linhas).

## 6. Primeiro login e venda
1. Entre com matrícula e senha do 2030 (a senha confere no EMPREGADO da carga).
2. **Nova venda** → bipe/busque um produto → cliente → pagar em **dinheiro** → finalizar.
3. Esperado: NFC-e autorizada na SEFAZ de homologação (passo verde com protocolo) e o cupom.
   Se aparecer "contingência", o servidor não transmitiu: veja o console do PDV2030Api.exe.
4. A venda vai ao WinThor pela fila: no menu, **Fila do servidor** mostra quantas faltam (deve ficar 0).
5. Conferir no BDTESTE: PCNFSAID da série do caixa de teste com o número da nota, PCPEDC/PCMOV/PCPREST e PCMEIOSPAGTO.

## 7. Depois (opcional)
Sangria e suprimento (senha de supervisor), PIX (se o Hub estiver na 535), venda assistida, e desligar o PC do servidor
no meio de uma venda para ver a contingência e o reenvio quando ele volta.
