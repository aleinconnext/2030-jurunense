unit uApi.Carga;

(* Carga do POS (o "F5" do smart POS), sem banco no servidor.

   O caixa Windows importa do WinThor para o GDB (TRepoImportacao.Importar). Aqui não há GDB: o
   servidor roda os mesmos SELECTs do Oracle e devolve as linhas ao POS, que grava no SQLite dele.
   Os flags e os períodos continuam no PCCAIXA de cada caixa (um POS = um NUMCAIXA), com os métodos
   públicos do TRepoImportacao (ExisteCargaPendente, AtivarCarga*, ConfirmaAtualizacao) sobre o banco
   de passagem, que recebe o PARAMETRO do POS (ULTIMAATU*, DATAHORAULTIMACARGA).

   Fluxo:
     POST /carga/plano      o POS manda o PARAMETRO dele; o servidor ativa a carga do dia (como o F5)
                            e devolve as etapas (tabela, chaves, carga completa ou só o que mudou).
     POST /carga/pagina     linhas de uma etapa, paginadas (ROW_NUMBER sobre as chaves).
     POST /carga/confirmar  depois que o POS gravou tudo: flags 'N' no PCCAIXA (ConfirmaAtualizacao).
   Se a rede cair no meio, nada foi confirmado e a próxima carga repete o mesmo período.

   Os SELECTs abaixo são cópia de src/repositorios/uPDV.Repo.Importacao.pas (lá são privados e a
   gravação usa UPDATE OR INSERT do Firebird). Ao mudar um SELECT lá, mudar aqui também. *)

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, System.Hash, Data.DB,
  FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Tipos, uApi.Passagem, uApi.Config;

{ Hash da senha do operador que vai ao POS (login local, sem rede):
  SHA-256 hex maiúsculo de "SERIAL|matrícula|SENHA" (serial e senha em maiúsculas). }
function HashSenhaOffline(const ASerial: string; ACodFunc: Integer; const ASenha: string): string;

function PlanoCarga(P: TPassagem; ACorpo: TJSONObject): TJSONObject;
function PaginaCarga(P: TPassagem; ACorpo: TJSONObject): TJSONObject;
function ConfirmarCarga(P: TPassagem; ACorpo: TJSONObject): TJSONObject;

implementation

uses
  System.StrUtils, System.Math, uPDV.Repo.Importacao, uApi.Json;

