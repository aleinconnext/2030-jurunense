unit uPDV.Repo.Importacao;

{ Motor de carga do F5 (frm20001 "Importação de Dados - 2001" do 2030): lê o WinThor (Oracle) e grava o
  banco local (Firebird). Ver docs/IMPORTACAO-F5.md.

  Como no 2030 (fontes\Unt20001.pas, analise\Unt20001.asm.txt e literais do binário):
    - PCCAIXA (Oracle) tem um flag ATUALIZA* por carga. Uma carga só roda se o flag do caixa está 'S';
      ao terminar sem erro, ConfirmaAtualizacao(flag, 'N') grava 'N' (e as datas DTINI/DTFIM) no PCCAIXA e,
      nas cargas com data, PARAMETRO.ULTIMAATU* = hoje no Firebird.
    - Nas cargas com data (cliente, produto, preço por região, preço por embalagem): DTINI nulo = carga
      completa; com DTINI = só o que mudou de DTINI até DTFIM (ou hoje).
    - ExisteCargaPendente (F5): se PARAMETRO.DATAHORAULTIMACARGA < hoje, AtivarCargaInicioDia; depois
      pergunta ao PCCAIXA se algum dos 14 flags está 'S'.
    - Cada carga é uma transação no Firebird (DELETE + INSERT ou UPDATE OR INSERT ... MATCHING).
  Os SELECTs do Oracle são os literais do binário (u20001), com os nomes das colunas já no nome do campo
  local (o 2030 fazia o "de-para" campo a campo); o INSERT/UPDATE OR INSERT do Firebird é montado a partir
  desses nomes. Campos com prefixo X_ só servem de controle e não são gravados.
  O que o 2030 importa e o PDV reduzido não importa (ainda) está listado em docs/IMPORTACAO-F5.md. }

interface

uses
  System.SysUtils, System.Classes, System.Variants, System.Generics.Collections, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Comp.Client,
  uPDV.Tipos, uPDV.Conexoes;

type
  TProgressoCarga = reference to procedure(const ATexto: string);

  TModoGravacao = (mgInserir, mgAtualizarOuInserir);

  TRepoImportacao = class
  private
    FConexoes: TConexoes;
    FCodFilial: string;
    FNumCx: Integer;
    FProgresso: TProgressoCarga;
    FFlags: TDictionary<string, string>;
    FErros: TStringList;
    { PARAMETRO (Firebird) lido no início da carga }
    FQualPreco: string;
    FUsaPlanoFilial: Boolean;
    FMultiplasEmbalagens: Boolean;
    FVendaPorEmbalagem: string;
    FUsaTributacaoPorUF: Boolean;
    FNumRegiaoTributacao: Integer;
    FUltimaCarga: TDateTime;
    procedure Informar(const ATexto: string);
    procedure LerParametrosLocais;
    procedure LerFlags;
    function Ativo(const AFlag: string): Boolean;
    procedure LerPeriodo(const APrefixo: string; out ADtIni, ADtFim: TDateTime);
    function Copiar(const ARotulo, ASqlOra: string; AParamsOra: TProc<TFDQuery>; const ATabela: string;
      AModo: TModoGravacao; const AChaves: string = ''; const ASqlLimpar: string = ''): Integer;
    procedure ExecutarLocal(const ASql: string; AParams: TProc<TFDQuery> = nil);
    procedure Etapa(const ANome: string; AProc: TProc);
    procedure CargaCliente;
    procedure CargaCestaBasica;
    procedure CargaPlano;
    procedure CargaFormaPg;
    procedure CargaEmpregado;
    procedure CargaLayout;
    procedure CargaSetor;
    procedure CargaTributacao;
    procedure CargaCFO;
    procedure CargaProduto;
    procedure CargaPreco;
    procedure CargaPrecoRegiao;
    procedure CargaPrecoEmbalagem;
    procedure CargaComissaoPlano;
    procedure CargaComissaoRCA;
    procedure CargaPermissao131;
    { Cargas sempre (como Permissão 131): CEST, DOTZ, limcred cob, equipamento POS. }
    procedure CargaComplementar;
  public
    constructor Create(AConexoes: TConexoes; const AParametros: TParametrosPDV);
    destructor Destroy; override;

    { Tfrm20001.TemAtualizacaoPendente: algum dos campos (concatenados com ||) do PCCAIXA contém 'S'.
      Off-line responde False. }
    function TemAtualizacaoPendente(const ACampos: string): Boolean;
    { Tfrm20001.ExisteCargaPendente (chamado pelo F5). }
    function ExisteCargaPendente: Boolean;
    { Tfrm20001.ConfirmaAtualizacao: UPDATE PCCAIXA do flag (e datas) do caixa; com 'N', PARAMETRO.ULTIMAATU*.
      AForcarPeriodo=True grava DTINI/DTFIM mesmo se estavam nulos (forçar carga no mesmo dia). }
    procedure ConfirmaAtualizacao(const ACampo, AValor: string; ADtInicio: TDateTime = 0;
      AForcarPeriodo: Boolean = False);
    procedure AtivarCargaInicioDia;
    procedure AtivarCargaCompleta;
    { Marca só os flags pedidos com 'S'. Flags com data usam ULTIMAATU* (carga incremental no mesmo dia). }
    procedure AtivarCargaSelecionada(const AFlags: TArray<string>);
    { Timer1Timer do frm20001: roda as cargas pendentes. Devolve os erros (vazio = tudo certo). }
    function Importar(AProgresso: TProgressoCarga): string;
  end;

const
  CAMPOS_PENDENTES =
    'ATUALIZAPCCOMISSAOUSUR || ATUALIZAPCCOMISSAOPLPAG || ATUALIZACESTABASICA || ATUALIZAPLANO || ' +
    'ATUALIZAFORMAPG || ATUALIZAEMPREGADO || ATUALIZALAYOUT || ATUALIZASETOR || ATUALIZATRIBUTACAO || ' +
    'ATUALIZACLIENTE || ATUALIZACFO || ATUALIZAPRODUTO || ATUALIZAPRECOEMBALAGEM || ATUALIZAPRECOREGIAO';

implementation

uses
  uPDV.Repo.Parametros;

type
  { Tabela do 2030 em 0x2EC2240 (15 entradas: flag, DTINI, DTFIM, PARAMETRO.ULTIMAATU*). Só as quatro
    cargas com data têm colunas de data; as demais são só o flag. }
  TFlagData = record
    Flag: string;
    UltimaAtu: string;
  end;

