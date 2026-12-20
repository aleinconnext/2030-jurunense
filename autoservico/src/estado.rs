use crate::api_loja::ApiLoja;
use crate::banco::Banco;
use crate::catalogo;
use crate::config::ConfigTotem;
use crate::erro::{ErroTotem, Resultado};
use crate::gaiola::{self, codigo_cupom};
use crate::nfce;
use crate::venda::{arred, cpf_valido, Compra, Item, Pagamento};
use base64::Engine;
use chrono::Local;
use qrcode::QrCode;
use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use std::sync::Arc;
use tokio::sync::Mutex;
use uuid::Uuid;

pub struct Totem {
    pub cfg: ConfigTotem,
    pub banco: Banco,
    pub api: Option<ApiLoja>,
    pub compra: Compra,
    pub pix_transacao: String,
    pub pix_forma: String,
    pub pix_demo: bool,
    pub ultima: Option<Value>,
    pub chamados: i64,
    pub servidor_ok: bool,
    pub carga_ok: bool,
    pub aviso_carga: String,
}

pub type Estado = Arc<Mutex<Totem>>;

impl Totem {
    pub fn novo(cfg: ConfigTotem) -> Resultado<Self> {
        let banco = Banco::abrir(&cfg.caminho_banco())?;
        if !cfg.modo_loja() {
            catalogo::garantir_demo(&banco, &cfg)?;
        }
        if let Some(tok) = banco.config("token")? {
            let mut api = ApiLoja::nova(&cfg.url_api);
            api.token = tok;
            return Ok(Self {
                cfg,
                banco,
                api: Some(api),
                compra: Compra::default(),
                pix_transacao: String::new(),
                pix_forma: "pix".into(),
                pix_demo: true,
                ultima: None,
                chamados: 0,
                servidor_ok: false,
                carga_ok: false,
                aviso_carga: String::new(),
            });
        }
        Ok(Self {
            cfg,
            banco,
            api: None,
            compra: Compra::default(),
            pix_transacao: String::new(),
            pix_forma: "pix".into(),
            pix_demo: true,
            ultima: None,
            chamados: 0,
            servidor_ok: false,
            carga_ok: false,
            aviso_carga: String::new(),
        })
    }

    pub fn json_estado(&self) -> Resultado<Value> {
        let formas = self.banco.formas_liberadas()?;
        Ok(json!({
            "modo": self.cfg.modo,
            "loja": { "nome": self.cfg.loja_nome, "filial": self.cfg.filial_nome, "filialCodigo": self.cfg.cod_filial },
            "caixa": { "numcx": self.cfg.num_cx, "serial": self.cfg.serial, "gaiola": self.cfg.gaiola },
            "servidorOk": self.servidor_ok,
            "cargaOk": self.carga_ok || !self.cfg.modo_loja(),
            "avisoCarga": self.aviso_carga,
            "pixHabilitado": formas.iter().any(|f| f["id"] == "pix" || f["id"] == "carteira"),
            "formas": formas,
            "ociosoSegundos": self.cfg.ocioso_segundos,
            "avisoSegundos": self.cfg.aviso_segundos,
            "pixTimeoutSegundos": self.cfg.pix_timeout_segundos,
            "compra": self.compra_json(),
            "chamados": self.chamados,
            "fila": self.banco.qtde_pendentes()?,
        }))
    }

    pub fn compra_json(&self) -> Value {
        json!({
            "aberta": self.compra.aberta,
            "itens": self.compra.itens.iter().map(|i| json!({
                "codigo": i.codigo, "descricao": i.descricao, "ean": i.ean,
                "qtd": i.qtd, "preco": i.preco, "total": i.total
            })).collect::<Vec<_>>(),
            "total": self.compra.total(),
            "pago": self.compra.pago(),
            "falta": self.compra.falta(),
            "cpf": self.compra.cpf,
            "qtd": self.compra.quantidade(),
        })
    }

    pub fn iniciar(&mut self) -> Resultado<Value> {
        if self.cfg.modo_loja() && !self.carga_ok {
            return Err(ErroTotem::regra(
                "O totem ainda não tem carga de dados. Faça a carga com o servidor da loja.",
            ));
        }
        self.compra = Compra {
            aberta: true,
            hora_inicio: Some(Local::now().format("%Y-%m-%dT%H:%M:%S").to_string()),
            ..Default::default()
        };
        self.pix_transacao.clear();
        Ok(self.compra_json())
    }