const
  SQL_ORA_PLANOPAGTO =
    'SELECT CODPLPAG, DESCRICAO, NVL(PRAZO1, 0) PRAZO1, NVL(PRAZO2, 0) PRAZO2, NVL(PRAZO3, 0) PRAZO3, ' +
    '       NVL(PERTXFIM, 0) PERTXFIM, NVL(PRAZO4, 0) PRAZO4, NVL(PRAZO5, 0) PRAZO5, NVL(PRAZO6, 0) PRAZO6, ' +
    '       NVL(PRAZO7, 0) PRAZO7, NVL(PRAZO8, 0) PRAZO8, NVL(PRAZO9, 0) PRAZO9, NVL(PRAZO10, 0) PRAZO10, ' +
    '       NVL(PRAZO11, 0) PRAZO11, NVL(DIASCARENCIA, 0) DIASCARENCIA, NVL(DIAFIXO, 0) DIAFIXO, ' +
    '       NVL(NUMEROPARCELASDIAFIXO, 0) NUMEROPARCELASDIAFIXO, NVL(PRAZO12, 0) PRAZO12, ' +
    '       TIPOVENDA, TIPOPRAZO, NVL(NUMDIAS, 0) NUMDIAS, NVL(OBSPLPAG, OBS) OBS, TIPOENTRADA, ' +
    '       FORMAPARCELAMENTO, NUMPARCELAS, NUMDIASCARENCIA, ' +
    '       DECODE(PCPLPAG.FORMAPARCELAMENTO, ''M'', PCPLPAG.NUMDIASCARTAO, 0) NUMDIASCARTAO, ' +
    '       DTVENC1, DTVENC2, DTVENC3, VLMINPARCELA, DIASMINPARCELA, DIASMAXPARCELA ' +
    '  FROM PCPLPAG ' +
    ' WHERE NVL(USAPLPAGAUTOSERVICO, ''S'') = ''S'' ' +
    '   AND NVL(PCPLPAG.STATUS, ''A'') = ''A'' ';
  SQL_ORA_PLANOPAGTO_FILIAL =
    '   AND NVL(CODFILIAL, ''99'') IN (:CODFILIAL, ''99'')';
  SQL_ORA_COBRANCA =
    'SELECT PCCOB.CODCOB, PCCOB.COBRANCA DESCRICAO, PCCOB.CODOPERADORACARTAO, PCCOB.TIPOOPERACAOTEF, ' +
    '       PCCOB.CODCOBSEFAZ, NVL(PCCOB.PAGCOMISSAO, ''N'') PAGCOMISSAO, PCOPERADORACARTAO.OPERADORA, ' +
    '       DECODE(PCCOB.CODCLICC, '''', 0, NULL, 0, PCCOB.CODCLICC) CODCLICC, ' +
    '       NVL(PCCOB.CODIGOBANDEIRA, 0) CODBANDEIRA, PCCOB.FLEXIVEL, PCCOB.TIPOPAGTOECF, PCCOB.BAIXACXBANCO, ' +
    '       PCCOB.CODMOEDA, PCCOB.CARTAO, PCCOB.NIVELVENDA, PCCOB.BOLETO, ' +
    '       REGEXP_REPLACE(NVL(PCCLIENT.CGCENT, PCCLINET_COB.CGCENT), ''[^0-9]'', '''') CNPJCREDENCCARTAO, ' +
    '       NVL(PCBANCO.VLTARIFABANCARIA, 0) VLTXBOLETO, PCCOB.CODBANDEIRAOPERADORACARTAO, ' +
    '       NVL(PCCOB.VALIDALIMCREDECF, ''S'') VALIDALIMCREDECF, PCCOB.NUMMAXPARCELAS, ' +
    '       NVL(PCCOB.CARTEIRADIGITAL, ''N'') CARTEIRADIGITAL, PCCOB.NOMECARTEIRADIGITAL, ' +
    '       DECODE(TRIM(NVL(PCCOB.DESCRICAOFORMAPAGTO, '''')), '''', PCCOB.COBRANCA, PCCOB.DESCRICAOFORMAPAGTO) ' +
    '         DESCRICAOFORMAPAGTO ' +
    '  FROM PCCOB, PCOPERADORACARTAO, PCCLIENT, PCBANCO, PCCLIENT PCCLINET_COB ' +
    ' WHERE NVL(EXPORTARECF, ''S'') = ''S'' ' +
    '   AND PCCOB.CODOPERADORACARTAO = PCOPERADORACARTAO.CODIGO(+) ' +
    '   AND PCOPERADORACARTAO.CODCLI = PCCLIENT.CODCLI(+) ' +
    '   AND PCCOB.CODBANCOTARIFA = PCBANCO.CODBANCO(+) ' +
    '   AND PCCOB.CODCLICC = PCCLINET_COB.CODCLI(+) ' +
    '   AND NVL(PCCOB.CODFILIAL, ''99'') IN (''99'', :CODFILIAL)';
  SQL_ORA_EMPREGADO =
    'SELECT NVL(E.MATRICULA, 0) CODFUNC, E.NOME, V.NOME NOMEVENDEDOR, E.USUARIOBD USUARIO, ' +
    '       NVL(E.CODSETOR, 0) CODSETOR, E.ADMISSAO, E.ENDERECO, E.BAIRRO, E.CIDADE, E.ESTADO, E.CEP, ' +
    '       E.FONE TELEFONE, DECRYPT(E.SENHABD, E.USUARIOBD) SENHA, NVL(E.CODUSUR, 0) CODVEND, ' +
    '       NVL(V.CODSUPERVISOR, 0) CODSUP, NVL(V.TIPOVEND, ''I'') TIPOVEND, NVL(V.PERCENT, 0) PERCENT, ' +
    '       E.DTEXPIRASENHA, E.SITUACAO, CASE V.BLOQUEIO WHEN ''N'' THEN ''A'' ELSE ''I'' END SITUACAO_RCA, ' +
    '       E.HASHSENHAWINTHOR ' +
    '  FROM PCEMPR E, PCUSUARI V ' +
    ' WHERE E.CODUSUR = V.CODUSUR(+) ' +
    '   AND (E.CODSETOR = (SELECT CODSETOROPERCX FROM PCCONSUM) ' +
    '        OR E.CODSETOR = (SELECT CODSETORFISCALCX FROM PCCONSUM)) ' +
    '   AND E.SENHABD IS NOT NULL ' +
    '   AND E.USUARIOBD IS NOT NULL ' +
    '   AND NVL(E.SITUACAO, ''A'') = ''A'' ' +
    'UNION ' +
    'SELECT ROWNUM * -1 CODFUNC, I.NOME, I.NOME NOMEVENDEDOR, NULL USUARIO, 0 CODSETOR, NULL ADMISSAO, ' +
    '       I.ENDERECO, I.BAIRRO, I.CIDADE, I.ESTADO, I.CEP, I.TELEFONE1 TELEFONE, NULL SENHA, I.CODUSUR CODVEND, ' +
    '       I.CODSUPERVISOR CODSUP, I.TIPOVEND, I.PERCENT, NULL DTEXPIRASENHA, ''I'' SITUACAO, ' +
    '       CASE I.BLOQUEIO WHEN ''N'' THEN ''A'' ELSE ''I'' END SITUACAO_RCA, NULL HASHSENHAWINTHOR ' +
    '  FROM PCUSUARI I ' +
    ' WHERE NOT EXISTS (SELECT CODUSUR FROM PCEMPR WHERE CODUSUR = I.CODUSUR ' +
    '                      AND ((PCEMPR.CODSETOR = (SELECT CODSETOROPERCX FROM PCCONSUM)) ' +
    '                        OR (PCEMPR.CODSETOR = (SELECT CODSETORFISCALCX FROM PCCONSUM))))';
  SQL_ORA_TRIBUTACAO =
    'SELECT CODST CODTRIBUT, NVL(IVA, 0) IVA, NVL(ALIQICMS1, 0) ALIQICMS1, NVL(PERCBASEREDST, 0) PERCBASEREDST, ' +
    '       NVL(ALIQICMS2, 0) ALIQICMS2, NVL(PERDESCCUSTO, 0) PERDESCCUSTO, SITTRIBUT, SITTRIBUTECF, ' +
    '       PERACRESCIMOFUNCEP, NVL(CODICM, 0) ALIQICMS, NVL(PERCBASERED, 0) PERBASERED, PERCTRIBUTOS, ' +
    '       DECODE(NVL(PCTRIBUT.UTILIZAPERCBASEREDPF, ''N''), ''S'', NVL(PCTRIBUT.PERCBASEREDCONSUMIDOR, 0), ' +
    '              NVL(PCTRIBUT.PERCBASERED, 0)) PERCBASEREDCONSUMIDOR, ' +
    '       NVL(UTILIZAPERCBASEREDPF, ''N'') UTILIZAPERCBASEREDPF, ' +
    '       NVL(CODFISCAL, 0) CODFISCALEST, NVL(CODFISCALINTER, 0) CODFISCALINTER, ' +
    '       NVL(CODFISCALPF, 0) CODFISCALESTPF, NVL(CODFISCALINTERPF, 0) CODFISCALINTERPF, ' +
    '       NVL(INDICEST, 0) INDICEST, NVL(PERDESTAB, 0) PERDESTAB, NVL(PAUTA, 0) PAUTA, ' +
    '       NVL(CODICMPF, 0) CODICMPF, OBS, CODECF OBSTRIBUT, CODECFREDUZIDO, NVL(CODICMTAB, 0) CODICMTAB, ' +
    '       NVL(CODICMTABPF, 0) CODICMTABPF, NVL(PCTRIBUT.PERDESCICMISENCAO, 0) PERDESCICMISENCAO, ' +
    '       NVL(PCTRIBUT.ALIQICMSEFETIVO, 0) ALIQICMSEFETIVO ' +
    '  FROM PCTRIBUT';
  SQL_ORA_PRODUTO =
    'SELECT PCPRODUT.CODPROD, PCPRODUT.CODEPTO, PCPRODUT.CODEPTO CODEPTO2, PCPRODUT.CODSEC CODSEC2, ' +
    '       PCPRODUT.NBM, PCPRODUT.CODCEST, PCPRODUT.CODNCMEX, NVL(PCPRODUT.UNIDADETRIB, PCPRODUT.UNIDADE) UNIDADETRIB, ' +
    '       DECODE(NVL(PCPRODUT.FATORCONVTRIB, 0), 0, 1, PCPRODUT.FATORCONVTRIB) FATORCONVTRIB, ' +
    '       NVL(PCPRODUT.PERPIS, 0) PERPIS, NVL(PCPRODUT.PERCOFINS, 0) PERCOFINS, NVL(PCPRODUT.DV, 0) DV, ' +
    '       PCPRODUT.DIRFOTOPROD, PCPRODUT.DESCRICAO, PCPRODUT.TIPOESTOQUE, PCPRODUT.TIPOMERC, ' +
    '       PCPRODUT.DTCADASTRO, DECODE(NVL(PCPRODUT.QTUNITCX, 0), 0, 1, PCPRODUT.QTUNITCX) QTUNITCX, ' +
    '       DECODE(NVL(PCPRODUT.QTUNIT, 0), 0, 1, PCPRODUT.QTUNIT) QTUNIT, NVL(PCPRODUT.PESOBRUTO, 0) PESO, ' +
    '       NVL(PCPRODUT.VOLUME, 0) VOLUME, NVL(PCPRODUT.CODFORNEC, 0) CODFORNECPRINC, ' +
    '       NVL(PCPRODUT.CODPRODPRINC, 0) CODPRODPRINC, NVL(PCPRODUT.TEMREPOS, 0) TEMREPOS, PCPRODUT.OBS, ' +
    '       NVL(PCPRODFILIAL.ACEITAVENDAFRACAO, NVL(PCPRODUT.ACEITAVENDAFRACAO, ''N'')) ACEITAVENDAFRACAO, ' +
    '       PCPRODUT.CLASSE, NVL(PCPRODUT.PCOMINT1, 0) PERCOMINT, NVL(PCPRODUT.ANP, 0) ANP, ' +
    '       PCPRODUT.CODINTERNO, NVL(PCPRODUT.IMPORTADO, ''N'') IMPORTADO, ' +
    '       NVL(PCPRODUT.ESTOQUEPORLOTE, ''N'') ESTOQUEPORLOTE, PCPRODUT.CODCATEGORIA, PCPRODUT.CODFORNEC, ' +
    '       PCPRODUT.CODMARCA, PCPRODUT.CODSUBCATEGORIA, ' +
    '       NVL(PCPRODFILIAL.CONTROLANUMSERIE, ''N'') CONTROLANUMSERIE, PCPRODUT.FRETEESPECIAL, PCMARCA.MARCA, ' +
    '       NVL(PCPRODFILIAL.ORIGMERCTRIB, 0) ORIGMERCTRIB, NVL(PCPRODUT.PCOMEXT1, 0) PCOMEXT1, ' +
    '       NVL(PCPRODUT.PCOMREP1, 0) PCOMREP1, PCPRODUT.DTULTALTCOM DTULTALTER, PCPRODUT.DTEXCLUSAO, ' +
    '       PCPRODUT.CODSITTRIBPISCOFINS, NVL(PCPRODFILIAL.INDESCALARELEVANTE, ''S'') INDESCALARELEVANTE, ' +
    '       PCPRODFILIAL.CNPJFABRICANTE, PCPRODFILIAL.FABRICANTE, ' +
    '       NVL(PCPRODFILIAL.MULTIPLO, PCPRODUT.MULTIPLO) MULTIPLO, ' +
    '       NVL(PCPRODFILIAL.PERCALIQVIGINT, 0) PERCALIQVIGINT, NVL(PCPRODFILIAL.PERCALIQVIGEXT, 0) PERCALIQVIGEXT, ' +
    '       NVL(PCPRODUT.PGLP, 0) PGLP, NVL(PCPRODUT.PGNN, 0) PGNN, NVL(PCPRODUT.PGNI, 0) PGNI, ' +
    '       TRIM(PCPRODUT.INFORMACOESTECNICAS) INFORMACOESTECNICAS, ' +
    '       NVL(PCPRODUT.ENVIAINFTECNICANFE, ''N'') ENVIAINFTECNICANFE, PCPRODUT.DESCANP, PCPRODUT.VPART, ' +
    '       DECODE(NVL(PCPRODUT.REVENDA, ''S''), ''S'', NVL(PCPRODFILIAL.REVENDA, ''S''), ''N'') REVENDA, ' +
    '       DECODE(NVL(PCPRODUT.OBS, ''L''), ''PV'', ''S'', NVL(PCPRODFILIAL.PROIBIDAVENDA, ''N'')) PROIBIDAVENDA, ' +
    '       PCPRODUT.CODAUXILIARTRIB CODBARRATRIB ' +
    '  FROM PCPRODUT, PCEST, PCMARCA, PCPRODFILIAL ' +
    ' WHERE PCPRODUT.CODPROD = PCEST.CODPROD ' +
    '   AND PCPRODUT.CODMARCA = PCMARCA.CODMARCA(+) ' +
    '   AND PCEST.CODFILIAL = :CODFILIAL ' +
    '   AND PCPRODUT.CODPROD = PCPRODFILIAL.CODPROD ' +
    '   AND PCPRODFILIAL.CODFILIAL = PCEST.CODFILIAL ';
  SQL_ORA_PRODUTO_PERIODO =
    '   AND ((TRUNC(PCPRODUT.DTCADASTRO) BETWEEN :DTINICIO AND :DTFIM) OR ' +
    '        (TRUNC(PCPRODUT.DTULTALTER) BETWEEN :DTINICIO AND :DTFIM) OR ' +
    '        (TRUNC(PCPRODUT.DTULTALTCOM) BETWEEN :DTINICIO AND :DTFIM)) ';
  SQL_ORA_PCTABTRIB =
    'SELECT T.CODPROD, T.CODFILIALNF, T.UFDESTINO, T.CODST, T.CODTRIBPISCOFINS ' +
    '  FROM PCTABTRIB T, PCPRODUT ' +
    ' WHERE T.CODPROD = PCPRODUT.CODPROD ' +
    '   AND T.CODFILIALNF = :CODFILIAL ' +
    '   AND T.CODST IS NOT NULL ';
  SQL_ORA_PCTABTRIB_PERIODO =
    '   AND ((TRUNC(PCPRODUT.DTCADASTRO) BETWEEN :DTINICIO AND :DTFIM) OR ' +
    '        (TRUNC(PCPRODUT.DTULTALTER) BETWEEN :DTINICIO AND :DTFIM) OR ' +
    '        (TRUNC(PCPRODUT.DTULTALTCOM) BETWEEN :DTINICIO AND :DTFIM) OR ' +
    '        (TRUNC(T.DTULTALTER) BETWEEN :DTINICIO AND :DTFIM)) ';
  SQL_ORA_TABPR =
    'SELECT P.CODPROD, P.NUMREGIAO, P.CODST, P.CODTRIBPISCOFINS ' +
    '  FROM PCTABPR P, PCPRODUT ' +
    ' WHERE P.CODPROD = PCPRODUT.CODPROD ' +
    '   AND P.NUMREGIAO = :NUMREGIAO ' +
    '   AND P.CODST IS NOT NULL ';
  SQL_ORA_PRECOPOREMBALAGEM =
    'SELECT NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''FIL_PRECOPOREMBALAGEM'', :CODFILIAL), ' +
    '           PARAMFILIAL.OBTERCOMOVARCHAR2(''CON_PRECOPOREMBALAGEM'')) PRECOPOREMBALAGEM FROM DUAL';
  SQL_ORA_PROMOCAO_VIGENTE =
    '       OR EXISTS (SELECT 1 FROM PCPRECOPROM ' +
    '                   WHERE TRUNC(:DTULTIMACARGA) BETWEEN DTINICIOVIGENCIA AND DTFIMVIGENCIA ' +
    '                     AND PCPRECOPROM.CODPROD = PCPRODUT.CODPROD)) ';
  SQL_ORA_ESTOQUE_REGIAO =
    'SELECT PCPRODUT.CODPROD, PCEST.CODFILIAL, NVL(PCEST.QTESTGER, 0) QTESTGER, ' +
    '       NVL(PCEST.CUSTOULTENT, 0) CUSTOULTENT, NVL(PCEST.CUSTOCONT, 0) CUSTOCONT, ' +
    '       NVL(PCEST.CUSTOREAL, 0) CUSTOREAL, NVL(PCEST.CUSTOFIN, 0) CUSTOFIN, NVL(PCEST.CUSTOREP, 0) CUSTOREP, ' +
    '       NVL(PCEST.VLICMSBCR, 0) VLICMSBCR, NVL(PCEST.BASEICMSBCR, 0) BASEICMSBCR ' +
    '  FROM PCTABPR, PCEST, PCPRODUT, PCSECAO, PCEMBALAGEM ' +
    ' WHERE PCTABPR.CODPROD = PCPRODUT.CODPROD ' +
    '   AND PCPRODUT.CODPROD = PCEST.CODPROD ' +
    '   AND PCEST.CODPROD = PCEMBALAGEM.CODPROD(+) ' +
    '   AND PCEST.CODFILIAL = PCEMBALAGEM.CODFILIAL(+) ' +
    '   AND PCPRODUT.CODSEC = PCSECAO.CODSEC ' +
    '   AND PCEST.CODFILIAL = :CODFILIAL ' +
    '   AND PCTABPR.NUMREGIAO IN (SELECT NUMREGIAO FROM PCFILIAL WHERE CODIGO = :CODFILIAL) ' +
    '   AND PCPRODUT.DTEXCLUSAO IS NULL ' +
    '%s' +
    ' GROUP BY PCPRODUT.CODPROD, PCEST.CODFILIAL, PCEST.QTESTGER, PCEST.CUSTOULTENT, PCEST.CUSTOCONT, ' +
    '          PCEST.CUSTOREAL, PCEST.CUSTOFIN, PCEST.CUSTOREP, PCEST.VLICMSBCR, PCEST.BASEICMSBCR';
  SQL_ORA_ESTOQUE_REGIAO_PERIODO =
    '   AND ((TRUNC(PCTABPR.DTULTALTPVENDA) BETWEEN TRUNC(:DTINICIO) AND TRUNC(:DTFIM)) ' +
    '       OR (TRUNC(PCPRODUT.DTULTALTCOM) BETWEEN TRUNC(:DTINICIO) AND TRUNC(:DTFIM)) ' +
    '       OR (TRUNC(PCEMBALAGEM.DTULTALT) BETWEEN TRUNC(:DTINICIO) AND TRUNC(:DTFIM)) ' +
    '       OR (TRUNC(PCPRODUT.DTULTALTER) BETWEEN TRUNC(:DTINICIO) AND TRUNC(:DTFIM)) ' +
    SQL_ORA_PROMOCAO_VIGENTE;
  SQL_ORA_EMBALAGEM_REGIAO_P1 =
    'SELECT NVL(PCTABPR.CODPROD, 0) CODPROD, NVL(PCPRODUT.CODAUXILIAR, 0) CODAUXILIAR, PCPRODUT.EMBALAGEM, ' +
    '       PCPRODUT.UNIDADE, NVL(PCPRODUT.QTUNIT, 0) QTUNIT, 0 QTUNIT_EMBALAGEM, PCTABPR.DTULTALTPVENDA, ' +
    '       PCTABPR.PVENDA%0:s PVENDA, NVL(PCTABPR.PERDESCMAX, 0) PERDESCMAXCUPOM, NVL(PCSECAO.QTMAX, 0) QTMAXVENDA, ' +
    '       NVL(PCTABPR.EXCLUIDO, ''N'') EXCLUIDO, ROUND(NVL(PCTABPR.PRECOREVISTA, 0), 2) PRECOREVISTA, ' +
    '       PCTABPR.DTVALPREVISTA, ' +
    '       CASE WHEN PCPRODFILIAL.ATIVO = ''N'' THEN PCPRODUT.DTULTALTER ELSE NULL END DTINATIVO ' +
    '  FROM PCTABPR, PCEST, PCPRODUT, PCSECAO, PCPRODFILIAL ' +
    ' WHERE PCTABPR.CODPROD = PCPRODUT.CODPROD ' +
    '   AND PCPRODUT.CODPROD = PCEST.CODPROD ' +
    '   AND PCPRODUT.CODSEC = PCSECAO.CODSEC ' +
    '   AND PCEST.CODFILIAL = :CODFILIAL ' +
    '   AND PCPRODFILIAL.CODPROD = PCEST.CODPROD ' +
    '   AND PCPRODFILIAL.CODFILIAL = PCEST.CODFILIAL ' +
    '   AND PCTABPR.NUMREGIAO IN (SELECT NUMREGIAO FROM PCFILIAL WHERE CODIGO = :CODFILIAL) ' +
    '   AND NVL(PCPRODUT.CODAUXILIAR, 0) > 0 ' +
    '   AND PCPRODUT.DTEXCLUSAO IS NULL ' +
    '%1:s%2:s';
  SQL_ORA_EMBALAGEM_REGIAO_P1_PERIODO =
    '   AND ((TRUNC(PCTABPR.DTULTALTPVENDA) BETWEEN TRUNC(:DTINICIO) AND TRUNC(:DTFIM)) ' +
    '       OR (TRUNC(PCPRODUT.DTULTALTCOM) BETWEEN TRUNC(:DTINICIO) AND TRUNC(:DTFIM)) ' +
    SQL_ORA_PROMOCAO_VIGENTE;
  SQL_ORA_EMBALAGEM_REGIAO_SEM_EMB =
    '   AND NOT EXISTS (SELECT CODPROD FROM PCEMBALAGEM ' +
    '                    WHERE PCEMBALAGEM.CODPROD = PCPRODUT.CODPROD ' +
    '                      AND PCEMBALAGEM.CODFILIAL = PCEST.CODFILIAL) ';
  SQL_ORA_EMBALAGEM_REGIAO_P2 =
    'UNION ' +
    'SELECT PCTABPR.CODPROD, NVL(PCEMBALAGEM.CODAUXILIAR, 0) CODAUXILIAR, ' +
    '       NVL(PCEMBALAGEM.EMBALAGEM, PCPRODUT.EMBALAGEM) EMBALAGEM, ' +
    '       NVL(PCEMBALAGEM.UNIDADE, PCPRODUT.UNIDADE) UNIDADE, NVL(PCPRODUT.QTUNIT, 0) QTUNIT, ' +
    '       NVL(PCEMBALAGEM.QTUNIT, 0) QTUNIT_EMBALAGEM, PCTABPR.DTULTALTPVENDA, PCTABPR.PVENDA%0:s PVENDA, ' +
    '       NVL(PCTABPR.PERDESCMAX, 0) PERDESCMAXCUPOM, NVL(PCSECAO.QTMAX, 0) QTMAXVENDA, ' +
    '       NVL(PCTABPR.EXCLUIDO, ''N'') EXCLUIDO, ROUND(NVL(PCTABPR.PRECOREVISTA, 0), 2) PRECOREVISTA, ' +
    '       PCTABPR.DTVALPREVISTA, PCEMBALAGEM.DTINATIVO ' +
    '  FROM PCTABPR, PCEST, PCPRODUT, PCSECAO, PCEMBALAGEM ' +
    ' WHERE PCTABPR.CODPROD = PCPRODUT.CODPROD ' +
    '   AND PCPRODUT.CODPROD = PCEST.CODPROD ' +
    '   AND PCPRODUT.CODSEC = PCSECAO.CODSEC ' +
    '   AND PCEST.CODFILIAL = :CODFILIAL ' +
    '   AND PCPRODUT.CODPROD = PCEMBALAGEM.CODPROD ' +
    '   AND PCEST.CODFILIAL = PCEMBALAGEM.CODFILIAL ' +
    '   AND PCTABPR.NUMREGIAO IN (SELECT NUMREGIAO FROM PCFILIAL WHERE CODIGO = :CODFILIAL) ' +
    '   AND PCPRODUT.DTEXCLUSAO IS NULL ' +
    '%1:s';
  SQL_ORA_EMBALAGEM_REGIAO_P2_PERIODO =
    '   AND ((TRUNC(PCTABPR.DTULTALTPVENDA) BETWEEN TRUNC(:DTINICIO) AND TRUNC(:DTFIM)) ' +
    '       OR (TRUNC(PCEMBALAGEM.DTULTALT) BETWEEN TRUNC(:DTINICIO) AND TRUNC(:DTFIM)) ' +
    SQL_ORA_PROMOCAO_VIGENTE;
  SQL_ORA_EMBALAGEM_REGIAO =
    'SELECT X.CODAUXILIAR CODBARRA, X.CODPROD, X.EXCLUIDO, X.PRECOREVISTA, X.DTVALPREVISTA, X.EMBALAGEM, ' +
    '       X.UNIDADE, ' +
    '       CASE WHEN :VENDAPOREMBALAGEM = ''S'' AND X.QTUNIT_EMBALAGEM > 0 THEN X.QTUNIT_EMBALAGEM ELSE 1 END ' +
    '         QTUNIT, ' +
    '       CASE WHEN :VENDAPOREMBALAGEM = ''S'' AND X.QTUNIT_EMBALAGEM > 0 AND X.QTUNIT > 0 ' +
    '            THEN ROUND(X.PVENDA * X.QTUNIT_EMBALAGEM / X.QTUNIT, 2) ELSE X.PVENDA END PVENDA, ' +
    '       X.DTULTALTPVENDA, X.QTMAXVENDA, X.PERDESCMAXCUPOM PERDESCMAX, 0 POFERTA, ' +
    '       CAST(NULL AS DATE) DTOFERTAINI, CAST(NULL AS DATE) DTOFERTAFIM, X.DTINATIVO X_EXCLUIR ' +
    '  FROM (%s) X ' +
    ' WHERE X.CODAUXILIAR > 0 ' +
    ' ORDER BY X.CODAUXILIAR';
  SQL_ORA_ESTOQUE_EMBALAGEM =
    'SELECT PCEST.CODPROD, PCEST.CODFILIAL, NVL(PCEST.QTESTGER, 0) QTESTGER, ' +
    '       NVL(PCEST.CUSTOULTENT, 0) CUSTOULTENT, NVL(PCEST.CUSTOCONT, 0) CUSTOCONT, ' +
    '       NVL(PCEST.CUSTOREAL, 0) CUSTOREAL, NVL(PCEST.CUSTOFIN, 0) CUSTOFIN, NVL(PCEST.CUSTOREP, 0) CUSTOREP, ' +
    '       NVL(PCEST.VLICMSBCR, 0) VLICMSBCR, NVL(PCEST.BASEICMSBCR, 0) BASEICMSBCR ' +
    '  FROM PCEMBALAGEM, PCEST, PCPRODUT ' +
    ' WHERE PCEMBALAGEM.CODPROD = PCPRODUT.CODPROD ' +
    '   AND PCPRODUT.CODPROD = PCEST.CODPROD ' +
    '   AND PCEMBALAGEM.CODFILIAL = PCEST.CODFILIAL ' +
    '   AND PCEST.CODFILIAL = :CODFILIAL ' +
    '   AND PCPRODUT.DTEXCLUSAO IS NULL ' +
    '%s' +
    ' GROUP BY PCEST.CODPROD, PCEST.CODFILIAL, PCEST.QTESTGER, PCEST.CUSTOULTENT, PCEST.CUSTOCONT, ' +
    '          PCEST.CUSTOREAL, PCEST.CUSTOFIN, PCEST.CUSTOREP, PCEST.VLICMSBCR, PCEST.BASEICMSBCR';
  SQL_ORA_EMBALAGEM_PERIODO =
    '   AND ((TRUNC(PCEMBALAGEM.DTULTALTPVENDA) BETWEEN :DTINICIO AND :DTFIM) ' +
    '       OR (TRUNC(PCEMBALAGEM.DTULTALT) BETWEEN :DTINICIO AND :DTFIM) ' +
    '       OR (TRUNC(PCEMBALAGEM.DTULTALTCOM) BETWEEN :DTINICIO AND :DTFIM) ' +
    SQL_ORA_PROMOCAO_VIGENTE;
  SQL_ORA_EMBALAGEM_EMB =
    'SELECT PCEMBALAGEM.CODAUXILIAR CODBARRA, PCEMBALAGEM.CODPROD, ''N'' EXCLUIDO, 0 PRECOREVISTA, ' +
    '       CAST(NULL AS DATE) DTVALPREVISTA, PCEMBALAGEM.EMBALAGEM, PCEMBALAGEM.UNIDADE, ' +
    '       CASE WHEN :VENDAPOREMBALAGEM = ''S'' AND NVL(PCEMBALAGEM.QTUNIT, 0) > 0 ' +
    '            THEN PCEMBALAGEM.QTUNIT ELSE 1 END QTUNIT, ' +
    '       COLUNA_PRECO(BUSCAPRECOS(PCEMBALAGEM.CODFILIAL, PCFILIAL.NUMREGIAO, PCEMBALAGEM.CODAUXILIAR, ' +
    '         SYSDATE), ''PVENDA'') PVENDA, ' +
    '       PCEMBALAGEM.DTULTALTPVENDA, NVL(PCEMBALAGEM.QTMAXVENDA, 0) QTMAXVENDA, ' +
    '       NVL(PCPRODUT.PERCDESC, 0) PERDESCMAX, ROUND(NVL(PCEMBALAGEM.POFERTA, 0), 2) POFERTA, ' +
    '       PCEMBALAGEM.DTOFERTAINI, PCEMBALAGEM.DTOFERTAFIM, PCEMBALAGEM.DTINATIVO X_EXCLUIR ' +
    '  FROM PCEMBALAGEM, PCEST, PCPRODUT, PCFILIAL ' +
    ' WHERE PCEMBALAGEM.CODPROD = PCPRODUT.CODPROD ' +
    '   AND PCPRODUT.CODPROD = PCEST.CODPROD ' +
    '   AND PCEMBALAGEM.CODFILIAL = PCEST.CODFILIAL ' +
    '   AND PCEST.CODFILIAL = :CODFILIAL ' +
    '   AND PCFILIAL.CODIGO = PCEST.CODFILIAL ' +
    '   AND NVL(PCEMBALAGEM.CODAUXILIAR, 0) > 0 ' +
    '   AND PCPRODUT.DTEXCLUSAO IS NULL ' +
    '%s' +
    ' ORDER BY PCEMBALAGEM.CODAUXILIAR';
  SQL_ORA_CLIENTE =
    'SELECT C.CODCLI, C.CLIENTE, C.CGCENT CPFCNPJ, C.TIPOFJ, C.DTCADASTRO, NVL(C.LIMCRED, 0) LIMCRED, C.VIP, ' +
    '       C.CONSUMIDORFINAL, C.DTULTCOMP, C.DTEXCLUSAO, C.DTBLOQ, C.BLOQUEIO BLOQ, C.OBSCREDITO, ' +
    '       C.ENDERENT ENDERECO, C.BAIRROENT BAIRRO, C.MUNICENT CIDADE, C.ESTENT ESTADO, C.CEPENT CEP, ' +
    '       C.TELENT TELEFONE, C.DTULTALTER, C.IEENT IE, C.FANTASIA, ' +
    '       NVL(C.LIMCRED, 0) - NVL(A.VLAPAGAR, 0) VLDISP, C.CODPRACA, PR.NUMREGIAO, ' +
    '       C.CODUSUR1 CODVEND, U.CODSUPERVISOR CODSUP, C.CODPLPAG, C.PLPAGNEG, C.CODCOB, ' +
    '       C.COMPLEMENTOENT, C.VALIDARMULTIPLOVENDA, C.OBS, C.OBS2, C.OBS3, C.OBS4, C.OBS5, U.TIPOVEND, ' +
    '       C.NUMEROENT, C.TIPODOCUMENTO, CI.NOMECIDADE, CI.CODIBGE, C.SULFRAMA, C.ACEITACHTERCEIROS, ' +
    '       C.ACEITAVENDAFRACAO, C.BAIRROCOM, C.BLOQUEIOSEFAZPED, C.CALCULAST, C.CLIATACADO, C.CLIENTEFONTEST, ' +
    '       C.CODATV1, C.CODCIDADE, C.CODCLIPRINC, C.CODHIST, C.CODREDE, C.CODUSUR1, C.CONTRIBUINTE, ' +
    '       C.DTULTALTERCLIESP, C.DTVALIDADECONV, C.EMAIL, C.ENDERCOM, C.ESTCOM, C.ISENTOICMS, C.IVAFONTE, ' +
    '       C.MUNICCOM, C.NUMCARTAOFIDELIDADE, C.ORGAOPUB, C.PARTICIPAFUNCEP, C.RG, C.TELCOM, C.TIPOEMPRESA, ' +
    '       C.USAIVAFONTEDIFERENCIADO, C.UTILIZAIESIMPLIFICADA, C.CGCENTREGA, C.NUMEROCOM, C.COMPLEMENTOCOM, ' +
    '       C.CEPCOM, C.CODPAIS, C.PISCOFINSCUMULATIVO, C.EMAILNFE ' +
    '  FROM PCCLIENT C, PCPRACA PR, PCUSUARI U, PCCIDADE CI, ' +
    '       (SELECT CODCLI, SUM(NVL(VALOR, 0)) VLAPAGAR FROM PCPREST WHERE DTPAG IS NULL GROUP BY CODCLI) A ' +
    ' WHERE C.CODPRACA = PR.CODPRACA(+) ' +
    '   AND C.CODUSUR1 = U.CODUSUR(+) ' +
    '   AND C.CODCIDADE = CI.CODCIDADE(+) ' +
    '   AND C.CODCLI = A.CODCLI(+) ';
  SQL_ORA_CLIENTE_COMPLETA =
    '   AND C.DTEXCLUSAO IS NULL ';
  SQL_ORA_CLIENTE_PERIODO =
    '   AND ((TRUNC(C.DTCADASTRO) BETWEEN :DTINICIO AND :DTFIM) OR ' +
    '        (TRUNC(C.DTULTALTER) BETWEEN :DTINICIO AND :DTFIM) OR ' +
    '        (TRUNC(C.DTULTCOMP) BETWEEN :DTINICIO AND :DTFIM)) ';

  TODOS_FLAGS: array[0..13] of string = (
    'ATUALIZAPCCOMISSAOUSUR', 'ATUALIZAPCCOMISSAOPLPAG', 'ATUALIZACESTABASICA', 'ATUALIZAPLANO',
    'ATUALIZAFORMAPG', 'ATUALIZAEMPREGADO', 'ATUALIZALAYOUT', 'ATUALIZASETOR', 'ATUALIZATRIBUTACAO',
    'ATUALIZACLIENTE', 'ATUALIZACFO', 'ATUALIZAPRODUTO', 'ATUALIZAPRECOEMBALAGEM', 'ATUALIZAPRECOREGIAO');

  TAMANHO_PAGINA_PADRAO = 3000;
  TAMANHO_PAGINA_MAXIMO = 10000;