const
  FLAGS_COM_DATA: array[0..3] of TFlagData = (
    (Flag: 'ATUALIZACLIENTE';        UltimaAtu: 'ULTIMAATUCLI'),
    (Flag: 'ATUALIZAPRODUTO';        UltimaAtu: 'ULTIMAATUPROD'),
    (Flag: 'ATUALIZAPRECOEMBALAGEM'; UltimaAtu: 'ULTIMAATUPRECO'),
    (Flag: 'ATUALIZAPRECOREGIAO';    UltimaAtu: 'ULTIMAATUPRECO'));

  TODOS_FLAGS: array[0..13] of string = (
    'ATUALIZAPCCOMISSAOUSUR', 'ATUALIZAPCCOMISSAOPLPAG', 'ATUALIZACESTABASICA', 'ATUALIZAPLANO',
    'ATUALIZAFORMAPG', 'ATUALIZAEMPREGADO', 'ATUALIZALAYOUT', 'ATUALIZASETOR', 'ATUALIZATRIBUTACAO',
    'ATUALIZACLIENTE', 'ATUALIZACFO', 'ATUALIZAPRODUTO', 'ATUALIZAPRECOEMBALAGEM', 'ATUALIZAPRECOREGIAO');

  PREFIXO_CONTROLE = 'X_';
  CAMPO_EXCLUSAO = 'X_EXCLUIR';   // não nulo: a linha é apagada do banco local em vez de gravada

  { ---------------------------------------------------------------- Cesta básica }
  SQL_ORA_PCFORMPROD =
    'SELECT CODPRODACAB, CODPRODMP, QTPRODACAB, QTPRODMP, CODOPER, ACEITAFRACAO, BAIXAESTOQUE, CODFILIAL ' +
    '  FROM PCFORMPROD ' +
    ' WHERE CODFILIAL = :CODFILIAL';

  SQL_ORA_PCPRECOCESTAC =
    'SELECT CODPRECOCESTA, CODPRODACAB, CODFILIAL, DTINICIO, DTFIM, NVL(CODCLI, 0) CODCLI, ' +
    '       NVL(NUMREGIAO, 0) NUMREGIAO, NVL(CODPLPAG, 0) CODPLPAG ' +
    '  FROM PCPRECOCESTAC ' +
    ' WHERE CODFILIAL = :CODFILIAL ' +
    '   AND DTINICIO <= TRUNC(SYSDATE) ' +
    '   AND DTFIM >= TRUNC(SYSDATE) ' +
    '   AND DTEXCLUSAO IS NULL';

  SQL_ORA_PCPRECOCESTAI =
    'SELECT CODPRECOCESTA, CODPRODACAB, CODPRODMP, ROUND(NVL(PRECOFIXO, 0), 2) PRECOFIXO, PERCDESC, CODFILIAL ' +
    '  FROM PCPRECOCESTAI';

  { ---------------------------------------------------------------- Plano de pagamento }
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

  SQL_ORA_PCPRAZOADICIONAL =
    'SELECT CODIGO, NUMDIAS, CODPRACA, NUMREGIAO, CODATIV, CODCLI, CODSUPERVISOR, CODUSUR, CODPLPAG, ' +
    '       UTILIZADESCREDE, ORIGEMPED, VLMINVENDA, CODCIDADE ' +
    '  FROM PCPRAZOADICIONAL ' +
    ' WHERE ((CODFILIAL = :CODFILIAL) OR (NVL(CODFILIAL, ''99'') = ''99'')) ' +
    '   AND TRUNC(SYSDATE) >= DTINICIO ' +
    '   AND TRUNC(SYSDATE) <= DTFIM';

  SQL_ORA_PCPLPAGRESTRICAO =
    'SELECT R.CODPLPAG, R.CODRESTRICAO, R.TIPORESTRICAO ' +
    '  FROM PCPLPAG G, PCPLPAGRESTRICAO R ' +
    ' WHERE NVL(G.USAPLPAGAUTOSERVICO, ''S'') = ''S'' ' +
    '   AND R.CODPLPAG = G.CODPLPAG ';
  SQL_ORA_PCPLPAGRESTRICAO_FILIAL =
    '   AND NVL(G.CODFILIAL, ''99'') IN (:CODFILIAL, ''99'')';

  { ---------------------------------------------------------------- Forma de pagamento }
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

  SQL_ORA_PCOPERADORACARTAO =
    'SELECT CODIGO, SUBCODIGO, CODBANDEIRA, OPERADORA, CODADMCARTAO FROM PCOPERADORACARTAO';

  SQL_ORA_PCBANCO =
    'SELECT CODBANCO, NOME FROM PCBANCO WHERE TIPOCXBCO = ''C''';

  { ---------------------------------------------------------------- Empregados }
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

  SQL_ORA_PCPROFISSIONAL =
    'SELECT CODPROFISSIONAL, DESCRICAO, PERCOMPROF PERCENT, PERCOMPROF PERCENT2 ' +
    '  FROM PCPROFISSIONAL ' +
    ' WHERE DTEXCLUSAO IS NULL';

  { ---------------------------------------------------------------- Layout, setor, tributação, CFO }
  SQL_ORA_DOCC =
    'SELECT CODFISCAL, TIPODOC, OPERACAO, NVL(NUMLINHAS, 0) NUMLINHAS, LETRA, ESPACAMENTO, SERIE, ' +
    '       NVL(QTMAXITENS, 0) QTMAXITENS, NVL(CODDOC, 0) CODDOC ' +
    '  FROM PCDOCC ' +
    ' WHERE CODFISCAL = ''512'' ' +
    '   AND TIPODOC = ''AS''';

  SQL_ORA_DOCI =
    'SELECT CODFISCAL, TIPODOC, SECAO, NVL(LINHA, 0) LINHA, NVL(COLUNA, 0) COLUNA, TIPOCAMPO, ' +
    '       NVL(TAMANHO, 0) TAMANHO, NVL(DECIMAIS, 0) DECIMAIS, TEXTO, NVL(CODDOC, 0) CODDOC ' +
    '  FROM PCDOCI ' +
    ' WHERE CODFISCAL = ''512'' ' +
    '   AND TIPODOC = ''AS''';

  SQL_ORA_SETOR =
    'SELECT CODSETOR, DESCRICAO SETOR FROM PCSETOR';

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

  SQL_ORA_CFO =
    'SELECT CODFISCAL, DESCCFO FROM PCCFO';

  { ---------------------------------------------------------------- Produto }
  SQL_ORA_PCPRECOPROM =
    'SELECT CODPROD, CODPRECOPROM, NVL(CODCLI, -1) CODCLI, ' +
    '       NVL(UTILIZAPRECOFIXOFAMILIA, ''N'') UTILIZAPRECOFIXOFAMILIA, NVL(CODSUPERVISOR, -1) CODSUPERVISOR, ' +
    '       NVL(CODPLPAGMAX, -1) CODPLPAGMAX, NUMREGIAO, NVL(CODUSUR, -1) CODUSUR, NVL(CODPRACA, -1) CODPRACA, ' +
    '       PRECOFIXO, NVL(CODFILIAL, ''-1'') CODFILIAL, DTINICIOVIGENCIA, DTFIMVIGENCIA, ' +
    '       NVL(PCPRECOPROM.APENASPLPAGMAX, ''N'') APENASPLPAGMAX ' +
    '  FROM PCPRECOPROM ' +
    ' WHERE TRUNC(SYSDATE) >= DTINICIOVIGENCIA ' +
    '   AND TRUNC(SYSDATE) <= DTFIMVIGENCIA ' +
    '   AND NUMREGIAO IN (SELECT NUMREGIAO FROM PCFILIAL WHERE CODIGO = :CODFILIAL)';

  { Carga_Produto.SQL. No Firebird: CODEPTO2/CODSEC2 <- CODEPTO/CODSEC, PERCOMINT <- PERCOMINT1,
    INDESCALARELEVANTE <- RELEVANTE e QTUNIT/QTUNITCX zero -> 1 (o CASE do UPDATE OR INSERT do 2030). }
  SQL_ORA_PRODUTO =
    'SELECT PCPRODUT.CODPROD, PCPRODUT.CODEPTO, PCPRODUT.CODEPTO CODEPTO2, PCPRODUT.CODSEC CODSEC2, ' +
    '       PCPRODUT.NBM, PCPRODUT.CODNCMEX, NVL(PCPRODUT.UNIDADETRIB, PCPRODUT.UNIDADE) UNIDADETRIB, ' +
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

  { Tributação por estado (USATRIBUTACAOPORUF = 'S') e por região. O SELECT do 2030 não aparece entre os
    literais do binário (só o UPDATE OR INSERT do Firebird): montado sobre PCTABTRIB / PCTABPR com o mesmo
    período da carga de produto. }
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

  { ---------------------------------------------------------------- Preços }
  SQL_ORA_PRECOPOREMBALAGEM =
    'SELECT NVL(PARAMFILIAL.OBTERCOMOVARCHAR2(''FIL_PRECOPOREMBALAGEM'', :CODFILIAL), ' +
    '           PARAMFILIAL.OBTERCOMOVARCHAR2(''CON_PRECOPOREMBALAGEM'')) PRECOPOREMBALAGEM FROM DUAL';

  { Período comum às cargas de preço (literais do 2030; :DTULTIMACARGA = PARAMETRO.DATAHORAULTIMACARGA). }
  SQL_ORA_PROMOCAO_VIGENTE =
    '       OR EXISTS (SELECT 1 FROM PCPRECOPROM ' +
    '                   WHERE TRUNC(:DTULTIMACARGA) BETWEEN DTINICIOVIGENCIA AND DTFIMVIGENCIA ' +
    '                     AND PCPRECOPROM.CODPROD = PCPRODUT.CODPROD)) ';

  { PRECOREGIAOSELECAO.SQL (estoque dos produtos com preço alterado) }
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

  { PRECOREGIAO.SQL: código de barras principal do produto com o preço PCTABPR.PVENDA<QUALPRECO> da região
    da filial; com PRECOREGIAOMULTIPLASEMBALAGENS = 'S' a primeira parte fica só com os produtos sem
    PCEMBALAGEM e a segunda (UNION) traz cada embalagem com o preço da região. A conta da venda por
    embalagem (QTUNIT e PVENDA × QTUNITemb / QTUNITprod) e o código de barras ≤ 0 ficam no SELECT externo. }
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

  { Carga_PRECOEMB.SQL / PRECOEMBSELECAO.SQL (preço por embalagem: BUSCAPRECOS de cada código de barras) }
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

  { ---------------------------------------------------------------- Clientes }
  { O 2030 carrega clientes numa thread cujo SELECT não está entre os literais do binário; a lista de colunas
    do UPDATE OR INSERT INTO CLIENTE e o de-para (CGCENT -> CPFCNPJ, *ENT -> endereço, CODUSUR1 -> CODVEND,
    CODSUPERVISOR -> CODSUP, VLAPAGAR -> VLDISP) estão no binário (0x27CED08..0x27D0B38).
    VLDISP = LIMCRED - títulos em aberto (PCPREST sem DTPAG). }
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

  SQL_ORA_PCCOBCLI =
    'SELECT CODCOB, CODCLI FROM PCCOBCLI';

  { ---------------------------------------------------------------- Comissão e permissão 131 }
  SQL_ORA_PCCOMISSAOPLPAG =
    'SELECT CODPLPAG, PERCDESCINI, PERCDESCFIM, PERCOMINT, PERCOMEXT, PERCOMREP, CODFAIXA, TIPO, CODEPTO, ' +
    '       CODSEC, CODPROD, CLASSEPRODUTO ' +
    '  FROM PCCOMISSAOPLPAG';

  SQL_ORA_PCCOMISSAOUSUR =
    'SELECT CODUSUR, PERCDESCINI, PERCDESCFIM, PERCOM, CODFAIXA FROM PCCOMISSAOUSUR';

  SQL_ORA_PCBANCOCAIXA =
    'SELECT PCLIB.CODFUNC, PCEMPR.NOME, PCBANCO.NOME BANCO, PCLIB.CODIGON ' +
    '  FROM PCLIB, PCEMPR, PCBANCO ' +
    ' WHERE PCLIB.CODFUNC = PCEMPR.MATRICULA ' +
    '   AND PCLIB.CODIGON = PCBANCO.CODBANCO ' +
    '   AND NVL(PCEMPR.SITUACAO, ''A'') = ''A'' ' +
    '   AND PCLIB.CODTABELA = 4 ' +
    '   AND (PCEMPR.CODSETOR = (SELECT CODSETOROPERCX FROM PCCONSUM) ' +
    '        OR PCEMPR.CODSETOR = (SELECT CODSETORFISCALCX FROM PCCONSUM))';

  { ---------------------------------------------------------------- Cargas complementares (sempre) }
  SQL_ORA_PCLIMCREDCOB =
    'SELECT CODCLI, CODCOB, NVL(LIMCRED, 0) LIMCRED, NVL(LIMCREDANT, 0) LIMCREDANT, ' +
    '       DTULTALTERACAO, DTVENCLIMCRED FROM PCLIMCREDCOB';

  SQL_ORA_PCDOTZC =
    'SELECT CODDOTZ, DTINICIO, DTFINAL, CODFILIAL, CODLOJADOTZ, CODPROMOCAODOTZ, CODPARCEIRODOTZ, ' +
    '       FATORCONVERSAODOTZ, NOMEEMPRESADOTZ, VALORPONTODOTZ FROM PCDOTZC';

  SQL_ORA_PCCEST =
    'SELECT CODIGO, CODCEST, DESCRICAOCEST, NCM, CODCONTROLE560 FROM PCCEST';

  SQL_ORA_PCCESTPRODUTO =
    'SELECT CODCESTPROD, CODSEQCEST, CODPROD, TIPOPROD FROM PCCESTPRODUTO';

  SQL_ORA_PCEQUIPAMENTOPOS =
    'SELECT CODEQUIPAMENTOPOS, DESCRICAO, NUMEROSERIE, ADIQUIRENTE FROM PCEQUIPAMENTOPOS';

