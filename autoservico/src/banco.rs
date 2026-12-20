use crate::config::ConfigTotem;
use crate::erro::{ErroTotem, Resultado};
use crate::venda::Produto;
use rusqlite::{params, Connection, OptionalExtension};
use serde_json::{json, Value};
use std::fs;
use std::path::Path;

pub struct Banco {
    pub conn: Connection,
}

impl Banco {
    pub fn abrir(caminho: &Path) -> Resultado<Self> {
        if let Some(pai) = caminho.parent() {
            fs::create_dir_all(pai).map_err(|e| ErroTotem::novo(500, e.to_string()))?;
        }
        let conn = Connection::open(caminho)?;
        conn.execute_batch("PRAGMA foreign_keys = ON; PRAGMA journal_mode = WAL;")?;
        let b = Self { conn };
        b.criar()?;
        Ok(b)
    }

    fn criar(&self) -> Resultado<()> {
        self.conn.execute_batch(
            r#"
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
            "#,
        )?;
        let n: i64 = self.conn.query_row("SELECT COUNT(*) FROM PARAMETRO", [], |r| r.get(0))?;
        if n == 0 {
            self.conn.execute("INSERT INTO PARAMETRO (PROXNUMAUX, PROXNUMCOO) VALUES (1, 1)", [])?;
        }
        Ok(())
    }

    pub fn config(&self, chave: &str) -> Resultado<Option<String>> {
        Ok(self
            .conn
            .query_row("SELECT VALOR FROM _CONFIG WHERE CHAVE = ?1", [chave], |r| r.get(0))
            .optional()?)
    }

    pub fn salvar_config(&self, chave: &str, valor: &str) -> Resultado<()> {
        self.conn.execute(
            "INSERT INTO _CONFIG (CHAVE, VALOR) VALUES (?1, ?2) ON CONFLICT(CHAVE) DO UPDATE SET VALOR = excluded.VALOR",
            params![chave, valor],
        )?;
        Ok(())
    }

    pub fn parametro(&self, coluna: &str) -> Resultado<Option<String>> {
        let sql = format!("SELECT \"{coluna}\" FROM PARAMETRO");
        let v: Option<rusqlite::types::Value> = self.conn.query_row(&sql, [], |r| r.get(0)).optional()?;
        Ok(v.and_then(|x| match x {
            rusqlite::types::Value::Null => None,
            rusqlite::types::Value::Integer(i) => Some(i.to_string()),
            rusqlite::types::Value::Real(f) => Some(f.to_string()),
            rusqlite::types::Value::Text(s) => Some(s),
            rusqlite::types::Value::Blob(_) => None,
        }))
    }

    pub fn definir_parametro(&self, coluna: &str, valor: &str) -> Resultado<()> {
        let sql = format!("UPDATE PARAMETRO SET \"{coluna}\" = ?1");
        self.conn.execute(&sql, [valor])?;
        Ok(())
    }

    pub fn valores_do_pos(&self) -> Resultado<Value> {
        let mut o = json!({});
        for c in [
            "PROXNUMAUX",
            "PROXNUMCOO",
            "ULTIMAATUCLI",
            "ULTIMAATUPROD",
            "ULTIMAATUPRECO",
            "DATAHORAULTIMACARGA",
            "CODFUNC",
            "DTINICIO",
            "DTFIM",
        ] {
            o[c] = match self.parametro(c)? {
                Some(v) => json!(v),
                None => Value::Null,
            };
        }
        Ok(o)
    }

    pub fn prox_num_nota(&self) -> Resultado<i64> {
        Ok(self.parametro("PROXNUMAUX")?.and_then(|s| s.parse().ok()).unwrap_or(1).max(1))
    }

