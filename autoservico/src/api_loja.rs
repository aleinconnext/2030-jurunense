use crate::erro::{ErroTotem, Resultado};
use reqwest::Client;
use serde_json::{json, Value};
use std::time::Duration;

/// Cliente da API Delphi do SmartPOS. O totem é mais um caixa: registra, carrega, cobra no Hub e sincroniza.
#[derive(Clone)]
pub struct ApiLoja {
    pub base: String,
    pub token: String,
    http: Client,
    http_lento: Client,
}

impl ApiLoja {
    pub fn nova(base: &str) -> Self {
        Self {
            base: base.trim_end_matches('/').to_string(),
            token: String::new(),
            http: Client::builder().timeout(Duration::from_secs(20)).build().unwrap(),
            http_lento: Client::builder().timeout(Duration::from_secs(1800)).build().unwrap(),
        }
    }

    pub async fn status(&self) -> Resultado<Value> {
        self.chamar("GET", "/status", None, false).await
    }

    pub async fn registrar(&mut self, corpo: Value) -> Resultado<Value> {
        let r = self.chamar("POST", "/dispositivo/registro", Some(corpo), false).await?;
        if let Some(t) = r.get("token").and_then(|v| v.as_str()) {
            self.token = t.to_string();
        }
        Ok(r)
    }

    pub async fn contexto(&self) -> Resultado<Value> {
        self.chamar("GET", "/contexto", None, false).await
    }

    pub async fn carga_plano(&self, parametro: Value, completa: bool) -> Resultado<Value> {
        self.chamar(
            "POST",
            "/carga/plano",
            Some(json!({ "parametro": parametro, "completa": completa })),
            true,
        )
        .await
    }

    pub async fn carga_pagina(&self, etapa: &str, pagina: i64, parametro: Value) -> Resultado<Value> {
        self.chamar(
            "POST",
            "/carga/pagina",
            Some(json!({ "etapa": etapa, "pagina": pagina, "tamanho": 3000, "parametro": parametro })),
            true,
        )
        .await
    }

    pub async fn carga_confirmar(&self, flags: Value, parametro: Value) -> Resultado<Value> {
        self.chamar(
            "POST",
            "/carga/confirmar",
            Some(json!({ "flags": flags, "parametro": parametro })),
            true,
        )
        .await
    }

    /// Cria a cobrança no Payment Hub (rotina 535), via a API da loja.
    pub async fn criar_pix(&self, valor: f64, cod_func: i64, nome_carteira: &str) -> Resultado<Value> {
        self.chamar(
            "POST",
            "/pix/cobrancas",
            Some(json!({ "valor": valor, "codFunc": cod_func, "nomeCarteira": nome_carteira })),
            false,
        )
        .await
    }

    pub async fn status_pix(&self, transacao: &str) -> Resultado<Value> {
        self.chamar("GET", &format!("/pix/cobrancas/{transacao}"), None, false).await
    }

    #[allow(dead_code)]
    pub async fn autorizar_nfce(&self, xml: &str, parametro: Value, cod_func: i64) -> Resultado<Value> {
        self.chamar(
            "POST",
            "/nfce/autorizar",
            Some(json!({ "xml": xml, "parametro": parametro, "codFunc": cod_func })),
            false,
        )
        .await
    }

    pub async fn sync_eventos(&self, eventos: Value) -> Resultado<Value> {
        self.chamar("POST", "/sync/eventos", Some(json!({ "eventos": eventos })), true)
            .await
    }

    async fn chamar(&self, metodo: &str, caminho: &str, corpo: Option<Value>, lento: bool) -> Resultado<Value> {
        let url = format!("{}{caminho}", self.base);
        let cli = if lento { &self.http_lento } else { &self.http };
        let mut req = match metodo {
            "GET" => cli.get(&url),
            _ => cli.post(&url).json(&corpo.unwrap_or(json!({}))),
        };
        req = req.header("Accept", "application/json");
        if !self.token.is_empty() {
            req = req.bearer_auth(&self.token);
        }
        let resp = req.send().await.map_err(|_| {
            ErroTotem::novo(503, "Sem conexão com o servidor da loja. Confira o Wi-Fi.")
        })?;
        let status = resp.status().as_u16();
        let texto = resp.text().await.unwrap_or_default();
        let valor: Value = if texto.trim().is_empty() {
            json!({})
        } else {
            serde_json::from_str(&texto).unwrap_or(json!({ "erro": texto }))
        };
        if status >= 400 {
            let msg = valor
                .get("erro")
                .and_then(|v| v.as_str())
                .unwrap_or("Erro no servidor da loja.")
                .to_string();
            return Err(ErroTotem::novo(status, msg));
        }
        Ok(valor)
    }
}