    pub fn adicionar(&mut self, codigo: &str, qtd: f64) -> Resultado<Value> {
        self.exigir_compra()?;
        if !self.compra.pagamentos.is_empty() {
            return Err(ErroTotem::conflito("A venda já tem pagamento. Não é possível incluir itens."));
        }
        if qtd <= 0.0 {
            return Err(ErroTotem::regra("Quantidade inválida."));
        }
        let p = self
            .banco
            .buscar_produto(codigo, &self.cfg)?
            .ok_or_else(|| ErroTotem::nao_encontrado("Não reconhecemos este produto. Passe o código de barras de novo ou chame o atendente."))?;
        if p.proibida_venda {
            return Err(ErroTotem::regra("Venda proibida para este produto."));
        }
        let grupo = p.grupo.to_lowercase();
        if grupo.contains("combust") || grupo.contains("lubrific") {
            return Err(ErroTotem::nao_encontrado(
                "Não reconhecemos este produto. Passe o código de barras de novo ou chame o atendente.",
            ));
        }
        if qtd.fract() != 0.0 && !p.aceita_fracao {
            return Err(ErroTotem::regra("Este produto não aceita venda fracionada."));
        }
        let ja: f64 = self
            .compra
            .itens
            .iter()
            .filter(|i| i.codigo == p.codprod)
            .map(|i| i.qtd)
            .sum();
        if p.saldo > 0.0 && ja + qtd > p.saldo {
            let falta = (p.saldo - ja).max(0.0);
            let un = if (falta - 1.0).abs() < f64::EPSILON { "unidade" } else { "unidades" };
            return Err(ErroTotem::regra(format!("Só temos {falta:.0} {un} deste produto.")));
        }
        if let Some(item) = self.compra.itens.iter_mut().find(|i| i.codigo == p.codprod) {
            item.qtd += qtd;
            item.total = arred(item.preco * item.qtd, 2);
        } else {
            self.compra.itens.push(Item {
                codigo: p.codprod,
                descricao: p.descricao.clone(),
                ean: p.codbarra.clone(),
                qtd,
                preco: p.preco,
                total: arred(p.preco * qtd, 2),
                produto: p.clone(),
            });
        }
        Ok(json!({ "compra": self.compra_json(), "ultimo": { "descricao": p.descricao, "preco": p.preco } }))
    }

    pub fn alterar_qtd(&mut self, codigo: i64, delta: f64) -> Resultado<Value> {
        self.exigir_compra()?;
        let idx = self
            .compra
            .itens
            .iter()
            .position(|i| i.codigo == codigo)
            .ok_or_else(|| ErroTotem::nao_encontrado("Item não encontrado."))?;
        let nova = self.compra.itens[idx].qtd + delta;
        if nova <= 0.0 {
            self.compra.itens.remove(idx);
        } else {
            let saldo = self.compra.itens[idx].produto.saldo;
            if saldo > 0.0 && nova > saldo {
                let un = if (saldo - 1.0).abs() < f64::EPSILON { "unidade" } else { "unidades" };
                return Err(ErroTotem::regra(format!("Só temos {saldo:.0} {un} deste produto.")));
            }
            self.compra.itens[idx].qtd = nova;
            let preco = self.compra.itens[idx].preco;
            self.compra.itens[idx].total = arred(preco * nova, 2);
        }
        Ok(self.compra_json())
    }

    pub fn remover(&mut self, codigo: i64) -> Resultado<Value> {
        self.exigir_compra()?;
        self.compra.itens.retain(|i| i.codigo != codigo);
        Ok(self.compra_json())
    }

    pub fn cancelar(&mut self) -> Resultado<Value> {
        if self.compra.pagamentos.iter().any(|p| p.forma != "dinheiro") {
            return Err(ErroTotem::conflito(
                "A venda tem pagamento eletrônico. Estorne o pagamento antes de cancelar.",
            ));
        }
        self.compra = Compra::default();
        self.pix_transacao.clear();
        Ok(self.compra_json())
    }

