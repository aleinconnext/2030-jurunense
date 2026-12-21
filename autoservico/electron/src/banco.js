const fs = require("fs");
const path = require("path");
const Database = require("better-sqlite3");

const SCHEMA = `
CREATE TABLE IF NOT EXISTS _CONFIG (CHAVE TEXT PRIMARY KEY, VALOR TEXT);
CREATE TABLE IF NOT EXISTS _EVENTOS (
  SEQ INTEGER PRIMARY KEY AUTOINCREMENT, ID TEXT UNIQUE, TIPO TEXT,
  CRIADO TEXT, PAYLOAD TEXT, ESTADO TEXT, MENSAGEM TEXT, TENTATIVAS INTEGER DEFAULT 0, RESPOSTA TEXT
);
CREATE TABLE IF NOT EXISTS PARAMETRO (
  PROXNUMAUX INTEGER, PROXNUMCOO INTEGER, ULTIMAATUCLI TEXT, ULTIMAATUPROD TEXT,
  ULTIMAATUPRECO TEXT, DATAHORAULTIMACARGA TEXT, DATAHORA_PRIMEIRODOCUMENTO_ECF TEXT,
  CODFUNC INTEGER, DTINICIO TEXT, DTFIM TEXT
);
CREATE TABLE IF NOT EXISTS PRODUTO (
  CODPROD INTEGER PRIMARY KEY, DESCRICAO TEXT, ACEITAVENDAFRACAO TEXT, PROIBIDAVENDA TEXT,
  NBM TEXT, CODCEST TEXT, PERPIS REAL, PERCOFINS REAL, DTEXCLUSAO TEXT, GRUPO TEXT
);
CREATE TABLE IF NOT EXISTS EMBALAGEM (
  CODPROD INTEGER, CODBARRA TEXT, UNIDADE TEXT, PVENDA REAL, POFERTA REAL,
  DTOFERTAINI TEXT, DTOFERTAFIM TEXT, EXCLUIDO TEXT, QTUNIT REAL
);
CREATE TABLE IF NOT EXISTS ESTOQUE (CODPROD INTEGER, CODFILIAL TEXT, QTESTGER REAL);
CREATE TABLE IF NOT EXISTS TABPR (CODPROD INTEGER, NUMREGIAO INTEGER, CODST INTEGER);
CREATE TABLE IF NOT EXISTS TRIBUTACAO (
  CODTRIBUT INTEGER PRIMARY KEY, SITTRIBUT TEXT, ALIQICMS REAL, ALIQICMS1 REAL,
  PERBASERED REAL, CODFISCALEST INTEGER, CODICMTAB REAL, PERCTRIBUTOS REAL
);
CREATE TABLE IF NOT EXISTS COBRANCA (
  CODCOB TEXT PRIMARY KEY, DESCRICAO TEXT, CODCOBSEFAZ TEXT,
  CARTEIRADIGITAL TEXT, NOMECARTEIRADIGITAL TEXT
);
CREATE TABLE IF NOT EXISTS EMPREGADO (
  CODFUNC INTEGER PRIMARY KEY, NOME TEXT, SENHA TEXT, CODVEND INTEGER, CODSUP INTEGER, SITUACAO TEXT
);
CREATE TABLE IF NOT EXISTS CLIENTE (
  CODCLI INTEGER PRIMARY KEY, CLIENTE TEXT, CODPLPAG INTEGER, CODCOB TEXT, CODVEND INTEGER, NUMREGIAO INTEGER
);
CREATE TABLE IF NOT EXISTS PLANOPAGTO (CODPLPAG INTEGER PRIMARY KEY, DESCRICAO TEXT);
CREATE TABLE IF NOT EXISTS NFSAID (
  NUMNOTA INTEGER PRIMARY KEY, SERIE TEXT, CODFILIAL TEXT, NUMCX INTEGER, DTSAIDA TEXT,
  CODCLI INTEGER, CODVEND INTEGER, CODFUNC INTEGER, CODCOB TEXT, VLTOTAL REAL,
  CHAVENFCE TEXT, QRCODENFCE TEXT, SITUACAONFCE TEXT, TIPOEMISSAO TEXT, PROTOCOLONFCE TEXT
);
CREATE TABLE IF NOT EXISTS SAIDAI (
  NUMNOTA INTEGER, SEQ INTEGER, CODPROD INTEGER, QT REAL, PVENDA REAL, VLTOTAL REAL
);
CREATE TABLE IF NOT EXISTS CRECEBER (
  NUMNOTA INTEGER, CODCOB TEXT, VALOR REAL, NSUTEF TEXT, NUMTRANSPAGDIGITAL TEXT, NSUPAGDIGITAL TEXT
);
CREATE TABLE IF NOT EXISTS PCDETALHECUPOM (
  CODFILIAL TEXT, NUMCAIXA INTEGER, NUMCAIXAFISCAL INTEGER, COO INTEGER, CCF INTEGER,
  GNF INTEGER, CODCOB TEXT, VALORPAGO REAL, INDICADORESTORNO TEXT, VALORESTORNO REAL,
  TIPO TEXT, DATA TEXT, IMPORTADO TEXT, CODBANCO INTEGER, CODFUNC INTEGER
);
CREATE TABLE IF NOT EXISTS CUPOM_GAIOLA (
  CODIGO TEXT PRIMARY KEY, NUMNOTA INTEGER, GAIOLA INTEGER, TOKEN TEXT,
  USADO TEXT DEFAULT 'N', CRIADO TEXT
);
CREATE INDEX IF NOT EXISTS IX_EMB_BARRA ON EMBALAGEM(CODBARRA);
CREATE INDEX IF NOT EXISTS IX_EMB_PROD ON EMBALAGEM(CODPROD);
`;