type
  { O que a carga precisa saber do caixa: PARAMETRO (do POS + WinThor) e PCCAIXA. }
  TInfoCarga = record
    CodFilial: string;
    NumCx: Integer;
    QualPreco: string;
    UsaPlanoFilial: Boolean;
    MultiplasEmbalagens: Boolean;
    VendaPorEmbalagem: string;
    UsaTributacaoPorUF: Boolean;
    NumRegiaoTributacao: Integer;
    UltimaCarga: TDateTime;
    PrecoPorEmbalagem: Boolean;
    Flags: TDictionary<string, string>;
    function Ativo(const AFlag: string): Boolean;
    function FlagPreco: string;
  end;

  TEtapaCarga = record
    Id: string;
    Tabela: string;
    Flag: string;
    Chaves: string;      // separadas por vírgula
    DtIni, DtFim: TDateTime;
    Sql: string;
    ApagarOnde: string;  // filtro extra de exclusão no POS (TABPR de outras regiões)
    NumRegiao: Integer;
  end;

function HashSenhaOffline(const ASerial: string; ACodFunc: Integer; const ASenha: string): string;
begin
  Result := UpperCase(THashSHA2.GetHashString(
    UpperCase(Trim(ASerial)) + '|' + IntToStr(ACodFunc) + '|' + UpperCase(Trim(ASenha)), SHA256));