{ ============================================================================================ }

function EhTexto(ATipo: TFieldType): Boolean;
begin
  Result := ATipo in [ftString, ftWideString, ftFixedChar, ftFixedWideChar];
end;

constructor TRepoImportacao.Create(AConexoes: TConexoes; const AParametros: TParametrosPDV);
begin
  inherited Create;
  FConexoes := AConexoes;
  FCodFilial := AParametros.CodFilial;
  FNumCx := AParametros.NumCx;
  FFlags := TDictionary<string, string>.Create;
  FErros := TStringList.Create;
end;

destructor TRepoImportacao.Destroy;
begin
  FErros.Free;
  FFlags.Free;
  inherited;
end;

procedure TRepoImportacao.Informar(const ATexto: string);
begin
  if Assigned(FProgresso) then
    FProgresso(ATexto);
end;

procedure TRepoImportacao.ExecutarLocal(const ASql: string; AParams: TProc<TFDQuery>);
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := ASql;
    if Assigned(AParams) then
      AParams(Q);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

{ ---------------------------------------------------------------- flags do PCCAIXA }

function TRepoImportacao.TemAtualizacaoPendente(const ACampos: string): Boolean;
var
  Q: TFDQuery;
begin
  Result := False;
  if not FConexoes.WinThorDisponivel then
    Exit;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := Format('SELECT %s VALOR FROM PCCAIXA WHERE NUMCAIXA = :NUMCAIXA', [ACampos]);
    Q.ParamByName('NUMCAIXA').AsInteger := FNumCx;
    Q.Open;
    Result := (not Q.IsEmpty) and (Pos('S', Q.FieldByName('VALOR').AsString) > 0);
  finally
    Q.Free;
  end;
end;

function TRepoImportacao.ExisteCargaPendente: Boolean;
var
  Q: TFDQuery;
  Ultima: TDateTime;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT DATAHORAULTIMACARGA FROM PARAMETRO';
    Q.Open;
    if Q.IsEmpty or Q.Fields[0].IsNull then
      Ultima := 0
    else
      Ultima := Q.Fields[0].AsDateTime;
  finally
    Q.Free;
  end;
  { 'Ativar carga inicial Motivo = DATAHORAULTIMACARGA < Date' }
  if (Ultima < Date) and FConexoes.WinThorDisponivel then
    AtivarCargaInicioDia;
  Result := TemAtualizacaoPendente(CAMPOS_PENDENTES);
end;

procedure TRepoImportacao.ConfirmaAtualizacao(const ACampo, AValor: string; ADtInicio: TDateTime;
  AForcarPeriodo: Boolean);