    pub fn garantir_coluna_parametro(&self, coluna: &str) -> Resultado<()> {
        let mut stmt = self.conn.prepare("PRAGMA table_info(PARAMETRO)")?;
        let nomes: Vec<String> = stmt
            .query_map([], |r| r.get::<_, String>(1))?
            .filter_map(|x| x.ok())
            .map(|s| s.to_uppercase())
            .collect();
        if !nomes.iter().any(|n| n == &coluna.to_uppercase()) {
            self.conn
                .execute(&format!("ALTER TABLE PARAMETRO ADD COLUMN \"{coluna}\" TEXT"), [])?;
        }
        Ok(())
    }

    pub fn tem_coluna(&self, tabela: &str, coluna: &str) -> Resultado<bool> {
        if !self.existe_tabela(tabela)? {
            return Ok(false);
        }
        let mut stmt = self.conn.prepare(&format!("PRAGMA table_info(\"{tabela}\")"))?;
        let nomes: Vec<String> = stmt
            .query_map([], |r| r.get::<_, String>(1))?
            .filter_map(|x| x.ok())
            .map(|s| s.to_uppercase())
            .collect();
        Ok(nomes.iter().any(|n| n == &coluna.to_uppercase()))
    }

    pub fn existe_tabela(&self, nome: &str) -> Resultado<bool> {
        let n: i64 = self.conn.query_row(
            "SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name=?1",
            [nome],
            |r| r.get(0),
        )?;
        Ok(n > 0)
    }

    pub fn garantir_colunas(&self, tabela: &str, colunas: &[Value]) -> Resultado<()> {
        if !self.existe_tabela(tabela)? {
            let defs: Vec<String> = colunas
                .iter()
                .map(|c| {
                    format!(
                        "\"{}\" {}",
                        c["nome"].as_str().unwrap_or("COL"),
                        c["tipo"].as_str().unwrap_or("TEXT")
                    )
                })
                .collect();
            self.conn
                .execute(&format!("CREATE TABLE IF NOT EXISTS \"{tabela}\" ({})", defs.join(", ")), [])?;
            return Ok(());
        }
        let mut stmt = self.conn.prepare(&format!("PRAGMA table_info(\"{tabela}\")"))?;
        let existentes: Vec<String> = stmt
            .query_map([], |r| r.get::<_, String>(1))?
            .filter_map(|x| x.ok())
            .map(|s| s.to_uppercase())
            .collect();
        for c in colunas {
            let nome = c["nome"].as_str().unwrap_or("").to_uppercase();
            if !nome.is_empty() && !existentes.iter().any(|e| e == &nome) {
                let tipo = c["tipo"].as_str().unwrap_or("TEXT");
                self.conn
                    .execute(&format!("ALTER TABLE \"{tabela}\" ADD COLUMN \"{nome}\" {tipo}"), [])?;
            }
        }
        Ok(())
    }