end;

function TInfoCarga.Ativo(const AFlag: string): Boolean;
var
  V: string;
begin
  Result := (Flags <> nil) and Flags.TryGetValue(AFlag, V) and (V = 'S');
end;

function TInfoCarga.FlagPreco: string;
begin
  if PrecoPorEmbalagem then
    Result := 'ATUALIZAPRECOEMBALAGEM'
  else
    Result := 'ATUALIZAPRECOREGIAO';
end;

function NovoRepo(P: TPassagem): TRepoImportacao;
var
  Par: TParametrosPDV;
begin
  Par := Default(TParametrosPDV);
  Par.CodFilial := P.Caixa.CodFilial;
  Par.NumCx := P.Caixa.NumCx;
  Result := TRepoImportacao.Create(P.Conexoes, Par);
end;

function QueryOracle(P: TPassagem; const ASql: string): TFDQuery;
begin
  Result := P.Conexoes.NovaQueryWinThor;
  Result.SQL.Text := ASql;
end;

{ Mesmo que TRepoImportacao.LerParametrosLocais + LerFlags + o PRECOPOREMBALAGEM de CargaPreco. }
function LerInfo(P: TPassagem): TInfoCarga;
var
  Q: TFDQuery;
  F, Campos: string;
begin
  Result := Default(TInfoCarga);
  Result.CodFilial := P.Caixa.CodFilial;
  Result.NumCx := P.Caixa.NumCx;
  Q := P.Conexoes.NovaQueryLocal;
  try
    Q.SQL.Text :=
      'SELECT QUALPRECO, USAPLANOFILIAL, PRECOREGIAOMULTIPLASEMBALAGENS, UTILIZAVENDAPOREMBALAGEM, ' +
      '       USATRIBUTACAOPORUF, NUMREGIAOTRIBUTACAO, DATAHORAULTIMACARGA ' +
      '  FROM PARAMETRO';
    Q.Open;
    Result.QualPreco := Trim(Q.FieldByName('QUALPRECO').AsString);
    if Result.QualPreco = '0' then
      Result.QualPreco := '';
    Result.UsaPlanoFilial := UpperCase(Trim(Q.FieldByName('USAPLANOFILIAL').AsString)) = 'S';
    Result.MultiplasEmbalagens := UpperCase(Trim(Q.FieldByName('PRECOREGIAOMULTIPLASEMBALAGENS').AsString)) = 'S';
    Result.VendaPorEmbalagem := UpperCase(Trim(Q.FieldByName('UTILIZAVENDAPOREMBALAGEM').AsString));
    if Result.VendaPorEmbalagem = '' then
      Result.VendaPorEmbalagem := 'N';
    Result.UsaTributacaoPorUF := UpperCase(Trim(Q.FieldByName('USATRIBUTACAOPORUF').AsString)) = 'S';
    Result.NumRegiaoTributacao := Q.FieldByName('NUMREGIAOTRIBUTACAO').AsInteger;
    Result.UltimaCarga := LerDataTexto(Q.FieldByName('DATAHORAULTIMACARGA').AsString, Date);
  finally
    Q.Free;
  end;

  Result.Flags := TDictionary<string, string>.Create;
  Campos := '';
  for F in TODOS_FLAGS do
    Campos := Campos + IfThen(Campos <> '', ', ', '') + F;
  Q := QueryOracle(P, Format('SELECT %s FROM PCCAIXA WHERE NUMCAIXA = :NUMCAIXA', [Campos]));
  try
    Q.ParamByName('NUMCAIXA').AsInteger := Result.NumCx;
    Q.Open;
    if Q.IsEmpty then
      raise EErroApi.Create(422, Format('O caixa %d não está cadastrado no PCCAIXA do WinThor.', [Result.NumCx]));
    for F in TODOS_FLAGS do
      Result.Flags.AddOrSetValue(F, UpperCase(Trim(Q.FieldByName(F).AsString)));
  finally
    Q.Free;
  end;

  Q := QueryOracle(P, SQL_ORA_PRECOPOREMBALAGEM);
  try
    Q.ParamByName('CODFILIAL').AsString := Result.CodFilial;
    Q.Open;
    Result.PrecoPorEmbalagem := UpperCase(Trim(Q.Fields[0].AsString)) = 'S';
  finally
    Q.Free;
  end;