var
  Q: TFDQuery;
  I, Idx: Integer;
  ColIni, ColFim: string;
  Sql: TStringBuilder;
begin
  if not FConexoes.WinThorDisponivel then
    Exit;
  Idx := -1;
  for I := Low(FLAGS_COM_DATA) to High(FLAGS_COM_DATA) do
    if SameText(FLAGS_COM_DATA[I].Flag, ACampo) then
      Idx := I;

  Q := FConexoes.NovaQueryWinThor;
  Sql := TStringBuilder.Create;
  try
    Sql.Append('UPDATE PCCAIXA ').Append(Format('   SET %s = ''%s'' ', [ACampo, AValor]));
    if Idx >= 0 then
    begin
      ColIni := ACampo + 'DTINI';
      ColFim := ACampo + 'DTFIM';
      if AValor = 'S' then
      begin
        if ADtInicio > 0 then
        begin
          if AForcarPeriodo then
          begin
            { Forçar no mesmo dia: grava o período mesmo se DTINI/DTFIM estavam nulos (carga completa). }
            Sql.Append(Format('     , %s = :DTINICIO ', [ColIni]));
            Sql.Append(Format('     , %s = TRUNC(SYSDATE) ', [ColFim]));
          end
          else
          begin
            { Carga já pendente sem data (completa) continua completa; senão o período passa a começar em
              ADtInicio e terminar hoje. }
            Sql.Append(Format('     , %s = DECODE(%s, NULL, NULL, :DTINICIO) ', [ColIni, ColIni]));
            Sql.Append(Format('     , %s = DECODE(%s, NULL, NULL, TRUNC(SYSDATE)) ', [ColFim, ColFim]));
          end;
        end
        else
        begin
          Sql.Append(Format('     , %s = NULL ', [ColIni]));
          Sql.Append(Format('     , %s = NULL ', [ColFim]));
        end;
      end
      else
      begin
        Sql.Append(Format('     , %s = TRUNC(SYSDATE) ', [ColIni]));
        Sql.Append(Format('     , %s = TRUNC(SYSDATE) ', [ColFim]));
      end;
    end;
    Sql.Append('WHERE NUMCAIXA = :NUMCAIXA');
    Q.SQL.Text := Sql.ToString;
    if Q.Params.FindParam('DTINICIO') <> nil then
      Q.ParamByName('DTINICIO').AsDateTime := Trunc(ADtInicio);
    Q.ParamByName('NUMCAIXA').AsInteger := FNumCx;
    FConexoes.WinThor.StartTransaction;
    try
      Q.ExecSQL;
      FConexoes.WinThor.Commit;
    except
      FConexoes.WinThor.Rollback;
      raise;
    end;
  finally
    Sql.Free;
    Q.Free;
  end;

  if (AValor = 'N') and (Idx >= 0) then
  begin
    FConexoes.Local.StartTransaction;
    try
      ExecutarLocal(Format('UPDATE PARAMETRO SET %s = CURRENT_DATE', [FLAGS_COM_DATA[Idx].UltimaAtu]));
      FConexoes.Local.Commit;
    except
      FConexoes.Local.Rollback;
      raise;
    end;
  end;
end;

procedure TRepoImportacao.AtivarCargaInicioDia;
var
  Q: TFDQuery;
  UltCli, UltProd, UltPreco: TDateTime;

  function Data(F: TField): TDateTime;
  begin
    if F.IsNull then
      Result := 0
    else
      Result := F.AsDateTime;
  end;

begin
  { O 2030 passa como início do período a última atualização gravada no PARAMETRO (ULTIMAATUCLI,
    ULTIMAATUPROD e ULTIMAATUPRECO, lidos pelo TParametro_BLL); as demais cargas não têm data. }
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT ULTIMAATUCLI, ULTIMAATUPROD, ULTIMAATUPRECO FROM PARAMETRO';
    Q.Open;
    UltCli := Data(Q.Fields[0]);
    UltProd := Data(Q.Fields[1]);
    UltPreco := Data(Q.Fields[2]);
  finally
    Q.Free;
  end;
  ConfirmaAtualizacao('ATUALIZACLIENTE', 'S', UltCli);
  ConfirmaAtualizacao('ATUALIZAPRODUTO', 'S', UltProd);
  ConfirmaAtualizacao('ATUALIZACESTABASICA', 'S');
  ConfirmaAtualizacao('ATUALIZAPRECOEMBALAGEM', 'S', UltPreco);
  ConfirmaAtualizacao('ATUALIZAPRECOREGIAO', 'S', UltPreco);
  ConfirmaAtualizacao('ATUALIZAEMPREGADO', 'S');
  ConfirmaAtualizacao('ATUALIZAFORMAPG', 'S');
  ConfirmaAtualizacao('ATUALIZAPLANO', 'S');
  ConfirmaAtualizacao('ATUALIZAPCCOMISSAOPLPAG', 'S');
  ConfirmaAtualizacao('ATUALIZAPCCOMISSAOUSUR', 'S');
end;

procedure TRepoImportacao.AtivarCargaCompleta;
var
  F: string;
begin
  { Tfrm20001.AtivarCargaCargaCompleta: todos os flags 'S' e datas nulas (carga completa). }
  for F in TODOS_FLAGS do
    ConfirmaAtualizacao(F, 'S');
end;

procedure TRepoImportacao.AtivarCargaSelecionada(const AFlags: TArray<string>);
var
  F: string;
  Ok: Boolean;
  Conhecido: string;
  Q: TFDQuery;
  UltCli: TDateTime;

  function Data(Fld: TField): TDateTime;
  begin
    if Fld.IsNull then
      Result := 0
    else
      Result := Fld.AsDateTime;
  end;

begin
  { Extensão Jurunense: no mesmo dia o F5 não reativa sozinho; o operador escolhe o que forçar.
    Cliente: incremental (ULTIMAATUCLI). Produto/preço: carga completa (DTINI nulo) — o Firebird
    costuma ficar com TABPR/EMBALAGEM atrasados e o período do dia não preenche o buraco. }
  if Length(AFlags) = 0 then
    Exit;

  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT ULTIMAATUCLI FROM PARAMETRO';
    Q.Open;
    UltCli := Data(Q.Fields[0]);
  finally
    Q.Free;
  end;

  for F in AFlags do
  begin
    Ok := False;
    for Conhecido in TODOS_FLAGS do
      if SameText(Conhecido, F) then
      begin
        Ok := True;
        Break;
      end;
    if not Ok then
      raise EPDVErro.CreateFmt('Flag de carga desconhecido: %s', [F]);
    if SameText(F, 'ATUALIZACLIENTE') and (UltCli > 0) then
      ConfirmaAtualizacao(F, 'S', UltCli, True)
    else
      { Produto, preço e demais: 'S' sem data = carga completa daquele cadastro. }
      ConfirmaAtualizacao(F, 'S');
  end;
end;

procedure TRepoImportacao.LerFlags;
var
  Q: TFDQuery;
  F: string;
  Campos: string;
begin
  FFlags.Clear;
  Campos := '';
  for F in TODOS_FLAGS do
  begin
    if Campos <> '' then
      Campos := Campos + ', ';
    Campos := Campos + F;
  end;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := Format('SELECT %s FROM PCCAIXA WHERE NUMCAIXA = :NUMCAIXA', [Campos]);
    Q.ParamByName('NUMCAIXA').AsInteger := FNumCx;
    Q.Open;
    if Q.IsEmpty then
      raise EPDVErro.CreateFmt('O caixa %d não está cadastrado no PCCAIXA do WinThor.', [FNumCx]);
    for F in TODOS_FLAGS do
      FFlags.AddOrSetValue(F, UpperCase(Trim(Q.FieldByName(F).AsString)));
  finally
    Q.Free;
  end;
end;