function agoraSql() {
  const d = new Date();
  const p = (n) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}`;
}

function hoje() {
  const d = new Date();
  const p = (n) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

class Banco {
  constructor(caminho) {
    fs.mkdirSync(path.dirname(caminho), { recursive: true });
    this.db = new Database(caminho);
    this.db.pragma("journal_mode = WAL");
    this.db.exec(SCHEMA);
    const n = this.db.prepare("SELECT COUNT(*) AS n FROM PARAMETRO").get().n;
    if (n === 0) this.db.prepare("INSERT INTO PARAMETRO (PROXNUMAUX, PROXNUMCOO) VALUES (1, 1)").run();
  }

  close() {
    this.db.close();
  }

  config(chave) {
    const r = this.db.prepare("SELECT VALOR FROM _CONFIG WHERE CHAVE = ?").get(chave);
    return r ? r.VALOR : null;
  }

  salvarConfig(chave, valor) {
    this.db
      .prepare(
        "INSERT INTO _CONFIG (CHAVE, VALOR) VALUES (?, ?) ON CONFLICT(CHAVE) DO UPDATE SET VALOR = excluded.VALOR"
      )
      .run(chave, valor);
  }

  parametro(coluna) {
    try {
      const r = this.db.prepare(`SELECT "${coluna}" AS v FROM PARAMETRO`).get();
      if (!r || r.v == null) return null;
      return String(r.v);
    } catch (_) {
      return null;
    }
  }

  definirParametro(coluna, valor) {
    this.db.prepare(`UPDATE PARAMETRO SET "${coluna}" = ?`).run(valor);
  }

  valoresDoPos() {
    const o = {};
    for (const c of [
      "PROXNUMAUX",
      "PROXNUMCOO",
      "ULTIMAATUCLI",
      "ULTIMAATUPROD",
      "ULTIMAATUPRECO",
      "DATAHORAULTIMACARGA",
      "CODFUNC",
      "DTINICIO",
      "DTFIM",
    ]) {
      o[c] = this.parametro(c);
    }
    return o;
  }

  proxNumNota() {
    return Math.max(1, Number(this.parametro("PROXNUMAUX") || 1));
  }

  garantirColunaParametro(coluna) {
    const nomes = this.db.prepare("PRAGMA table_info(PARAMETRO)").all().map((r) => String(r.name).toUpperCase());
    if (!nomes.includes(coluna.toUpperCase())) {
      this.db.exec(`ALTER TABLE PARAMETRO ADD COLUMN "${coluna}" TEXT`);
    }
  }

  existeTabela(nome) {
    const r = this.db.prepare("SELECT COUNT(*) AS n FROM sqlite_master WHERE type='table' AND name=?").get(nome);
    return r.n > 0;
  }

  temColuna(tabela, coluna) {
    if (!this.existeTabela(tabela)) return false;
    const nomes = this.db.prepare(`PRAGMA table_info("${tabela}")`).all().map((r) => String(r.name).toUpperCase());
    return nomes.includes(coluna.toUpperCase());
  }

  garantirColunas(tabela, colunas) {
    if (!this.existeTabela(tabela)) {
      const defs = colunas.map((c) => `"${c.nome || "COL"}" ${c.tipo || "TEXT"}`).join(", ");
      this.db.exec(`CREATE TABLE IF NOT EXISTS "${tabela}" (${defs})`);
      return;
    }
    const existentes = this.db.prepare(`PRAGMA table_info("${tabela}")`).all().map((r) => String(r.name).toUpperCase());
    for (const c of colunas) {
      const nome = String(c.nome || "").toUpperCase();
      if (nome && !existentes.includes(nome)) {
        this.db.exec(`ALTER TABLE "${tabela}" ADD COLUMN "${nome}" ${c.tipo || "TEXT"}`);
      }
    }
  }

  buscarProduto(codigo, cfg) {
    const barra = String(codigo || "").trim();
    if (!barra) return null;
    const grupo = this.temColuna("PRODUTO", "GRUPO")
      ? "COALESCE(PRODUTO.GRUPO, '')"
      : this.temColuna("PRODUTO", "TIPOMERC")
        ? "COALESCE(PRODUTO.TIPOMERC, '')"
        : "''";
    const dtexclusao = this.temColuna("PRODUTO", "DTEXCLUSAO") ? "PRODUTO.DTEXCLUSAO IS NULL" : "1=1";
    const sqlBase = `SELECT PRODUTO.CODPROD AS codprod, PRODUTO.DESCRICAO AS descricao, EMBALAGEM.CODBARRA AS codbarra,
        EMBALAGEM.UNIDADE AS unidade, EMBALAGEM.PVENDA AS pvenda, EMBALAGEM.POFERTA AS poferta,
        EMBALAGEM.DTOFERTAINI AS dtofertaini, EMBALAGEM.DTOFERTAFIM AS dtofertafim,
        PRODUTO.ACEITAVENDAFRACAO AS aceita, PRODUTO.PROIBIDAVENDA AS proibida,
        COALESCE(ESTOQUE.QTESTGER, 0) AS saldo, ${grupo} AS grupo
      FROM PRODUTO
      JOIN EMBALAGEM ON PRODUTO.CODPROD = EMBALAGEM.CODPROD
      LEFT JOIN ESTOQUE ON ESTOQUE.CODPROD = PRODUTO.CODPROD AND ESTOQUE.CODFILIAL = ?
      WHERE ${dtexclusao} AND COALESCE(EMBALAGEM.EXCLUIDO, 'N') <> 'S' `;
    const barraSql = `${sqlBase} AND (CAST(ROUND(EMBALAGEM.CODBARRA) AS INTEGER) = CAST(? AS INTEGER)
        OR CAST(EMBALAGEM.CODBARRA AS TEXT) = ?) ORDER BY EMBALAGEM.QTUNIT`;
    let row = this.db.prepare(barraSql).get(cfg.codFilial, barra, barra);
    if (!row && barra.length <= 8) {
      row = this.db.prepare(`${sqlBase} AND PRODUTO.CODPROD = ? ORDER BY EMBALAGEM.QTUNIT`).get(cfg.codFilial, barra);
    }
    if (!row) return null;
    const p = this.montarProduto(row);
    this.completarTributacao(p, cfg);
    return p;
  }

  montarProduto(row) {
    const pTabela = Number(row.pvenda || 0);
    const pOferta = Number(row.poferta || 0);
    const ini = String(row.dtofertaini || "");
    const fim = String(row.dtofertafim || "");
    const dia = hoje();
    const oferta = pOferta > 0 && ini.length >= 10 && fim.length >= 10 && ini.slice(0, 10) <= dia && fim.slice(0, 10) >= dia;
    return {
      codprod: Number(row.codprod),
      descricao: String(row.descricao || "").trim(),
      codbarra: String(row.codbarra == null ? "" : row.codbarra).replace(/\.0$/, ""),
      unidade: String(row.unidade || "UN").trim() || "UN",
      preco: oferta ? pOferta : pTabela,
      emOferta: oferta,
      aceitaFracao: String(row.aceita || "").toUpperCase() === "S",
      proibidaVenda: String(row.proibida || "").toUpperCase() === "S",
      saldo: Number(row.saldo || 0),
      grupo: String(row.grupo || ""),
      ncm: "",
      perPis: 0,
      perCofins: 0,
      perIcm: 0,
      sitTribut: "00",
      codFiscal: 5102,
      percTributos: 0,
    };
  }

  completarTributacao(p, cfg) {
    if (this.temColuna("PRODUTO", "NBM")) {
      const r = this.db.prepare("SELECT NBM, PERPIS, PERCOFINS FROM PRODUTO WHERE CODPROD=?").get(p.codprod);
      if (r) {
        p.ncm = String(r.NBM || "");
        p.perPis = Number(r.PERPIS || 0);
        p.perCofins = Number(r.PERCOFINS || 0);
      }
    }
    if (this.existeTabela("TABPR") && this.existeTabela("TRIBUTACAO")) {
      const r = this.db
        .prepare(
          `SELECT TRIBUTACAO.SITTRIBUT, TRIBUTACAO.ALIQICMS, TRIBUTACAO.CODFISCALEST, TRIBUTACAO.PERCTRIBUTOS
           FROM TABPR JOIN TRIBUTACAO ON TABPR.CODST = TRIBUTACAO.CODTRIBUT
           WHERE TABPR.CODPROD=? AND TABPR.NUMREGIAO=?`
        )
        .get(p.codprod, cfg.numRegiao);
      if (r) {
        const sit = String(r.SITTRIBUT || "");
        p.sitTribut = sit || "00";
        p.perIcm = Number(r.ALIQICMS || 0);
        const cfop = Number(r.CODFISCALEST || 0);
        p.codFiscal = cfop <= 0 ? 5102 : cfop;
        p.percTributos = Number(r.PERCTRIBUTOS || 0);
      }
    }
  }

  produtoAleatorio(cfg) {
    const r = this.db
      .prepare(
        `SELECT EMBALAGEM.CODBARRA AS barra FROM EMBALAGEM
         JOIN PRODUTO ON PRODUTO.CODPROD = EMBALAGEM.CODPROD
         WHERE COALESCE(EMBALAGEM.EXCLUIDO,'N') <> 'S'
         ORDER BY RANDOM() LIMIT 1`
      )
      .get();
    if (!r || r.barra == null) return null;
    return this.buscarProduto(String(r.barra), cfg);
  }

  operador(codFunc) {
    if (!this.existeTabela("EMPREGADO")) return null;
    const sit = this.temColuna("EMPREGADO", "SITUACAO") ? " AND COALESCE(SITUACAO, 'A') = 'A'" : "";
    try {
      return (
        this.db
          .prepare(`SELECT CODFUNC, NOME, SENHA, CODVEND, CODSUP FROM EMPREGADO WHERE CODFUNC = ?${sit}`)
          .get(Number(codFunc)) || null
      );
    } catch (_) {
      return null;
    }
  }

  cobranca(codcob) {
    return this.db.prepare("SELECT CODCOB, DESCRICAO, COALESCE(CODCOBSEFAZ,'') AS sefaz FROM COBRANCA WHERE CODCOB = ?").get(codcob) || null;
  }

  carteiraPix() {
    return (
      this.db
        .prepare(
          `SELECT CODCOB, COALESCE(NOMECARTEIRADIGITAL, 'pix') AS nome FROM COBRANCA
           WHERE UPPER(COALESCE(CARTEIRADIGITAL,'N')) = 'S'
             AND (UPPER(CODCOB) = 'PIX' OR UPPER(COALESCE(NOMECARTEIRADIGITAL,'')) = 'PIX')
           LIMIT 1`
        )
        .get() || null
    );
  }

  temCarteira() {
    const r = this.db.prepare("SELECT COUNT(*) AS n FROM COBRANCA WHERE UPPER(COALESCE(CARTEIRADIGITAL,'N'))='S'").get();
    return r.n > 0;
  }

  formasLiberadas(opcoes) {
    const listarCarteira = !!(opcoes && opcoes.listarCarteiraDigital);
    let formas = [
      { id: "pix", rotulo: "Pix", tipo: "qr" },
      { id: "debito", rotulo: "Cartão de débito", tipo: "cartao" },
      { id: "credito", rotulo: "Crédito parcelado", tipo: "cartao" },
      { id: "carteira", rotulo: "Carteira digital", tipo: "qr" },
    ];
    const n = this.db.prepare("SELECT COUNT(*) AS n FROM COBRANCA").get().n;
    if (n > 0) {
      formas = formas.filter((f) => {
        if (f.id === "pix") return !!this.carteiraPix();
        if (f.id === "carteira") return this.temCarteira();
        if (f.id === "debito" || f.id === "credito") return !!this.cobranca("CAR") || !!this.cobranca("D") || n > 0;
        return true;
      });
    }
    if (!listarCarteira) formas = formas.filter((f) => f.id !== "carteira");
    if (!formas.length) formas.push({ id: "pix", rotulo: "Pix", tipo: "qr" });
    return formas;
  }

  enfileirar(tipo, id, payload) {
    const corpo = { ...payload, tipo, id };
    this.db
      .prepare(
        "INSERT OR IGNORE INTO _EVENTOS (ID, TIPO, CRIADO, PAYLOAD, ESTADO, MENSAGEM) VALUES (?,?,?,?,'PENDENTE','')"
      )
      .run(id, tipo, agoraSql(), JSON.stringify(corpo));
  }

  eventosPendentes(limite) {
    return this.db
      .prepare("SELECT SEQ, ID, TIPO, PAYLOAD FROM _EVENTOS WHERE ESTADO = 'PENDENTE' ORDER BY SEQ LIMIT ?")
      .all(limite)
      .map((r) => ({ seq: r.SEQ, id: r.ID, tipo: r.TIPO, payload: JSON.parse(r.PAYLOAD || "{}") }));
  }

  marcarEvento(seq, estado, mensagem, resposta) {
    this.db
      .prepare("UPDATE _EVENTOS SET ESTADO=?, MENSAGEM=?, RESPOSTA=?, TENTATIVAS=TENTATIVAS+1 WHERE SEQ=?")
      .run(estado, mensagem, JSON.stringify(resposta || {}), seq);
  }

  qtdePendentes() {
    return this.db.prepare("SELECT COUNT(*) AS n FROM _EVENTOS WHERE ESTADO <> 'OK'").get().n;
  }

  inserirLinha(tabela, nomes, linha) {
    const vals = Array.isArray(linha) ? linha : nomes.map((n) => (linha && linha[n] != null ? linha[n] : null));
    const cols = nomes.map((n) => `"${n}"`).join(",");
    const qs = nomes.map(() => "?").join(",");
    const params = vals.map((v) => {
      if (v == null) return null;
      if (typeof v === "boolean") return v ? "S" : "N";
      if (typeof v === "object") return JSON.stringify(v);
      return v;
    });
    this.db.prepare(`INSERT OR REPLACE INTO "${tabela}" (${cols}) VALUES (${qs})`).run(...params);
  }

  linhasSql(tabela, sql) {
    if (!this.existeTabela(tabela)) return [];
    try {
      return this.db.prepare(sql).all().map((row) => {
        const o = {};
        for (const [k, v] of Object.entries(row)) o[String(k).toUpperCase()] = v;
        return o;
      });
    } catch (_) {
      return this.linhasSql(tabela, `SELECT * FROM "${tabela}"`);
    }
  }
}

module.exports = { Banco, agoraSql, hoje };