    pub fn cpf(&mut self, cpf: &str) -> Resultado<Value> {
        self.exigir_compra()?;
        let d: String = cpf.chars().filter(|c| c.is_ascii_digit()).collect();
        if d.is_empty() {
            self.compra.cpf = None;
        } else if cpf_valido(&d) {
            self.compra.cpf = Some(d);
        } else {
            return Err(ErroTotem::regra("CPF inválido."));
        }
        Ok(self.compra_json())
    }

    pub fn produto_qualquer(&self) -> Resultado<Value> {
        let p = self
            .banco
            .produto_aleatorio(&self.cfg)?
            .ok_or_else(|| ErroTotem::nao_encontrado("Não há produto no catálogo."))?;
        Ok(json!({ "ean": p.codbarra, "descricao": p.descricao, "preco": p.preco }))
    }

    pub async fn iniciar_pix(&mut self, forma: &str) -> Resultado<Value> {
        self.exigir_compra()?;
        if self.compra.itens.is_empty() {
            return Err(ErroTotem::conflito("A venda não tem itens."));
        }
        let falta = self.compra.falta();
        if falta <= 0.0 {
            return Err(ErroTotem::conflito("A venda já está paga."));
        }
        self.pix_forma = forma.to_string();
        if self.cfg.modo_loja() {
            let api = self.api.as_ref().ok_or_else(|| {
                ErroTotem::regra("Configure o servidor da loja para cobrar no Payment Hub.")
            })?;
            if !self.servidor_ok {
                return Err(ErroTotem::novo(503, "Filial não parametrizada para utilizar Hub de pagamentos. Configure na rotina 535."));
            }
            let carteira = self
                .banco
                .carteira_pix()?
                .map(|c| c.1)
                .unwrap_or_else(|| "pix".into());
            let r = api.criar_pix(falta, self.cfg.cod_func, &carteira).await?;
            self.pix_transacao = r["transacao"].as_str().unwrap_or("").to_string();
            self.pix_demo = false;
            let png = r["qrcodePngBase64"].as_str().unwrap_or("").to_string();
            return Ok(json!({
                "valor": falta,
                "transacao": self.pix_transacao,
                "qrcodePngBase64": png,
                "demo": false,
                "nomeCarteira": carteira,
            }));
        }
        self.pix_transacao = format!("DEMO-{}", Uuid::new_v4());
        self.pix_demo = true;
        let payload = format!("PIX-DEMO|{}|{:.2}|{}", self.cfg.serial, falta, self.pix_transacao);
        Ok(json!({
            "valor": falta,
            "transacao": self.pix_transacao,
            "qrcodePngBase64": qr_png_base64(&payload)?,
            "demo": true,
            "nomeCarteira": "pix",
        }))
    }

    pub async fn status_pix(&mut self) -> Resultado<Value> {
        self.exigir_compra()?;
        if self.pix_transacao.is_empty() {
            return Err(ErroTotem::conflito("Não há pagamento do Hub aguardando confirmação."));
        }
        if self.pix_demo {
            return Ok(json!({ "status": "aguardando", "transacao": self.pix_transacao, "demo": true }));
        }
        let api = self.api.as_ref().ok_or_else(|| ErroTotem::regra("Servidor da loja não configurado."))?;
        let st = api.status_pix(&self.pix_transacao).await?;
        if st["status"] == "aprovado" {
            self.aplicar_pix_aprovado(&st)?;
        } else if st["status"] == "cancelado" {
            self.pix_transacao.clear();
        }
        Ok(st)
    }

    pub fn confirmar_pix_demo(&mut self) -> Resultado<Value> {
        if !self.pix_demo {
            return Err(ErroTotem::regra("O Pix desta compra é do Payment Hub. Aguarde a confirmação."));
        }
        self.aplicar_pix_aprovado(&json!({
            "nsu": "DEMO",
            "processador": "DEMO",
            "transacao": self.pix_transacao,
        }))?;
        Ok(json!({ "status": "aprovado", "compra": self.compra_json() }))
    }