function TRepoImportacao.Ativo(const AFlag: string): Boolean;
var
  V: string;
begin
  Result := FFlags.TryGetValue(AFlag, V) and (V = 'S');
end;

procedure TRepoImportacao.LerPeriodo(const APrefixo: string; out ADtIni, ADtFim: TDateTime);
var
  Q: TFDQuery;
begin
  ADtIni := 0;
  ADtFim := 0;
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := Format('SELECT %0:sDTINI, %0:sDTFIM, TRUNC(SYSDATE) DATAATUALIZACAO ' +
      '  FROM PCCAIXA WHERE NUMCAIXA = :NUMCAIXA', [APrefixo]);
    Q.ParamByName('NUMCAIXA').AsInteger := FNumCx;
    Q.Open;
    if Q.IsEmpty then
      Exit;
    if not Q.Fields[0].IsNull then
    begin
      ADtIni := Trunc(Q.Fields[0].AsDateTime);
      if Q.Fields[1].IsNull then
        ADtFim := Trunc(Q.FieldByName('DATAATUALIZACAO').AsDateTime)
      else
        ADtFim := Trunc(Q.Fields[1].AsDateTime);
    end;
  finally
    Q.Free;
  end;
end;

procedure TRepoImportacao.LerParametrosLocais;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text :=
      'SELECT QUALPRECO, USAPLANOFILIAL, PRECOREGIAOMULTIPLASEMBALAGENS, UTILIZAVENDAPOREMBALAGEM, ' +
      '       USATRIBUTACAOPORUF, NUMREGIAOTRIBUTACAO, DATAHORAULTIMACARGA ' +
      '  FROM PARAMETRO';
    Q.Open;
    FQualPreco := Trim(Q.FieldByName('QUALPRECO').AsString);
    if FQualPreco = '0' then
      FQualPreco := '';
    FUsaPlanoFilial := UpperCase(Trim(Q.FieldByName('USAPLANOFILIAL').AsString)) = 'S';
    FMultiplasEmbalagens := UpperCase(Trim(Q.FieldByName('PRECOREGIAOMULTIPLASEMBALAGENS').AsString)) = 'S';
    FVendaPorEmbalagem := UpperCase(Trim(Q.FieldByName('UTILIZAVENDAPOREMBALAGEM').AsString));
    if FVendaPorEmbalagem = '' then
      FVendaPorEmbalagem := 'N';
    FUsaTributacaoPorUF := UpperCase(Trim(Q.FieldByName('USATRIBUTACAOPORUF').AsString)) = 'S';
    FNumRegiaoTributacao := Q.FieldByName('NUMREGIAOTRIBUTACAO').AsInteger;
    if Q.FieldByName('DATAHORAULTIMACARGA').IsNull then
      FUltimaCarga := Date
    else
      FUltimaCarga := Q.FieldByName('DATAHORAULTIMACARGA').AsDateTime;
  finally
    Q.Free;
  end;
end;

{ ---------------------------------------------------------------- cópia Oracle -> Firebird }

function TRepoImportacao.Copiar(const ARotulo, ASqlOra: string; AParamsOra: TProc<TFDQuery>;
  const ATabela: string; AModo: TModoGravacao; const AChaves, ASqlLimpar: string): Integer;
var
  QO, QG, QX, QM: TFDQuery;
  Campos: TList<TField>;
  Params, ParamsX: TList<TFDParam>;
  Tamanhos: TList<Integer>;
  Chaves: TArray<string>;
  CampoExclusao: TField;
  Cols, Vals, Onde: string;
  I: Integer;

  procedure Atribuir(P: TFDParam; F: TField; ATamanho: Integer);
  begin
    if F.IsNull then
      P.Clear
    else if EhTexto(P.DataType) and (ATamanho > 0) then
      P.AsString := Copy(F.AsString, 1, ATamanho)
    else
      P.Value := F.Value;
  end;

begin
  Result := 0;
  Informar(ARotulo + '...');
  QO := FConexoes.NovaQueryWinThor;
  QG := FConexoes.NovaQueryLocal;
  QX := FConexoes.NovaQueryLocal;
  QM := FConexoes.NovaQueryLocal;
  Campos := TList<TField>.Create;
  Params := TList<TFDParam>.Create;
  ParamsX := TList<TFDParam>.Create;
  Tamanhos := TList<Integer>.Create;
  try
    QO.ResourceOptions.MacroCreate := False;
    QO.ResourceOptions.MacroExpand := False;
    QO.ResourceOptions.EscapeExpand := False;
    QO.FetchOptions.Unidirectional := True;
    QO.FetchOptions.Mode := fmOnDemand;
    QO.FetchOptions.RowsetSize := 500;
    QO.SQL.Text := ASqlOra;
    if Assigned(AParamsOra) then
      AParamsOra(QO);
    QO.Open;

    CampoExclusao := nil;
    Cols := '';
    Vals := '';
    for I := 0 to QO.FieldCount - 1 do
    begin
      if SameText(QO.Fields[I].FieldName, CAMPO_EXCLUSAO) then
        CampoExclusao := QO.Fields[I]
      else if not QO.Fields[I].FieldName.ToUpper.StartsWith(PREFIXO_CONTROLE) then
      begin
        Campos.Add(QO.Fields[I]);
        if Cols <> '' then
        begin
          Cols := Cols + ', ';
          Vals := Vals + ', ';
        end;
        Cols := Cols + QO.Fields[I].FieldName;
        Vals := Vals + ':' + QO.Fields[I].FieldName;
      end;
    end;

    { Tipo e tamanho de cada coluna local: o parâmetro vai com o tipo do Firebird e o texto é cortado no
      tamanho da coluna (o Oracle às vezes tem campos maiores que a tabela local). }
    QM.SQL.Text := Format('SELECT %s FROM %s WHERE 1 = 0', [Cols, ATabela]);
    QM.Open;

    case AModo of
      mgInserir:
        QG.SQL.Text := Format('INSERT INTO %s (%s) VALUES (%s)', [ATabela, Cols, Vals]);
      mgAtualizarOuInserir:
        QG.SQL.Text := Format('UPDATE OR INSERT INTO %s (%s) VALUES (%s) MATCHING (%s)',
          [ATabela, Cols, Vals, AChaves]);
    end;
    for I := 0 to Campos.Count - 1 do
    begin
      Params.Add(QG.ParamByName(Campos[I].FieldName));
      Params[I].DataType := QM.Fields[I].DataType;
      if EhTexto(QM.Fields[I].DataType) then
        Tamanhos.Add(QM.Fields[I].Size)
      else
        Tamanhos.Add(0);
    end;
    QG.Prepare;

    if CampoExclusao <> nil then
    begin
      Chaves := AChaves.Split([',']);
      Onde := '';
      for I := 0 to High(Chaves) do
      begin
        Chaves[I] := Trim(Chaves[I]);
        if Onde <> '' then
          Onde := Onde + ' AND ';
        Onde := Onde + Format('%0:s = :%0:s', [Chaves[I]]);
      end;
      QX.SQL.Text := Format('DELETE FROM %s WHERE %s', [ATabela, Onde]);
      for I := 0 to High(Chaves) do
      begin
        ParamsX.Add(QX.ParamByName(Chaves[I]));
        ParamsX[I].DataType := QM.FieldByName(Chaves[I]).DataType;
      end;
      QX.Prepare;
    end;

    FConexoes.Local.StartTransaction;
    try
      if ASqlLimpar <> '' then
        ExecutarLocal(ASqlLimpar);
      while not QO.Eof do
      begin
        if (CampoExclusao <> nil) and not CampoExclusao.IsNull then
        begin
          for I := 0 to High(Chaves) do
            Atribuir(ParamsX[I], QO.FieldByName(Chaves[I]), 0);
          QX.ExecSQL;
        end
        else
        begin
          for I := 0 to Campos.Count - 1 do
            Atribuir(Params[I], Campos[I], Tamanhos[I]);
          QG.ExecSQL;
        end;
        Inc(Result);
        if Result mod 200 = 0 then
          Informar(Format('%s (%d)', [ARotulo, Result]));
        QO.Next;
      end;
      FConexoes.Local.Commit;
    except
      on E: Exception do
      begin
        if FConexoes.Local.InTransaction then
          FConexoes.Local.Rollback;
        raise EPDVErro.CreateFmt('%s (%s): %s', [ARotulo, ATabela, E.Message]);
      end;
    end;
    Informar(Format('%s (%d)', [ARotulo, Result]));
  finally
    Tamanhos.Free;
    ParamsX.Free;
    Params.Free;
    Campos.Free;
    QM.Free;
    QX.Free;
    QG.Free;
    QO.Free;
  end;