end;

{ TRepoImportacao.LerPeriodo }
procedure LerPeriodo(P: TPassagem; const AFlag: string; out ADtIni, ADtFim: TDateTime);
var
  Q: TFDQuery;
begin
  ADtIni := 0;
  ADtFim := 0;
  Q := QueryOracle(P, Format('SELECT %0:sDTINI, %0:sDTFIM, TRUNC(SYSDATE) DATAATUALIZACAO ' +
    '  FROM PCCAIXA WHERE NUMCAIXA = :NUMCAIXA', [AFlag]));
  try
    Q.ParamByName('NUMCAIXA').AsInteger := P.Caixa.NumCx;
    Q.Open;
    if Q.IsEmpty or Q.Fields[0].IsNull then
      Exit;
    ADtIni := Trunc(Q.Fields[0].AsDateTime);
    if Q.Fields[1].IsNull then
      ADtFim := Trunc(Q.FieldByName('DATAATUALIZACAO').AsDateTime)
    else
      ADtFim := Trunc(Q.Fields[1].AsDateTime);
  finally
    Q.Free;
  end;
end;

function RegiaoDaFilial(P: TPassagem; const AInfo: TInfoCarga; AObrigatoria: Boolean): Integer;
var
  Q: TFDQuery;
begin
  Q := QueryOracle(P, 'SELECT NUMREGIAO FROM PCFILIAL WHERE CODIGO = :CODIGO');
  try
    Q.ParamByName('CODIGO').AsString := AInfo.CodFilial;
    Q.Open;
    if AObrigatoria and (Q.IsEmpty or Q.Fields[0].IsNull) then
      raise EErroApi.Create(422, 'Não foi informado o campo "Regiao" na rotina PCSIS4147 para importação de ' +
        'preços.A filial configurada para esse caixa é: ' + AInfo.CodFilial);
    Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