    fn aplicar_pix_aprovado(&mut self, st: &Value) -> Resultado<()> {
        let falta = self.compra.falta();
        let (codcob, descricao) = self
            .banco
            .carteira_pix()?
            .map(|(c, n)| (c, n))
            .unwrap_or_else(|| ("PIX".into(), "PIX".into()));
        let tx = self.pix_transacao.clone();
        self.compra.pagamentos.push(Pagamento {
            forma: self.pix_forma.clone(),
            codcob,
            descricao,
            valor: falta,
            parcelas: 1,
            autorizacao: st["nsu"].as_str().unwrap_or("").to_string(),
            nsu: st["nsu"].as_str().unwrap_or("").to_string(),
            transacao: tx,
            processador: st["processador"].as_str().unwrap_or("").to_string(),
        });
        self.pix_transacao.clear();
        Ok(())
    }

    pub fn pagar_cartao(&mut self, forma: &str, parcelas: i64, aprovado: bool, motivo: &str) -> Resultado<Value> {
        self.exigir_compra()?;
        if !aprovado {
            return Err(ErroTotem::regra(if motivo.is_empty() {
                "O pagamento não foi concluído."
            } else {
                motivo
            }));
        }
        let falta = self.compra.falta();
        self.compra.pagamentos.push(Pagamento {
            forma: forma.to_string(),
            codcob: "CAR".into(),
            descricao: if forma == "debito" { "DEBITO".into() } else { "CREDITO".into() },
            valor: falta,
            parcelas: parcelas.max(1),
            autorizacao: format!("AUT{}", Local::now().format("%H%M%S")),
            nsu: format!("NSU{}", Local::now().format("%H%M%S")),
            transacao: String::new(),
            processador: "TOTEM".into(),
        });
        Ok(self.compra_json())
    }

    pub async fn finalizar(&mut self) -> Resultado<Value> {
        self.exigir_compra()?;
        if self.compra.itens.is_empty() {
            return Err(ErroTotem::conflito("A venda não tem itens."));
        }
        if self.compra.falta() > 0.0 {
            return Err(ErroTotem::conflito(format!(
                "Falta pagar {:.2}.",
                self.compra.falta()
            )));
        }
        let numero = self.banco.prox_num_nota()?;
        let agora = Local::now();
        let token = Uuid::new_v4().simple().to_string()[..8].to_uppercase();
        let cupom = codigo_cupom(&self.cfg.cod_filial, numero, &token);
        let chave = nfce::montar_chave(
            15,
            &agora.format("%y%m").to_string(),
            "00000000000000",
            self.cfg.num_cx_fiscal,
            numero,
            "9",
            (numero % 99_999_998) + 1,
        );
        let digest = hex::encode(Sha256::digest(cupom.as_bytes()));
        let qr_nfce = nfce::url_qr(
            "https://www.sefa.pa.gov.br/nfce/consulta",
            &chave,
            "2",
            "1",
            "DEMO",
            &agora.format("%d").to_string(),
            self.compra.total(),
            &digest,
            15,
        );

        let tx = self.banco.conn.unchecked_transaction()?;
        tx.execute(
            "INSERT INTO NFSAID (NUMNOTA, SERIE, CODFILIAL, NUMCX, DTSAIDA, CODCLI, CODVEND, CODFUNC, CODCOB, VLTOTAL, CHAVENFCE, QRCODENFCE, SITUACAONFCE, TIPOEMISSAO)
             VALUES (?1, ?2, ?3, ?4, ?5, 1, 1, ?6, ?7, ?8, ?9, ?10, 'CONT', '9')",
            rusqlite::params![
                numero,
                self.cfg.num_cx_fiscal.to_string(),
                self.cfg.cod_filial,
                self.cfg.num_cx,
                agora.format("%Y-%m-%d").to_string(),
                self.cfg.cod_func,
                self.compra.pagamentos.first().map(|p| p.codcob.as_str()).unwrap_or("PIX"),
                self.compra.total(),
                chave,
                qr_nfce,
            ],
        )?;
        for (i, item) in self.compra.itens.iter().enumerate() {
            tx.execute(
                "INSERT INTO SAIDAI (NUMNOTA, SEQ, CODPROD, QT, PVENDA, VLTOTAL) VALUES (?1,?2,?3,?4,?5,?6)",
                rusqlite::params![numero, (i + 1) as i64, item.codigo, item.qtd, item.preco, item.total],
            )?;
            tx.execute(
                "UPDATE ESTOQUE SET QTESTGER = QTESTGER - ?1 WHERE CODPROD = ?2 AND CODFILIAL = ?3",
                rusqlite::params![item.qtd, item.codigo, self.cfg.cod_filial],
            )?;
        }
        for pg in &self.compra.pagamentos {
            tx.execute(
                "INSERT INTO CRECEBER (NUMNOTA, CODCOB, VALOR, NSUTEF, NUMTRANSPAGDIGITAL, NSUPAGDIGITAL) VALUES (?1,?2,?3,?4,?5,?6)",
                rusqlite::params![numero, pg.codcob, pg.valor, pg.nsu, pg.transacao, pg.nsu],
            )?;
        }
        tx.execute(
            "INSERT INTO CUPOM_GAIOLA (CODIGO, NUMNOTA, GAIOLA, TOKEN, USADO, CRIADO) VALUES (?1,?2,?3,?4,'N',?5)",
            rusqlite::params![cupom, numero, self.cfg.gaiola, token, agora.format("%Y-%m-%d %H:%M:%S").to_string()],
        )?;
        tx.commit()?;
        self.banco
            .definir_parametro("PROXNUMAUX", &(numero + 1).to_string())?;

        let payload = self.payload_venda(numero, &chave, &qr_nfce)?;
        let id = format!(
            "venda-{}-{}-{}",
            self.cfg.cod_filial, self.cfg.num_cx_fiscal, numero
        );
        self.banco.enfileirar("venda", &id, &payload)?;

        let compra = json!({
            "numero": numero,
            "cupomCodigo": cupom,
            "gaiola": self.cfg.gaiola,
            "total": self.compra.total(),
            "itens": self.compra.itens,
            "pagamentos": self.compra.pagamentos,
            "chave": chave,
            "qrcodePngBase64": qr_png_base64(&cupom)?,
            "qrNfce": qr_nfce,
            "loja": self.cfg.loja_nome,
            "filial": self.cfg.filial_nome,
            "quando": agora.format("%d/%m/%Y %H:%M").to_string(),
        });
        self.ultima = Some(compra.clone());
        self.compra = Compra::default();
        self.pix_transacao.clear();
        Ok(compra)
    }