end;

procedure TRepoImportacao.Etapa(const ANome: string; AProc: TProc);
begin
  try
    AProc();
  except
    on E: Exception do
      FErros.Add(Format('%s: %s', [ANome, E.Message]));
  end;
end;

{ ---------------------------------------------------------------- cargas }

procedure TRepoImportacao.CargaCliente;
var
  DtIni, DtFim: TDateTime;
  Sql: string;
begin
  if not Ativo('ATUALIZACLIENTE') then
    Exit;
  LerPeriodo('ATUALIZACLIENTE', DtIni, DtFim);
  Sql := SQL_ORA_CLIENTE;
  if DtIni > 0 then
    Sql := Sql + SQL_ORA_CLIENTE_PERIODO
  else
    Sql := Sql + SQL_ORA_CLIENTE_COMPLETA;
  Copiar('Clientes', Sql,
    procedure(Q: TFDQuery)
    begin
      if DtIni > 0 then
      begin
        Q.ParamByName('DTINICIO').AsDate := DtIni;
        Q.ParamByName('DTFIM').AsDate := DtFim;
      end;
    end, 'CLIENTE', mgAtualizarOuInserir, 'CODCLI');
  Copiar('Cobrança do Cliente', SQL_ORA_PCCOBCLI, nil, 'PCCOBCLI', mgInserir, '', 'DELETE FROM PCCOBCLI');
  ConfirmaAtualizacao('ATUALIZACLIENTE', 'N');
end;

procedure TRepoImportacao.CargaCestaBasica;
var
  ParFilial: TProc<TFDQuery>;
begin
  if not Ativo('ATUALIZACESTABASICA') then
    Exit;
  ParFilial :=
    procedure(Q: TFDQuery)
    begin
      Q.ParamByName('CODFILIAL').AsString := FCodFilial;
    end;
  Copiar('Cesta Básica', SQL_ORA_PCFORMPROD, ParFilial, 'PCFORMPROD', mgInserir, '', 'DELETE FROM PCFORMPROD');
  Copiar('Cesta Básica Preço Fixo', SQL_ORA_PCPRECOCESTAC, ParFilial, 'PCPRECOCESTAC', mgInserir, '',
    'DELETE FROM PCPRECOCESTAC');
  Copiar('Cesta Básica Preço Fixo Itens', SQL_ORA_PCPRECOCESTAI, nil, 'PCPRECOCESTAI', mgInserir, '',
    'DELETE FROM PCPRECOCESTAI');
  ConfirmaAtualizacao('ATUALIZACESTABASICA', 'N');
end;

procedure TRepoImportacao.CargaPlano;
var
  ParFilial: TProc<TFDQuery>;
  SqlPlano, SqlRestricao: string;
begin
  if not Ativo('ATUALIZAPLANO') then
    Exit;
  ParFilial :=
    procedure(Q: TFDQuery)
    begin
      if Q.Params.FindParam('CODFILIAL') <> nil then
        Q.ParamByName('CODFILIAL').AsString := FCodFilial;
    end;
  SqlPlano := SQL_ORA_PLANOPAGTO;
  SqlRestricao := SQL_ORA_PCPLPAGRESTRICAO;
  if FUsaPlanoFilial then
  begin
    SqlPlano := SqlPlano + SQL_ORA_PLANOPAGTO_FILIAL;
    SqlRestricao := SqlRestricao + SQL_ORA_PCPLPAGRESTRICAO_FILIAL;
  end;
  Copiar('Plano de Pagamento', SqlPlano, ParFilial, 'PLANOPAGTO', mgInserir, '', 'DELETE FROM PLANOPAGTO');
  Copiar('Prazo adicional', SQL_ORA_PCPRAZOADICIONAL, ParFilial, 'PCPRAZOADICIONAL', mgInserir, '',
    'DELETE FROM PCPRAZOADICIONAL');
  Copiar('Restrições Plano de Pagamento', SqlRestricao, ParFilial, 'PCPLPAGRESTRICAO', mgAtualizarOuInserir,
    'CODPLPAG, CODRESTRICAO, TIPORESTRICAO', 'DELETE FROM PCPLPAGRESTRICAO');
  ConfirmaAtualizacao('ATUALIZAPLANO', 'N');
end;

procedure TRepoImportacao.CargaFormaPg;
begin
  if not Ativo('ATUALIZAFORMAPG') then
    Exit;
  Copiar('Forma de Pagto / Cobranças', SQL_ORA_COBRANCA,
    procedure(Q: TFDQuery)
    begin
      Q.ParamByName('CODFILIAL').AsString := FCodFilial;
    end, 'COBRANCA', mgAtualizarOuInserir, 'CODCOB');
  Copiar('Forma de Pagto / Operadora Cartão', SQL_ORA_PCOPERADORACARTAO, nil, 'PCOPERADORACARTAO', mgInserir,
    '', 'DELETE FROM PCOPERADORACARTAO');
  Copiar('Forma de Pagto / Banco', SQL_ORA_PCBANCO, nil, 'PCBANCO', mgInserir, '', 'DELETE FROM PCBANCO');
  ConfirmaAtualizacao('ATUALIZAFORMAPG', 'N');
end;

procedure TRepoImportacao.CargaEmpregado;
begin
  if not Ativo('ATUALIZAEMPREGADO') then
    Exit;
  Copiar('Empregados', SQL_ORA_EMPREGADO, nil, 'EMPREGADO', mgInserir, '', 'DELETE FROM EMPREGADO');
  Copiar('Profissional', SQL_ORA_PCPROFISSIONAL, nil, 'PCPROFISSIONAL', mgInserir, '',
    'DELETE FROM PCPROFISSIONAL');
  ConfirmaAtualizacao('ATUALIZAEMPREGADO', 'N');
end;

procedure TRepoImportacao.CargaLayout;
begin
  if not Ativo('ATUALIZALAYOUT') then
    Exit;
  Copiar('PCDOCC', SQL_ORA_DOCC, nil, 'DOCC', mgInserir, '', 'DELETE FROM DOCC');
  Copiar('PCDOCI', SQL_ORA_DOCI, nil, 'DOCI', mgInserir, '', 'DELETE FROM DOCI');
  ConfirmaAtualizacao('ATUALIZALAYOUT', 'N');
end;

procedure TRepoImportacao.CargaSetor;
begin
  if not Ativo('ATUALIZASETOR') then
    Exit;
  Copiar('Setor', SQL_ORA_SETOR, nil, 'SETOR', mgInserir, '', 'DELETE FROM SETOR');
  ConfirmaAtualizacao('ATUALIZASETOR', 'N');
end;

procedure TRepoImportacao.CargaTributacao;
begin
  if not Ativo('ATUALIZATRIBUTACAO') then
    Exit;
  Copiar('Tributação', SQL_ORA_TRIBUTACAO, nil, 'TRIBUTACAO', mgInserir, '', 'DELETE FROM TRIBUTACAO');
  ConfirmaAtualizacao('ATUALIZATRIBUTACAO', 'N');