    pub fn buscar_produto(&self, codigo: &str, cfg: &ConfigTotem) -> Resultado<Option<Produto>> {
        let barra = codigo.trim();
        if barra.is_empty() {
            return Ok(None);
        }
        let grupo = if self.tem_coluna("PRODUTO", "GRUPO")? {
            "COALESCE(PRODUTO.GRUPO, '')"
        } else if self.tem_coluna("PRODUTO", "TIPOMERC")? {
            "COALESCE(PRODUTO.TIPOMERC, '')"
        } else {
            "''"
        };
        let dtexclusao = if self.tem_coluna("PRODUTO", "DTEXCLUSAO")? {
            "PRODUTO.DTEXCLUSAO IS NULL"
        } else {
            "1=1"
        };
        let sql = format!(
            "SELECT PRODUTO.CODPROD, PRODUTO.DESCRICAO, EMBALAGEM.CODBARRA, EMBALAGEM.UNIDADE, EMBALAGEM.PVENDA,
                    EMBALAGEM.POFERTA, EMBALAGEM.DTOFERTAINI, EMBALAGEM.DTOFERTAFIM, PRODUTO.ACEITAVENDAFRACAO,
                    PRODUTO.PROIBIDAVENDA, COALESCE(ESTOQUE.QTESTGER, 0), {grupo}
             FROM PRODUTO
             JOIN EMBALAGEM ON PRODUTO.CODPROD = EMBALAGEM.CODPROD
             LEFT JOIN ESTOQUE ON ESTOQUE.CODPROD = PRODUTO.CODPROD AND ESTOQUE.CODFILIAL = ?1
             WHERE {dtexclusao} AND COALESCE(EMBALAGEM.EXCLUIDO, 'N') <> 'S' "
        );
        // A carga do WinThor grava CODBARRA numérico (CODAUXILIAR); o POS compara como número.
        let barra_sql = format!(
            "{sql} AND (CAST(ROUND(EMBALAGEM.CODBARRA) AS INTEGER) = CAST(?2 AS INTEGER)
                      OR CAST(EMBALAGEM.CODBARRA AS TEXT) = ?2)
             ORDER BY EMBALAGEM.QTUNIT"
        );
        let mut p = self.consultar_produto(&barra_sql, cfg, barra)?;
        if p.is_none() && barra.len() <= 8 {
            p = self.consultar_produto(
                &format!("{sql} AND PRODUTO.CODPROD = ?2 ORDER BY EMBALAGEM.QTUNIT"),
                cfg,
                barra,
            )?;
        }
        if let Some(prod) = p.as_mut() {
            self.completar_tributacao(prod, cfg)?;
        }
        Ok(p)
    }

    fn completar_tributacao(&self, p: &mut Produto, cfg: &ConfigTotem) -> Resultado<()> {
        if self.tem_coluna("PRODUTO", "NBM")? {
            let _ = self.conn.query_row(
                "SELECT NBM, PERPIS, PERCOFINS FROM PRODUTO WHERE CODPROD=?1",
                [p.codprod],
                |r| {
                    p.ncm = texto_coluna(r, 0);
                    p.per_pis = numero_coluna(r, 1);
                    p.per_cofins = numero_coluna(r, 2);
                    Ok(())
                },
            );
        }
        if self.existe_tabela("TABPR")? && self.existe_tabela("TRIBUTACAO")? {
            let _ = self.conn.query_row(
                "SELECT TRIBUTACAO.SITTRIBUT, TRIBUTACAO.ALIQICMS, TRIBUTACAO.CODFISCALEST, TRIBUTACAO.PERCTRIBUTOS
                 FROM TABPR JOIN TRIBUTACAO ON TABPR.CODST = TRIBUTACAO.CODTRIBUT
                 WHERE TABPR.CODPROD=?1 AND TABPR.NUMREGIAO=?2",
                params![p.codprod, cfg.num_regiao],
                |r| {
                    let sit = texto_coluna(r, 0);
                    p.sit_tribut = if sit.is_empty() { "00".into() } else { sit };
                    p.per_icm = numero_coluna(r, 1);
                    let cfop = numero_coluna(r, 2) as i64;
                    p.cod_fiscal = if cfop <= 0 { 5102 } else { cfop };
                    p.perc_tributos = numero_coluna(r, 3);
                    Ok(())
                },
            );
        }
        Ok(())
    }

    fn consultar_produto(&self, sql: &str, cfg: &ConfigTotem, codigo: &str) -> Resultado<Option<Produto>> {
        let hoje = chrono::Local::now().format("%Y-%m-%d").to_string();
        let row = self
            .conn
            .query_row(sql, params![cfg.cod_filial, codigo], |r| {
                let p_tabela: f64 = r.get::<_, Option<f64>>(4)?.unwrap_or(0.0);
                let p_oferta: f64 = r.get::<_, Option<f64>>(5)?.unwrap_or(0.0);
                let ini: String = texto_coluna(r, 6);
                let fim: String = texto_coluna(r, 7);
                let oferta = p_oferta > 0.0 && ini.len() >= 10 && fim.len() >= 10 && &ini[..10] <= hoje.as_str() && &fim[..10] >= hoje.as_str();
                Ok(Produto {
                    codprod: r.get(0)?,
                    descricao: texto_coluna(r, 1),
                    codbarra: barra_texto(r, 2),
                    unidade: {
                        let u = texto_coluna(r, 3);
                        if u.is_empty() { "UN".into() } else { u }
                    },
                    preco: if oferta { p_oferta } else { p_tabela },
                    em_oferta: oferta,
                    aceita_fracao: texto_coluna(r, 8).eq_ignore_ascii_case("S"),
                    proibida_venda: texto_coluna(r, 9).eq_ignore_ascii_case("S"),
                    saldo: r.get::<_, Option<f64>>(10)?.unwrap_or(0.0),
                    grupo: texto_coluna(r, 11),
                    ncm: String::new(),
                    per_pis: 0.0,
                    per_cofins: 0.0,
                    per_icm: 0.0,
                    sit_tribut: "00".into(),
                    cod_fiscal: 5102,
                    perc_tributos: 0.0,
                })
            })
            .optional()?;
        Ok(row)
    }

    pub fn produto_aleatorio(&self, cfg: &ConfigTotem) -> Resultado<Option<Produto>> {
        let barra: Option<String> = self
            .conn
            .query_row(
                "SELECT EMBALAGEM.CODBARRA FROM EMBALAGEM
                 JOIN PRODUTO ON PRODUTO.CODPROD = EMBALAGEM.CODPROD
                 WHERE COALESCE(EMBALAGEM.EXCLUIDO,'N') <> 'S'
                 ORDER BY RANDOM() LIMIT 1",
                [],
                |r| Ok(barra_texto(r, 0)),
            )
            .optional()?;
        match barra {
            Some(b) if !b.is_empty() => self.buscar_produto(&b, cfg),
            _ => Ok(None),
        }
    }

    pub fn cobranca(&self, codcob: &str) -> Resultado<Option<(String, String, String)>> {
        Ok(self
            .conn
            .query_row(
                "SELECT CODCOB, DESCRICAO, COALESCE(CODCOBSEFAZ,'') FROM COBRANCA WHERE CODCOB = ?1",
                [codcob],
                |r| Ok((r.get(0)?, r.get::<_, Option<String>>(1)?.unwrap_or_default(), r.get(2)?)),
            )
            .optional()?)
    }

    pub fn carteira_pix(&self) -> Resultado<Option<(String, String)>> {
        Ok(self
            .conn
            .query_row(
                "SELECT CODCOB, COALESCE(NOMECARTEIRADIGITAL, 'pix') FROM COBRANCA
                 WHERE UPPER(COALESCE(CARTEIRADIGITAL,'N')) = 'S'
                   AND (UPPER(CODCOB) = 'PIX' OR UPPER(COALESCE(NOMECARTEIRADIGITAL,'')) = 'PIX')
                 LIMIT 1",
                [],
                |r| Ok((r.get(0)?, r.get(1)?)),
            )
            .optional()?)
    }

    pub fn formas_liberadas(&self) -> Resultado<Vec<Value>> {
        let mut formas = vec![
            json!({"id":"pix","rotulo":"Pix","tipo":"qr"}),
            json!({"id":"debito","rotulo":"Cartão de débito","tipo":"cartao"}),
            json!({"id":"credito","rotulo":"Crédito parcelado","tipo":"cartao"}),
            json!({"id":"carteira","rotulo":"Carteira digital","tipo":"qr"}),
        ];
        let n: i64 = self.conn.query_row("SELECT COUNT(*) FROM COBRANCA", [], |r| r.get(0))?;
        if n == 0 {
            return Ok(formas);
        }
        // Com carga, só mostra o que o caixa tem. Pix e carteira exigem CARTEIRADIGITAL.
        formas.retain(|f| {
            let id = f["id"].as_str().unwrap_or("");
            match id {
                "pix" | "carteira" => self.carteira_pix().ok().flatten().is_some() || id == "carteira" && self.tem_carteira(),
                "debito" | "credito" => self.cobranca("CAR").ok().flatten().is_some() || self.cobranca("D").ok().flatten().is_some() || n > 0,
                _ => true,
            }
        });
        if formas.is_empty() {
            formas.push(json!({"id":"pix","rotulo":"Pix","tipo":"qr"}));
        }
        Ok(formas)
    }

    fn tem_carteira(&self) -> bool {
        self.conn
            .query_row(
                "SELECT COUNT(*) FROM COBRANCA WHERE UPPER(COALESCE(CARTEIRADIGITAL,'N'))='S'",
                [],
                |r| r.get::<_, i64>(0),
            )
            .unwrap_or(0)
            > 0
    }

    pub fn enfileirar(&self, tipo: &str, id: &str, payload: &Value) -> Resultado<()> {
        let agora = chrono::Local::now().format("%Y-%m-%d %H:%M:%S").to_string();
        let mut corpo = payload.clone();
        if let Some(o) = corpo.as_object_mut() {
            o.insert("tipo".into(), json!(tipo));
            o.insert("id".into(), json!(id));
        }
        self.conn.execute(
            "INSERT OR IGNORE INTO _EVENTOS (ID, TIPO, CRIADO, PAYLOAD, ESTADO, MENSAGEM) VALUES (?1,?2,?3,?4,'PENDENTE','')",
            params![id, tipo, agora, corpo.to_string()],
        )?;
        Ok(())
    }

    pub fn eventos_pendentes(&self, limite: i64) -> Resultado<Vec<(i64, String, String, Value)>> {
        let mut stmt = self.conn.prepare(
            "SELECT SEQ, ID, TIPO, PAYLOAD FROM _EVENTOS WHERE ESTADO <> 'OK' ORDER BY SEQ LIMIT ?1",
        )?;
        let rows = stmt.query_map([limite], |r| {
            let payload: String = r.get(3)?;
            Ok((
                r.get::<_, i64>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, String>(2)?,
                serde_json::from_str(&payload).unwrap_or(json!({})),
            ))
        })?;
        Ok(rows.filter_map(|x| x.ok()).collect())
    }

    pub fn marcar_evento(&self, seq: i64, estado: &str, mensagem: &str, resposta: &Value) -> Resultado<()> {
        self.conn.execute(
            "UPDATE _EVENTOS SET ESTADO=?1, MENSAGEM=?2, RESPOSTA=?3, TENTATIVAS=TENTATIVAS+1 WHERE SEQ=?4",
            params![estado, mensagem, resposta.to_string(), seq],
        )?;
        Ok(())
    }

    pub fn qtde_pendentes(&self) -> Resultado<i64> {
        Ok(self
            .conn
            .query_row("SELECT COUNT(*) FROM _EVENTOS WHERE ESTADO <> 'OK'", [], |r| r.get(0))?)
    }
}