    fn payload_venda(&self, numero: i64, chave: &str, qr: &str) -> Resultado<Value> {
        let ultima = &self.compra;
        let itens: Vec<Value> = ultima
            .itens
            .iter()
            .map(|i| json!({ "codprod": i.codigo, "codbarra": i.ean, "qtde": i.qtd, "preco": i.preco, "total": i.total }))
            .collect();
        let pags: Vec<Value> = ultima
            .pagamentos
            .iter()
            .map(|p| {
                let mut o = json!({
                    "forma": p.forma, "codcob": p.codcob, "valor": p.valor,
                    "valorEntregue": p.valor, "troco": 0,
                    "tef": { "nsu": p.nsu, "autorizacao": p.autorizacao, "parcelas": p.parcelas }
                });
                if p.forma == "pix" || p.forma == "carteira" {
                    o["pix"] = json!({ "nsu": p.nsu, "transacao": p.transacao, "processador": p.processador });
                }
                o
            })
            .collect();
        Ok(json!({
            "numNota": numero,
            "dataHora": Local::now().format("%Y-%m-%dT%H:%M:%S").to_string(),
            "horaInicio": ultima.hora_inicio,
            "codCli": 1, "codVend": 1, "codSup": 1, "codPlPag": 1,
            "codCob": ultima.pagamentos.first().map(|p| p.codcob.clone()).unwrap_or_else(|| "PIX".into()),
            "numRegiao": self.cfg.num_regiao,
            "desconto": 0, "codFuncLibDesc": 0, "codFunc": self.cfg.cod_func,
            "consumidor": ultima.cpf.as_ref().map(|c| json!({"cpf": c, "nome": "CONSUMIDOR FINAL"})),
            "itens": itens,
            "pagamentos": pags,
            "nfce": { "chave": chave, "xml": "", "qrCode": qr, "tpEmis": "9", "autorizada": false, "protocolo": "", "chaveNormal": "" },
            "cadastros": self.cadastros_da_venda()?,
            "parametro": self.banco.valores_do_pos()?,
        }))
    }

    fn cadastros_da_venda(&self) -> Resultado<Value> {
        let mut cad = json!({});
        for t in ["PRODUTO", "EMBALAGEM", "ESTOQUE", "TABPR", "TRIBUTACAO", "COBRANCA", "CLIENTE", "PLANOPAGTO"] {
            cad[t] = self.linhas_tabela(t)?;
        }
        Ok(cad)
    }