end;

procedure TRepoImportacao.CargaCFO;
begin
  if not Ativo('ATUALIZACFO') then
    Exit;
  Copiar('CFO', SQL_ORA_CFO, nil, 'CFO', mgInserir, '', 'DELETE FROM CFO');
  ConfirmaAtualizacao('ATUALIZACFO', 'N');
end;

procedure TRepoImportacao.CargaProduto;
var
  DtIni, DtFim: TDateTime;
  Sql: string;
  NumRegiao: Integer;
  ParPeriodo: TProc<TFDQuery>;
  Q: TFDQuery;
begin
  if not Ativo('ATUALIZAPRODUTO') then
    Exit;
  LerPeriodo('ATUALIZAPRODUTO', DtIni, DtFim);
  ParPeriodo :=
    procedure(AQ: TFDQuery)
    begin
      if AQ.Params.FindParam('CODFILIAL') <> nil then
        AQ.ParamByName('CODFILIAL').AsString := FCodFilial;
      if AQ.Params.FindParam('DTINICIO') <> nil then
      begin
        AQ.ParamByName('DTINICIO').AsDate := DtIni;
        AQ.ParamByName('DTFIM').AsDate := DtFim;
      end;
    end;

  Copiar('Preço Promocional', SQL_ORA_PCPRECOPROM, ParPeriodo, 'PCPRECOPROM', mgInserir, '',
    'DELETE FROM PCPRECOPROM');

  Sql := SQL_ORA_PRODUTO;
  if DtIni > 0 then
    Sql := Sql + SQL_ORA_PRODUTO_PERIODO;
  Copiar('Produto', Sql, ParPeriodo, 'PRODUTO', mgAtualizarOuInserir, 'CODPROD');

  if FUsaTributacaoPorUF then
  begin
    Sql := SQL_ORA_PCTABTRIB;
    if DtIni > 0 then
      Sql := Sql + SQL_ORA_PCTABTRIB_PERIODO;
    Copiar('Tributação por Estado', Sql, ParPeriodo, 'PCTABTRIB', mgAtualizarOuInserir,
      'CODPROD, CODFILIALNF, UFDESTINO');
  end
  else
  begin
    NumRegiao := FNumRegiaoTributacao;
    if NumRegiao <= 0 then
    begin
      Q := FConexoes.NovaQueryWinThor;
      try
        Q.SQL.Text := 'SELECT NUMREGIAO FROM PCFILIAL WHERE CODIGO = :CODIGO';
        Q.ParamByName('CODIGO').AsString := FCodFilial;
        Q.Open;
        NumRegiao := Q.Fields[0].AsInteger;
      finally
        Q.Free;
      end;
    end;
    Sql := SQL_ORA_TABPR;
    if DtIni > 0 then
      Sql := Sql + SQL_ORA_PRODUTO_PERIODO;
    Copiar('Tributação por Região', Sql,
      procedure(AQ: TFDQuery)
      begin
        AQ.ParamByName('NUMREGIAO').AsInteger := NumRegiao;
        if AQ.Params.FindParam('DTINICIO') <> nil then
        begin
          AQ.ParamByName('DTINICIO').AsDate := DtIni;
          AQ.ParamByName('DTFIM').AsDate := DtFim;
        end;
      end, 'TABPR', mgAtualizarOuInserir, 'CODPROD, NUMREGIAO',
      Format('DELETE FROM TABPR WHERE NUMREGIAO <> %d', [NumRegiao]));
  end;
  ConfirmaAtualizacao('ATUALIZAPRODUTO', 'N');
end;

procedure TRepoImportacao.CargaPreco;
var
  Q: TFDQuery;
  PorEmbalagem: Boolean;
begin
  { AtualizarPreco: PRECOPOREMBALAGEM (parâmetro da filial no WinThor) decide entre preço por embalagem e
    preço por região. }
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := SQL_ORA_PRECOPOREMBALAGEM;
    Q.ParamByName('CODFILIAL').AsString := FCodFilial;
    Q.Open;
    PorEmbalagem := UpperCase(Trim(Q.Fields[0].AsString)) = 'S';
  finally
    Q.Free;
  end;
  if PorEmbalagem then
    CargaPrecoEmbalagem
  else
    CargaPrecoRegiao;
end;

procedure TRepoImportacao.CargaPrecoRegiao;
var
  DtIni, DtFim: TDateTime;
  Q: TFDQuery;
  Periodo1, Periodo2, Interna: string;
  ParPreco: TProc<TFDQuery>;
begin
  if not Ativo('ATUALIZAPRECOREGIAO') then
    Exit;
  Informar('Preço por Região...');
  Q := FConexoes.NovaQueryWinThor;
  try
    Q.SQL.Text := 'SELECT NUMREGIAO FROM PCFILIAL WHERE CODIGO = :CODIGO';
    Q.ParamByName('CODIGO').AsString := FCodFilial;
    Q.Open;
    if Q.IsEmpty or Q.Fields[0].IsNull then
      raise EPDVErro.Create('Não foi informado o campo "Regiao" na rotina PCSIS4147 para importação de ' +
        'preços.A filial configurada para esse caixa é: ' + FCodFilial);
  finally
    Q.Free;
  end;
  LerPeriodo('ATUALIZAPRECOREGIAO', DtIni, DtFim);
  ParPreco :=
    procedure(AQ: TFDQuery)
    begin
      AQ.ParamByName('CODFILIAL').AsString := FCodFilial;
      if AQ.Params.FindParam('VENDAPOREMBALAGEM') <> nil then
        AQ.ParamByName('VENDAPOREMBALAGEM').AsString := FVendaPorEmbalagem;
      if AQ.Params.FindParam('DTINICIO') <> nil then
      begin
        AQ.ParamByName('DTINICIO').AsDate := DtIni;
        AQ.ParamByName('DTFIM').AsDate := DtFim;
        AQ.ParamByName('DTULTIMACARGA').AsDateTime := FUltimaCarga;
      end;
    end;

  Periodo1 := '';
  Periodo2 := '';
  if DtIni > 0 then
  begin
    Periodo1 := SQL_ORA_EMBALAGEM_REGIAO_P1_PERIODO;
    Periodo2 := SQL_ORA_EMBALAGEM_REGIAO_P2_PERIODO;
  end;

  if DtIni > 0 then
    Copiar('Preço por Região/Estoque', Format(SQL_ORA_ESTOQUE_REGIAO, [SQL_ORA_ESTOQUE_REGIAO_PERIODO]),
      ParPreco, 'ESTOQUE', mgAtualizarOuInserir, 'CODFILIAL, CODPROD')
  else
    Copiar('Preço por Região/Estoque', Format(SQL_ORA_ESTOQUE_REGIAO, ['']), ParPreco, 'ESTOQUE',
      mgAtualizarOuInserir, 'CODFILIAL, CODPROD');

  if FMultiplasEmbalagens then
    Interna := Format(SQL_ORA_EMBALAGEM_REGIAO_P1, [FQualPreco, Periodo1, SQL_ORA_EMBALAGEM_REGIAO_SEM_EMB]) +
      Format(SQL_ORA_EMBALAGEM_REGIAO_P2, [FQualPreco, Periodo2])
  else
    Interna := Format(SQL_ORA_EMBALAGEM_REGIAO_P1, [FQualPreco, Periodo1, '']);
  Copiar('Preço por Região/Embalagem', Format(SQL_ORA_EMBALAGEM_REGIAO, [Interna]), ParPreco, 'EMBALAGEM',
    mgAtualizarOuInserir, 'CODBARRA');
  ConfirmaAtualizacao('ATUALIZAPRECOREGIAO', 'N');