procedure NovaEtapa(L: TList<TEtapaCarga>; const AId, AFlag, AChaves, ASql: string; ADtIni, ADtFim: TDateTime;
  const AApagarOnde: string = ''; ANumRegiao: Integer = 0);
var
  E: TEtapaCarga;
begin
  E := Default(TEtapaCarga);
  E.Id := AId;
  E.Tabela := AId;
  E.Flag := AFlag;
  E.Chaves := AChaves;
  E.Sql := ASql;
  E.DtIni := ADtIni;
  E.DtFim := ADtFim;
  E.ApagarOnde := AApagarOnde;
  E.NumRegiao := ANumRegiao;
  L.Add(E);
end;

{ As cargas do TRepoImportacao que o POS usa (CargaCliente, CargaPlano, CargaFormaPg, CargaEmpregado,
  CargaTributacao, CargaProduto e CargaPrecoRegiao/CargaPrecoEmbalagem), com os mesmos SELECTs. }
function MontarEtapas(P: TPassagem; const AInfo: TInfoCarga): TList<TEtapaCarga>;
var
  DtIni, DtFim: TDateTime;
  Sql, Interna, Periodo1, Periodo2: string;
  NumRegiao: Integer;
begin
  Result := TList<TEtapaCarga>.Create;
  try
    if AInfo.Ativo('ATUALIZACLIENTE') then
    begin
      LerPeriodo(P, 'ATUALIZACLIENTE', DtIni, DtFim);
      if DtIni > 0 then
        Sql := SQL_ORA_CLIENTE + SQL_ORA_CLIENTE_PERIODO
      else
        Sql := SQL_ORA_CLIENTE + SQL_ORA_CLIENTE_COMPLETA;
      NovaEtapa(Result, 'CLIENTE', 'ATUALIZACLIENTE', 'CODCLI', Sql, DtIni, DtFim);
    end;

    if AInfo.Ativo('ATUALIZAPLANO') then
    begin
      Sql := SQL_ORA_PLANOPAGTO;
      if AInfo.UsaPlanoFilial then
        Sql := Sql + SQL_ORA_PLANOPAGTO_FILIAL;
      NovaEtapa(Result, 'PLANOPAGTO', 'ATUALIZAPLANO', 'CODPLPAG', Sql, 0, 0);
    end;

    if AInfo.Ativo('ATUALIZAFORMAPG') then
      NovaEtapa(Result, 'COBRANCA', 'ATUALIZAFORMAPG', 'CODCOB', SQL_ORA_COBRANCA, 0, 0);

    if AInfo.Ativo('ATUALIZAEMPREGADO') then
      NovaEtapa(Result, 'EMPREGADO', 'ATUALIZAEMPREGADO', 'CODFUNC', SQL_ORA_EMPREGADO, 0, 0);

    if AInfo.Ativo('ATUALIZATRIBUTACAO') then
      NovaEtapa(Result, 'TRIBUTACAO', 'ATUALIZATRIBUTACAO', 'CODTRIBUT', SQL_ORA_TRIBUTACAO, 0, 0);

    if AInfo.Ativo('ATUALIZAPRODUTO') then
    begin
      LerPeriodo(P, 'ATUALIZAPRODUTO', DtIni, DtFim);
      Sql := SQL_ORA_PRODUTO;
      if DtIni > 0 then
        Sql := Sql + SQL_ORA_PRODUTO_PERIODO;
      NovaEtapa(Result, 'PRODUTO', 'ATUALIZAPRODUTO', 'CODPROD', Sql, DtIni, DtFim);
      if AInfo.UsaTributacaoPorUF then
      begin
        Sql := SQL_ORA_PCTABTRIB;
        if DtIni > 0 then
          Sql := Sql + SQL_ORA_PCTABTRIB_PERIODO;
        NovaEtapa(Result, 'PCTABTRIB', 'ATUALIZAPRODUTO', 'CODPROD,CODFILIALNF,UFDESTINO', Sql, DtIni, DtFim);
      end
      else
      begin
        NumRegiao := AInfo.NumRegiaoTributacao;
        if NumRegiao <= 0 then
          NumRegiao := RegiaoDaFilial(P, AInfo, False);
        Sql := SQL_ORA_TABPR;
        if DtIni > 0 then
          Sql := Sql + SQL_ORA_PRODUTO_PERIODO;
        NovaEtapa(Result, 'TABPR', 'ATUALIZAPRODUTO', 'CODPROD,NUMREGIAO', Sql, DtIni, DtFim,
          Format('NUMREGIAO <> %d', [NumRegiao]), NumRegiao);
      end;
    end;

    if AInfo.Ativo(AInfo.FlagPreco) then
    begin
      LerPeriodo(P, AInfo.FlagPreco, DtIni, DtFim);
      if AInfo.PrecoPorEmbalagem then
      begin
        Sql := IfThen(DtIni > 0, SQL_ORA_EMBALAGEM_PERIODO, '');
        NovaEtapa(Result, 'ESTOQUE', AInfo.FlagPreco, 'CODFILIAL,CODPROD',
          Format(SQL_ORA_ESTOQUE_EMBALAGEM, [Sql]), DtIni, DtFim);
        NovaEtapa(Result, 'EMBALAGEM', AInfo.FlagPreco, 'CODBARRA',
          Format(SQL_ORA_EMBALAGEM_EMB, [Sql]), DtIni, DtFim);
      end
      else
      begin
        RegiaoDaFilial(P, AInfo, True);
        Periodo1 := '';
        Periodo2 := '';
        if DtIni > 0 then
        begin
          Periodo1 := SQL_ORA_EMBALAGEM_REGIAO_P1_PERIODO;
          Periodo2 := SQL_ORA_EMBALAGEM_REGIAO_P2_PERIODO;
        end;
        NovaEtapa(Result, 'ESTOQUE', AInfo.FlagPreco, 'CODFILIAL,CODPROD',
          Format(SQL_ORA_ESTOQUE_REGIAO, [IfThen(DtIni > 0, SQL_ORA_ESTOQUE_REGIAO_PERIODO, '')]), DtIni, DtFim);
        if AInfo.MultiplasEmbalagens then
          Interna := Format(SQL_ORA_EMBALAGEM_REGIAO_P1, [AInfo.QualPreco, Periodo1, SQL_ORA_EMBALAGEM_REGIAO_SEM_EMB]) +
            Format(SQL_ORA_EMBALAGEM_REGIAO_P2, [AInfo.QualPreco, Periodo2])
        else
          Interna := Format(SQL_ORA_EMBALAGEM_REGIAO_P1, [AInfo.QualPreco, Periodo1, '']);
        NovaEtapa(Result, 'EMBALAGEM', AInfo.FlagPreco, 'CODBARRA',
          Format(SQL_ORA_EMBALAGEM_REGIAO, [Interna]), DtIni, DtFim);
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function EtapaJson(const E: TEtapaCarga): TJSONObject;
var
  Ch: TJSONArray;
  C: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', E.Id);
  Result.AddPair('tabela', E.Tabela);
  Result.AddPair('flag', E.Flag);
  Ch := TJSONArray.Create;
  for C in E.Chaves.Split([',']) do
    Ch.Add(Trim(C));
  Result.AddPair('chaves', Ch);
  { Carga completa: o POS troca a tabela inteira (numa tabela nova, só no fim). Com período: grava por
    cima pelas chaves (o UPDATE OR INSERT ... MATCHING do F5). }
  if E.DtIni > 0 then
  begin
    Result.AddPair('modo', 'atualizar');
    Result.AddPair('de', FormatDateTime('yyyy-mm-dd', E.DtIni));
    Result.AddPair('ate', FormatDateTime('yyyy-mm-dd', E.DtFim));
  end
  else
    Result.AddPair('modo', 'substituir');
  if E.ApagarOnde <> '' then
    Result.AddPair('apagarOnde', E.ApagarOnde);