fn numero_coluna(r: &rusqlite::Row<'_>, i: usize) -> f64 {
    match r.get_ref(i) {
        Ok(rusqlite::types::ValueRef::Integer(n)) => n as f64,
        Ok(rusqlite::types::ValueRef::Real(f)) => f,
        Ok(rusqlite::types::ValueRef::Text(t)) => String::from_utf8_lossy(t).parse().unwrap_or(0.0),
        _ => 0.0,
    }
}

fn texto_coluna(r: &rusqlite::Row<'_>, i: usize) -> String {
    match r.get_ref(i) {
        Ok(rusqlite::types::ValueRef::Text(t)) => String::from_utf8_lossy(t).into_owned(),
        Ok(rusqlite::types::ValueRef::Integer(n)) => n.to_string(),
        Ok(rusqlite::types::ValueRef::Real(f)) => format!("{f}"),
        _ => String::new(),
    }
}

fn barra_texto(r: &rusqlite::Row<'_>, i: usize) -> String {
    match r.get_ref(i) {
        Ok(rusqlite::types::ValueRef::Text(t)) => String::from_utf8_lossy(t).into_owned(),
        Ok(rusqlite::types::ValueRef::Integer(n)) => n.to_string(),
        Ok(rusqlite::types::ValueRef::Real(f)) => format!("{:.0}", f),
        _ => String::new(),
    }
}