    fn linhas_tabela(&self, tabela: &str) -> Resultado<Value> {
        if !self.banco.existe_tabela(tabela)? {
            return Ok(json!([]));
        }
        let mut stmt = self.banco.conn.prepare(&format!("SELECT * FROM \"{tabela}\""))?;
        let cols: Vec<String> = stmt.column_names().iter().map(|s| s.to_uppercase()).collect();
        let mut linhas = Vec::new();
        let mut rows = stmt.query([])?;
        while let Some(r) = rows.next()? {
            let mut o = json!({});
            for (i, c) in cols.iter().enumerate() {
                let v: rusqlite::types::Value = r.get(i)?;
                o[c] = match v {
                    rusqlite::types::Value::Null => Value::Null,
                    rusqlite::types::Value::Integer(n) => json!(n),
                    rusqlite::types::Value::Real(f) => json!(f),
                    rusqlite::types::Value::Text(s) => json!(s),
                    rusqlite::types::Value::Blob(_) => Value::Null,
                };
            }
            linhas.push(o);
        }
        Ok(json!(linhas))
    }

    pub fn ler_gaiola(&mut self, codigo: &str, gaiola: i64) -> Resultado<Value> {
        let (filial, numero, token) = gaiola::parse_cupom(codigo)?;
        if filial != self.cfg.cod_filial && filial != format!("{:0>2}", self.cfg.cod_filial) {
            return Err(ErroTotem::regra("Cupom de outra filial."));
        }
        let row: Option<(i64, String, String)> = self
            .banco
            .conn
            .query_row(
                "SELECT GAIOLA, TOKEN, USADO FROM CUPOM_GAIOLA WHERE NUMNOTA = ?1",
                [numero],
                |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?)),
            )
            .ok();
        let Some((g, tok, usado)) = row else {
            return Err(ErroTotem::nao_encontrado("Cupom não encontrado."));
        };
        if tok.to_uppercase() != token {
            return Err(ErroTotem::regra("Cupom inválido."));
        }
        if usado == "S" {
            return Err(ErroTotem::conflito("Este cupom já foi usado. O cupom vale uma vez."));
        }
        if g != gaiola {
            return Err(ErroTotem::regra(format!("Retire na GAIOLA {:02}.", g)));
        }
        self.banco.conn.execute(
            "UPDATE CUPOM_GAIOLA SET USADO = 'S' WHERE NUMNOTA = ?1",
            [numero],
        )?;
        Ok(json!({ "ok": true, "gaiola": g, "mensagem": "Cupom válido: gaiola abre." }))
    }

    pub async fn preparar_loja(&mut self) -> Resultado<Value> {
        if !self.cfg.modo_loja() {
            self.carga_ok = true;
            return Ok(json!({ "modo": "demo" }));
        }
        let mut api = ApiLoja::nova(&self.cfg.url_api);
        match api.status().await {
            Ok(_) => self.servidor_ok = true,
            Err(e) => {
                self.servidor_ok = false;
                self.aviso_carga = e.mensagem.clone();
                return Err(e);
            }
        }
        let corpo = if !self.cfg.conexao.is_empty() {
            json!({ "serial": self.cfg.serial, "conexao": self.cfg.conexao, "chave": self.cfg.chave_registro })
        } else {
            json!({
                "serial": self.cfg.serial,
                "chave": self.cfg.chave_registro,
                "numcx": self.cfg.num_cx,
                "numcxfiscal": self.cfg.num_cx_fiscal,
                "codfilial": self.cfg.cod_filial,
            })
        };
        let reg = api.registrar(corpo).await?;
        self.banco.salvar_config("token", &api.token)?;
        if let Some(cx) = reg.get("caixa") {
            if let Some(n) = cx.get("numcx").and_then(|v| v.as_i64()) {
                self.cfg.num_cx = n;
            }
            if let Some(n) = cx.get("numcxfiscal").and_then(|v| v.as_i64()) {
                self.cfg.num_cx_fiscal = n;
            }
            if let Some(f) = cx.get("codfilial").and_then(|v| v.as_str()) {
                self.cfg.cod_filial = f.to_string();
            }
        }
        self.api = Some(api);
        self.executar_carga(false).await
    }

    pub async fn executar_carga(&mut self, completa: bool) -> Resultado<Value> {
        let api = self
            .api
            .clone()
            .ok_or_else(|| ErroTotem::regra("Registre o totem no servidor da loja antes da carga."))?;
        let parametro = self.banco.valores_do_pos()?;
        let plano = api.carga_plano(parametro.clone(), completa).await?;
        let etapas = plano["etapas"].as_array().cloned().unwrap_or_default();
        let mut linhas = json!({});
        for e in etapas {
            let tabela = e["tabela"].as_str().unwrap_or("").to_string();
            let id = e["id"].as_str().unwrap_or("").to_string();
            let substituir = e["modo"].as_str() == Some("substituir");
            let destino = if substituir { format!("{tabela}__NOVA") } else { tabela.clone() };
            if substituir {
                let _ = self.banco.conn.execute(&format!("DROP TABLE IF EXISTS \"{destino}\""), []);
            }
            let mut pagina = 0i64;
            let mut total = 0i64;
            loop {
                let r = api.carga_pagina(&id, pagina, self.banco.valores_do_pos()?).await?;
                let colunas = r["colunas"].as_array().cloned().unwrap_or_default();
                if pagina == 0 {
                    self.banco.garantir_colunas(&destino, &colunas)?;
                }
                let nomes: Vec<String> = colunas.iter().map(|c| c["nome"].as_str().unwrap_or("").to_string()).collect();
                if let Some(ls) = r["linhas"].as_array() {
                    for linha in ls {
                        self.inserir_linha(&destino, &nomes, linha)?;
                        total += 1;
                    }
                }
                if r["fim"].as_bool().unwrap_or(true) || r["linhas"].as_array().map(|a| a.is_empty()).unwrap_or(true) {
                    break;
                }
                pagina += 1;
            }
            if substituir {
                let _ = self.banco.conn.execute(&format!("DROP TABLE IF EXISTS \"{tabela}\""), []);
                self.banco
                    .conn
                    .execute(&format!("ALTER TABLE \"{destino}\" RENAME TO \"{tabela}\""), [])?;
            }
            linhas[tabela] = json!(total);
        }
        if let Some(flags) = plano.get("confirmar") {
            if flags.as_array().map(|a| !a.is_empty()).unwrap_or(false) {
                let conf = api.carga_confirmar(flags.clone(), self.banco.valores_do_pos()?).await?;
                for c in ["ULTIMAATUCLI", "ULTIMAATUPROD", "ULTIMAATUPRECO", "DATAHORAULTIMACARGA"] {
                    if let Some(v) = conf.get(c).and_then(|x| x.as_str()) {
                        let _ = self.banco.definir_parametro(c, v);
                    }
                }
            }
        }
        let ctx = api.contexto().await?;
        if let Some(par) = ctx.get("parametro").and_then(|v| v.as_object()) {
            for (k, v) in par {
                self.banco.garantir_coluna_parametro(k)?;
                let txt = match v {
                    Value::Null => continue,
                    Value::String(s) => s.clone(),
                    other => other.to_string(),
                };
                let _ = self.banco.definir_parametro(k, &txt);
            }
        }
        if let Some(n) = ctx.pointer("/caixa/numregiao").and_then(|v| v.as_i64()) {
            self.cfg.num_regiao = n;
        }
        if let Some(n) = ctx.pointer("/caixa/proxNumNotaSugerido").and_then(|v| v.as_i64()) {
            if n > self.banco.prox_num_nota()? {
                self.banco.definir_parametro("PROXNUMAUX", &n.to_string())?;
            }
        }
        if let Some(emp) = ctx.pointer("/emitente/nome").and_then(|v| v.as_str()) {
            self.cfg.loja_nome = emp.to_string();
        }
        // Certificado e senha não ficam no SQLite.
        let mut ctx_limpo = ctx.clone();
        if let Some(nf) = ctx_limpo.get_mut("nfce") {
            if let Some(o) = nf.as_object_mut() {
                o.remove("pfxBase64");
                o.remove("senhaPfx");
            }
        }
        self.banco.salvar_config("contexto", &ctx_limpo.to_string())?;
        self.carga_ok = self.banco.existe_tabela("PRODUTO")?
            && self
                .banco
                .conn
                .query_row("SELECT COUNT(*) FROM PRODUTO", [], |r| r.get::<_, i64>(0))
                .unwrap_or(0)
                > 0;
        self.servidor_ok = true;
        self.aviso_carga.clear();
        Ok(json!({ "linhas": linhas, "cargaOk": self.carga_ok, "pixHabilitado": ctx.pointer("/caixa/pixHabilitado") }))
    }

    fn inserir_linha(&self, tabela: &str, nomes: &[String], linha: &Value) -> Resultado<()> {
        let vals: Vec<Value> = if let Some(a) = linha.as_array() {
            a.clone()
        } else {
            nomes.iter().map(|n| linha.get(n).cloned().unwrap_or(Value::Null)).collect()
        };
        let cols = nomes.iter().map(|n| format!("\"{n}\"")).collect::<Vec<_>>().join(",");
        let qs = (0..nomes.len()).map(|_| "?").collect::<Vec<_>>().join(",");
        let sql = format!("INSERT OR REPLACE INTO \"{tabela}\" ({cols}) VALUES ({qs})");
        let mut stmt = self.banco.conn.prepare(&sql)?;
        for (i, v) in vals.iter().enumerate() {
            match v {
                Value::Null => stmt.raw_bind_parameter(i + 1, rusqlite::types::Null)?,
                Value::Number(n) if n.is_i64() => stmt.raw_bind_parameter(i + 1, n.as_i64().unwrap())?,
                Value::Number(n) => stmt.raw_bind_parameter(i + 1, n.as_f64().unwrap_or(0.0))?,
                Value::Bool(b) => stmt.raw_bind_parameter(i + 1, if *b { "S" } else { "N" })?,
                other => stmt.raw_bind_parameter(i + 1, other.as_str().unwrap_or(&other.to_string()).to_string())?,
            }
        }
        stmt.raw_execute()?;
        Ok(())
    }

    pub async fn sincronizar(&mut self) -> Resultado<Value> {
        let Some(api) = self.api.clone() else {
            return Ok(json!({ "enviados": 0, "pendentes": self.banco.qtde_pendentes()?, "mensagem": "Sem servidor." }));
        };
        let mut enviados = 0;
        loop {
            let lote = self.banco.eventos_pendentes(20)?;
            if lote.is_empty() {
                break;
            }
            let eventos: Vec<Value> = lote.iter().map(|e| e.3.clone()).collect();
            let r = api.sync_eventos(json!(eventos)).await?;
            let res = r["resultados"].as_array().cloned().unwrap_or_default();
            let mut parou = false;
            for (i, x) in res.iter().enumerate() {
                let Some(ev) = lote.get(i) else { break };
                if x["ok"].as_bool().unwrap_or(false) {
                    self.banco.marcar_evento(ev.0, "OK", x["mensagem"].as_str().unwrap_or(""), x)?;
                    enviados += 1;
                } else {
                    let estado = if x["tentarDepois"].as_bool().unwrap_or(false) { "PENDENTE" } else { "ERRO" };
                    self.banco.marcar_evento(ev.0, estado, x["mensagem"].as_str().unwrap_or(""), x)?;
                    parou = true;
                    break;
                }
            }
            if parou || res.len() < lote.len() {
                break;
            }
        }
        Ok(json!({ "enviados": enviados, "pendentes": self.banco.qtde_pendentes()? }))
    }

    fn exigir_compra(&self) -> Resultado<()> {
        if !self.compra.aberta {
            Err(ErroTotem::conflito("Não há venda em andamento. Abra uma venda primeiro."))
        } else {
            Ok(())
        }
    }
}

pub fn qr_png_base64(texto: &str) -> Resultado<String> {
    let code = QrCode::new(texto.as_bytes()).map_err(|e| ErroTotem::novo(500, e.to_string()))?;
    let img = code.render::<image::Luma<u8>>().min_dimensions(280, 280).build();
    let mut buf = Vec::new();
    img.write_to(&mut std::io::Cursor::new(&mut buf), image::ImageFormat::Png)
        .map_err(|e| ErroTotem::novo(500, e.to_string()))?;
    Ok(base64::engine::general_purpose::STANDARD.encode(buf))
}