end;

{ Carrega o PARAMETRO do POS no banco de passagem (ULTIMAATU*, DATAHORAULTIMACARGA). }
procedure PrepararCaixa(P: TPassagem; ACorpo: TJSONObject);
begin
  P.GarantirOracle;
  P.PrepararParametro(LerObj(ACorpo, 'parametro'));
end;

{ O totem vende o cadastro inteiro da loja. [Carga] LimiteRegistros vale só para o POS de teste. }
function LimiteDaCarga(P: TPassagem; ACorpo: TJSONObject): Integer;
begin
  if StartsText('TOTEM', Trim(P.Caixa.Serial)) or SameText(LerStr(ACorpo, 'origem'), 'totem') then
    Result := 0
  else
    Result := ConfigApi.LimiteRegistrosCarga;
end;

function PlanoCarga(P: TPassagem; ACorpo: TJSONObject): TJSONObject;
var
  Repo: TRepoImportacao;
  Info: TInfoCarga;
  Etapas: TList<TEtapaCarga>;
  E: TEtapaCarga;
  A, Conf, Fl: TJSONArray;
  F: string;
  V: TJSONValue;
  Pendente: Boolean;
begin
  PrepararCaixa(P, ACorpo);
  Repo := NovoRepo(P);
  try
    if LerBool(ACorpo, 'completa') then
      Repo.AtivarCargaCompleta
    else
    begin
      Fl := LerArr(ACorpo, 'flags');
      if (Fl <> nil) and (Fl.Count > 0) then
      begin
        for V in Fl do
          Repo.AtivarCargaSelecionada([V.Value]);
      end;
    end;
    { F5: com DATAHORAULTIMACARGA < hoje, ativa a carga do dia (AtivarCargaInicioDia). }
    Pendente := Repo.ExisteCargaPendente;
  finally
    Repo.Free;
  end;

  Result := TJSONObject.Create;
  try
    Result.AddPair('pendente', TJSONBool.Create(Pendente));
    Result.AddPair('limiteRegistros', TJSONNumber.Create(LimiteDaCarga(P, ACorpo)));
    A := TJSONArray.Create;
    Result.AddPair('etapas', A);
    Conf := TJSONArray.Create;
    Result.AddPair('confirmar', Conf);
    if not Pendente then
      Exit;
    Info := LerInfo(P);
    try
      Etapas := MontarEtapas(P, Info);
      try
        for E in Etapas do
          A.AddElement(EtapaJson(E));
      finally
        Etapas.Free;
      end;
      { Todos os flags 'S' são confirmados no fim, também os que o POS não usa (cesta básica, layout,
        CFO, comissões...), para o PCCAIXA não ficar pedindo carga para sempre. }
      for F in TODOS_FLAGS do
        if Info.Ativo(F) then
          Conf.Add(F);
      Result.AddPair('precoPorEmbalagem', TJSONBool.Create(Info.PrecoPorEmbalagem));
    finally
      Info.Flags.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TipoDoCampo(F: TField): string;
var
  Prec: Integer;
begin
  case F.DataType of
    ftSmallint, ftInteger, ftWord, ftLargeint, ftAutoInc, ftShortint, ftByte, ftLongWord:
      Result := 'INTEGER';
    ftBCD, ftFMTBcd:
      begin
        { NUMBER(p) do Oracle (sem casas) vira inteiro; NUMBER sem precisão ou com casas, DOUBLE. }
        if F is TFMTBCDField then
          Prec := TFMTBCDField(F).Precision
        else if F is TBCDField then
          Prec := TBCDField(F).Precision
        else
          Prec := 0;
        if (F.Size = 0) and (Prec > 0) and (Prec <= 18) then
          Result := 'INTEGER'
        else
          Result := 'DOUBLE';
      end;
    ftFloat, ftCurrency, ftExtended, ftSingle:
      Result := 'DOUBLE';
  else
    Result := 'TEXT';
  end;
end;

function PaginaCarga(P: TPassagem; ACorpo: TJSONObject): TJSONObject;
var
  Info: TInfoCarga;
  Etapas: TList<TEtapaCarga>;
  E, Achou: TEtapaCarga;
  Id, Sql, Chaves: string;
  Pagina, Tamanho, I, N: Integer;
  Q: TFDQuery;
  Cols, Linhas, Linha, Excluir, Chave: TJSONArray;
  Col: TJSONObject;
  Usar: TList<TField>;
  F, FExcluir: TField;
  ColChaves: TArray<string>;
  C: string;
  ESenha: Boolean;