end;

procedure TRepoImportacao.CargaPrecoEmbalagem;
var
  DtIni, DtFim: TDateTime;
  Periodo: string;
  ParPreco: TProc<TFDQuery>;
begin
  if not Ativo('ATUALIZAPRECOEMBALAGEM') then
    Exit;
  Informar('Preço por Embalagem...');
  LerPeriodo('ATUALIZAPRECOEMBALAGEM', DtIni, DtFim);
  ParPreco :=
    procedure(AQ: TFDQuery)
    begin
      AQ.ParamByName('CODFILIAL').AsString := FCodFilial;
      if AQ.Params.FindParam('VENDAPOREMBALAGEM') <> nil then
        AQ.ParamByName('VENDAPOREMBALAGEM').AsString := FVendaPorEmbalagem;
      if AQ.Params.FindParam('DTINICIO') <> nil then
      begin
        AQ.ParamByName('DTINICIO').AsDate := DtIni;
        AQ.ParamByName('DTFIM').AsDate := DtFim;
        AQ.ParamByName('DTULTIMACARGA').AsDateTime := FUltimaCarga;
      end;
    end;
  Periodo := '';
  if DtIni > 0 then
    Periodo := SQL_ORA_EMBALAGEM_PERIODO;
  Copiar('Preço por Embalagem/Estoque', Format(SQL_ORA_ESTOQUE_EMBALAGEM, [Periodo]), ParPreco, 'ESTOQUE',
    mgAtualizarOuInserir, 'CODFILIAL, CODPROD');
  Copiar('Preço por Embalagem', Format(SQL_ORA_EMBALAGEM_EMB, [Periodo]), ParPreco, 'EMBALAGEM',
    mgAtualizarOuInserir, 'CODBARRA');
  ConfirmaAtualizacao('ATUALIZAPRECOEMBALAGEM', 'N');
end;

procedure TRepoImportacao.CargaComissaoPlano;
begin
  if not Ativo('ATUALIZAPCCOMISSAOPLPAG') then
    Exit;
  Copiar('Comissão Progressiva por Plano Pagto', SQL_ORA_PCCOMISSAOPLPAG, nil, 'PCCOMISSAOPLPAG', mgInserir, '',
    'DELETE FROM PCCOMISSAOPLPAG');
  ConfirmaAtualizacao('ATUALIZAPCCOMISSAOPLPAG', 'N');
end;

procedure TRepoImportacao.CargaComissaoRCA;
begin
  if not Ativo('ATUALIZAPCCOMISSAOUSUR') then
    Exit;
  Copiar('Comissão Progressiva por Vendedor (RCA)', SQL_ORA_PCCOMISSAOUSUR, nil, 'PCCOMISSAOUSUR', mgInserir, '',
    'DELETE FROM PCCOMISSAOUSUR');
  ConfirmaAtualizacao('ATUALIZAPCCOMISSAOUSUR', 'N');
end;

procedure TRepoImportacao.CargaPermissao131;
begin
  { ImportarPermissao131: roda sempre (não tem flag). }
  Copiar('Permissão 131 (PCLIB)', SQL_ORA_PCBANCOCAIXA, nil, 'PCBANCOCAIXA', mgInserir, '',
    'DELETE FROM PCBANCOCAIXA');
end;

procedure TRepoImportacao.CargaComplementar;
begin
  { Unt20001: AtualizaPCDOTZC, PCLIMCREDCOB, CEST e POS — no PDV Jurunense rodam sempre no F5. }
  Copiar('Limite crédito por cobrança', SQL_ORA_PCLIMCREDCOB, nil, 'PCLIMCREDCOB', mgInserir, '',
    'DELETE FROM PCLIMCREDCOB');
  Copiar('DOTZ', SQL_ORA_PCDOTZC, nil, 'PCDOTZC', mgInserir, '', 'DELETE FROM PCDOTZC');
  Copiar('CEST', SQL_ORA_PCCEST, nil, 'PCCEST', mgInserir, '', 'DELETE FROM PCCEST');
  Copiar('CEST produto', SQL_ORA_PCCESTPRODUTO, nil, 'PCCESTPRODUTO', mgInserir, '',
    'DELETE FROM PCCESTPRODUTO');
  Copiar('Equipamento POS', SQL_ORA_PCEQUIPAMENTOPOS, nil, 'PCEQUIPAMENTOPOS', mgInserir, '',
    'DELETE FROM PCEQUIPAMENTOPOS');
end;

function TRepoImportacao.Importar(AProgresso: TProgressoCarga): string;
begin
  FProgresso := AProgresso;
  FErros.Clear;
  if not FConexoes.WinThorDisponivel then
    raise EPDVErro.Create('Rotina está trabalhando offline!');

  LerParametrosLocais;
  { Espelho Hub/535 (PCFILIAL → PARAMETRO), antes das demais cargas. }
  try
    with TRepoParametros.Create(FConexoes) do
    try
      if AtualizarHubDoWinThor(FCodFilial) then
        Informar('Payment Hub (rotina 535) atualizado no PARAMETRO local');
    finally
      Free;
    end;
  except
    on E: Exception do
      FErros.Add('Payment Hub / 535: ' + E.Message);
  end;
  { Espelho da filial (PCFILIAL/PARAMFILIAL → PARAMETRO): emitente da NFC-e e parâmetros de venda. }
  try
    with TRepoParametros.Create(FConexoes) do
    try
      if AtualizarFilialDoWinThor(FCodFilial) then
        Informar('Parâmetros da filial atualizados no PARAMETRO local');
    finally
      Free;
    end;
  except
    on E: Exception do
      FErros.Add('Parâmetros da filial: ' + E.Message);
  end;
  { Certificado A1 + CSC da rotina 535 (PCFILIAL.CERTIFICADOA1 → PARAMETRO). }
  try
    with TRepoParametros.Create(FConexoes) do
    try
      if AtualizarCertificadoDoWinThor(FCodFilial) then
        Informar('Certificado A1 / CSC (rotina 535) atualizado no PARAMETRO local');
    finally
      Free;
    end;
  except
    on E: Exception do
      FErros.Add('Certificado A1 / 535: ' + E.Message);
  end;
  { Timer1Timer: grava o início da carga em PARAMETRO.DATAHORAULTIMACARGA (o valor anterior fica em
    FUltimaCarga, usado nos filtros de promoção vigente das cargas de preço). }
  FConexoes.Local.StartTransaction;
  try
    ExecutarLocal('UPDATE PARAMETRO SET DATAHORAULTIMACARGA = CURRENT_TIMESTAMP');
    FConexoes.Local.Commit;
  except
    FConexoes.Local.Rollback;
    raise;
  end;

  Informar('AtualizaPCCAIXA');
  LerFlags;

  { Mesma ordem do Timer1Timer do 2030 (o cliente, que lá roda numa thread em paralelo, aqui vai primeiro). }
  Etapa('Clientes', CargaCliente);
  Etapa('Cesta Básica', CargaCestaBasica);
  Etapa('Plano de Pagamento', CargaPlano);
  Etapa('Forma de Pagamento', CargaFormaPg);
  Etapa('Empregados', CargaEmpregado);
  Etapa('Layout', CargaLayout);
  Etapa('Setor', CargaSetor);
  Etapa('Tributação', CargaTributacao);
  Etapa('CFO', CargaCFO);
  Etapa('Produto', CargaProduto);
  Etapa('Preço', CargaPreco);
  Etapa('Comissão por Plano', CargaComissaoPlano);
  Etapa('Comissão por RCA', CargaComissaoRCA);
  Etapa('Permissão 131', CargaPermissao131);
  Etapa('Complementar (CEST/DOTZ/LimCred/POS)', CargaComplementar);

  Result := FErros.Text;
end;

end.