begin
  Id := UpperCase(Trim(LerStr(ACorpo, 'etapa')));
  Pagina := Max(0, Integer(LerInt(ACorpo, 'pagina')));
  Tamanho := Integer(LerInt(ACorpo, 'tamanho', TAMANHO_PAGINA_PADRAO));
  if (Tamanho <= 0) or (Tamanho > TAMANHO_PAGINA_MAXIMO) then
    Tamanho := TAMANHO_PAGINA_PADRAO;
  PrepararCaixa(P, ACorpo);

  Info := LerInfo(P);
  try
    Etapas := MontarEtapas(P, Info);
    try
      Achou := Default(TEtapaCarga);
      for E in Etapas do
        if SameText(E.Id, Id) then
          Achou := E;
    finally
      Etapas.Free;
    end;
  finally
    Info.Flags.Free;
  end;
  if Achou.Id = '' then
    raise EErroApi.Create(409, Format('A etapa %s não está pendente neste caixa. Peça o plano da carga de novo.', [Id]));

  Chaves := Achou.Chaves;
  Sql := Achou.Sql;
  { Homologação: [Carga] LimiteRegistros corta cada SELECT do POS, para testar a carga sem copiar o cadastro inteiro.
    O totem (serial TOTEM...) ignora esse corte e recebe a carga completa.
    EMPREGADO é UNION: sem ORDER BY o ROWNUM pegava só vendedor inativo (CODFUNC negativo, sem senha).
    Produto, preço, estoque e embalagem usam os mesmos CODPROD vendáveis; senão o corte independente
    deixava o caixa sem item para bipar. COBRANCA, PLANOPAGTO e TRIBUTACAO são pequenas e vão inteiras. }
  if LimiteDaCarga(P, ACorpo) > 0 then
  begin
    if SameText(Achou.Tabela, 'EMPREGADO') then
      Sql := Format('SELECT * FROM (SELECT * FROM (%s) X_LIMITE ' +
        'ORDER BY CASE WHEN CODFUNC > 0 THEN 0 ELSE 1 END, CODFUNC) WHERE ROWNUM <= %d',
        [Sql, LimiteDaCarga(P, ACorpo)])
    else if SameText(Achou.Tabela, 'CLIENTE') then
      Sql := Format('SELECT * FROM (SELECT * FROM (%s) X_LIMITE ' +
        'ORDER BY CASE WHEN CODCLI IN (1, 2, 3) THEN 0 ELSE 1 END, CODCLI) WHERE ROWNUM <= %d',
        [Sql, LimiteDaCarga(P, ACorpo)])
    else if SameText(Achou.Tabela, 'COBRANCA') or SameText(Achou.Tabela, 'PLANOPAGTO') or
            SameText(Achou.Tabela, 'TRIBUTACAO') then
      { sem corte: o POS precisa das formas, dos planos e da tributação para vender }
    else if SameText(Achou.Tabela, 'PRODUTO') or SameText(Achou.Tabela, 'TABPR') or
            SameText(Achou.Tabela, 'ESTOQUE') or SameText(Achou.Tabela, 'EMBALAGEM') or
            SameText(Achou.Tabela, 'PCTABTRIB') then
      Sql := Format(
        'SELECT * FROM (%s) X_LIMITE WHERE CODPROD IN (' +
        'SELECT CODPROD FROM (SELECT P.CODPROD FROM PCPRODUT P, PCEST E, PCTABPR T, PCFILIAL F ' +
        'WHERE E.CODPROD = P.CODPROD AND E.CODFILIAL = :CODFILIAL AND F.CODIGO = :CODFILIAL ' +
        'AND T.CODPROD = P.CODPROD AND T.NUMREGIAO = F.NUMREGIAO AND T.CODST IS NOT NULL ' +
        'AND NVL(T.PVENDA, 0) > 0 AND NVL(T.EXCLUIDO, ''N'') <> ''S'' AND P.DTEXCLUSAO IS NULL ' +
        'AND NVL(P.CODAUXILIAR, 0) > 0 ORDER BY P.CODPROD) WHERE ROWNUM <= %d)',
        [Sql, LimiteDaCarga(P, ACorpo)])
    else
      Sql := Format('SELECT * FROM (%s) X_LIMITE WHERE ROWNUM <= %d', [Sql, LimiteDaCarga(P, ACorpo)]);
  end;
  Sql := Format('SELECT * FROM (SELECT X_Q.*, ROW_NUMBER() OVER (ORDER BY %s) X_RN FROM (%s) X_Q) ' +
    ' WHERE X_RN > :X_DE AND X_RN <= :X_ATE ORDER BY X_RN', [Chaves, Sql]);
  ColChaves := Chaves.Split([',']);
  ESenha := SameText(Achou.Tabela, 'EMPREGADO');

  Result := TJSONObject.Create;
  Usar := TList<TField>.Create;
  Q := QueryOracle(P, Sql);
  try
    try
      if Q.Params.FindParam('CODFILIAL') <> nil then
        Q.ParamByName('CODFILIAL').AsString := Info.CodFilial;
      if Q.Params.FindParam('NUMREGIAO') <> nil then
        Q.ParamByName('NUMREGIAO').AsInteger := Achou.NumRegiao;
      if Q.Params.FindParam('VENDAPOREMBALAGEM') <> nil then
        Q.ParamByName('VENDAPOREMBALAGEM').AsString := Info.VendaPorEmbalagem;
      if Q.Params.FindParam('DTINICIO') <> nil then
      begin
        Q.ParamByName('DTINICIO').AsDate := Achou.DtIni;
        Q.ParamByName('DTFIM').AsDate := Achou.DtFim;
      end;
      if Q.Params.FindParam('DTULTIMACARGA') <> nil then
        Q.ParamByName('DTULTIMACARGA').AsDateTime := Info.UltimaCarga;
      Q.ParamByName('X_DE').AsInteger := Pagina * Tamanho;
      Q.ParamByName('X_ATE').AsInteger := (Pagina + 1) * Tamanho;
      Q.Open;

      { Colunas X_ são de controle (X_EXCLUIR não nulo = apagar a linha no POS). A senha do operador
        nunca sai do servidor: vai só o hash do login local. HASHSENHAWINTHOR também não sai. }
      Cols := TJSONArray.Create;
      FExcluir := Q.FindField('X_EXCLUIR');
      for F in Q.Fields do
      begin
        if StartsText('X_', F.FieldName) or SameText(F.FieldName, 'HASHSENHAWINTHOR') then
          Continue;
        Usar.Add(F);
        Col := TJSONObject.Create;
        Col.AddPair('nome', UpperCase(F.FieldName));
        if ESenha and SameText(F.FieldName, 'SENHA') then
          Col.AddPair('tipo', 'TEXT')
        else
          Col.AddPair('tipo', TipoDoCampo(F));
        Cols.AddElement(Col);
      end;
      Result.AddPair('colunas', Cols);

      Linhas := TJSONArray.Create;
      Result.AddPair('linhas', Linhas);
      Excluir := TJSONArray.Create;
      Result.AddPair('excluir', Excluir);
      N := 0;
      while not Q.Eof do
      begin
        Inc(N);
        if (FExcluir <> nil) and not FExcluir.IsNull then
        begin
          Chave := TJSONArray.Create;
          for C in ColChaves do
            Chave.AddElement(ValorCampo(Q.FieldByName(Trim(C))));
          Excluir.AddElement(Chave);
        end
        else
        begin
          Linha := TJSONArray.Create;
          for I := 0 to Usar.Count - 1 do
          begin
            F := Usar[I];
            if ESenha and SameText(F.FieldName, 'SENHA') then
            begin
              if F.IsNull or (Trim(F.AsString) = '') then
                Linha.AddElement(TJSONNull.Create)
              else
                Linha.Add(HashSenhaOffline(P.Caixa.Serial, Q.FieldByName('CODFUNC').AsInteger, F.AsString));
            end
            else
              Linha.AddElement(ValorCampo(F));
          end;
          Linhas.AddElement(Linha);
        end;
        Q.Next;
      end;
      Result.AddPair('pagina', TJSONNumber.Create(Pagina));
      Result.AddPair('fim', TJSONBool.Create(N < Tamanho));
    except
      Result.Free;
      raise;
    end;
  finally
    Q.Free;
    Usar.Free;
  end;
end;

function ConfirmarCarga(P: TPassagem; ACorpo: TJSONObject): TJSONObject;
var
  Repo: TRepoImportacao;
  Flags: TJSONArray;
  V: TJSONValue;
  F: string;
  Par: TJSONObject;
  Feitos: TJSONArray;
begin
  PrepararCaixa(P, ACorpo);
  Flags := LerArr(ACorpo, 'flags');
  Feitos := TJSONArray.Create;
  try
    Repo := NovoRepo(P);
    try
      if Flags <> nil then
        for V in Flags do
        begin
          F := UpperCase(Trim(V.Value));
          if IndexText(F, TODOS_FLAGS) < 0 then
            raise EErroApi.Create(422, 'Flag de carga desconhecido: ' + F);
          { 'N' no PCCAIXA (com DTINI/DTFIM = hoje) e ULTIMAATU* = hoje no PARAMETRO de passagem. }
          Repo.ConfirmaAtualizacao(F, 'N');
          Feitos.Add(F);
        end;
    finally
      Repo.Free;
    end;
    Par := P.LinhaParametro;
    Result := TJSONObject.Create;
    Result.AddPair('confirmados', Feitos);
    Feitos := nil;
    { O POS grava estas colunas no PARAMETRO dele. }
    Result.AddPair('ULTIMAATUCLI', Par.GetValue('ULTIMAATUCLI').Clone as TJSONValue);
    Result.AddPair('ULTIMAATUPROD', Par.GetValue('ULTIMAATUPROD').Clone as TJSONValue);
    Result.AddPair('ULTIMAATUPRECO', Par.GetValue('ULTIMAATUPRECO').Clone as TJSONValue);
    Result.AddPair('DATAHORAULTIMACARGA', DataTexto(Now));
    Par.Free;
  finally
    Feitos.Free;
  end;
end;

end.
