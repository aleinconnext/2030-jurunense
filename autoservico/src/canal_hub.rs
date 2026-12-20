use crate::erro::{ErroTotem, Resultado};
use futures_util::{SinkExt, StreamExt};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::sync::Arc;
use std::time::Duration;
use tokio::sync::Mutex;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;
use tokio_tungstenite::tungstenite::Message;

/// Avisos do Payment Hub recebidos pelo WebSocket `/ws` da API, igual ao CanalHub do POS.
#[derive(Clone, Default)]
pub struct AvisosHub {
    inner: Arc<Mutex<EstadoHub>>,
}

#[derive(Default)]
struct EstadoHub {
    avisos: HashMap<String, Value>,
    acompanhar_tx: String,
    acompanhar_forma: String,
    ligado: bool,
}

impl AvisosHub {
    pub fn novo() -> Self {
        Self::default()
    }

    pub async fn acompanhar(&self, transacao: &str, forma: &str) {
        let mut g = self.inner.lock().await;
        g.acompanhar_tx = transacao.to_string();
        g.acompanhar_forma = forma.to_string();
        g.avisos.remove(transacao);
    }

    pub async fn parar(&self) {
        let mut g = self.inner.lock().await;
        g.acompanhar_tx.clear();
        g.acompanhar_forma.clear();
    }

    pub async fn aviso(&self, transacao: &str) -> Option<Value> {
        self.inner.lock().await.avisos.get(transacao).cloned()
    }

    pub async fn ligado(&self) -> bool {
        self.inner.lock().await.ligado
    }

    async fn pedido(&self) -> Option<String> {
        let g = self.inner.lock().await;
        if g.acompanhar_tx.is_empty() {
            None
        } else {
            Some(
                json!({
                    "acao": "acompanhar",
                    "transacao": g.acompanhar_tx,
                    "forma": g.acompanhar_forma
                })
                .to_string(),
            )
        }
    }

    async fn guardar(&self, msg: Value) {
        if msg.get("tipo").and_then(|v| v.as_str()) != Some("pagamento") {
            return;
        }
        let tx = msg.get("transacao").and_then(|v| v.as_str()).unwrap_or("").to_string();
        if tx.is_empty() {
            return;
        }
        self.inner.lock().await.avisos.insert(tx, msg);
    }
}

fn url_ws(base: &str) -> String {
    let b = base.trim_end_matches('/');
    if let Some(rest) = b.strip_prefix("https://") {
        format!("wss://{rest}/ws")
    } else if let Some(rest) = b.strip_prefix("http://") {
        format!("ws://{rest}/ws")
    } else {
        format!("ws://{b}/ws")
    }
}

/// Mantém o canal com a API. Reconecta sozinho, como o POS.
pub async fn manter(base: String, token: Arc<std::sync::Mutex<String>>, avisos: AvisosHub) {
    loop {
        let tok = token.lock().map(|g| g.clone()).unwrap_or_default();
        if tok.is_empty() {
            tokio::time::sleep(Duration::from_secs(2)).await;
            continue;
        }
        if let Err(e) = sessao(&base, &tok, &avisos).await {
            tracing::warn!("Canal do Hub: {}", e.mensagem);
        }
        avisos.inner.lock().await.ligado = false;
        tokio::time::sleep(Duration::from_secs(3)).await;
    }
}

async fn sessao(base: &str, token: &str, avisos: &AvisosHub) -> Resultado<()> {
    let url = url_ws(base);
    let mut req = url
        .as_str()
        .into_client_request()
        .map_err(|e| ErroTotem::novo(503, e.to_string()))?;
    req.headers_mut().insert(
        "Authorization",
        format!("Bearer {token}")
            .parse()
            .map_err(|e| ErroTotem::novo(500, format!("{e}")))?,
    );
    let (ws, _) = tokio_tungstenite::connect_async(req)
        .await
        .map_err(|e| ErroTotem::novo(503, e.to_string()))?;
    let (mut envio, mut recebe) = ws.split();
    avisos.inner.lock().await.ligado = true;
    if let Some(p) = avisos.pedido().await {
        let _ = envio.send(Message::Text(p.into())).await;
    }
    let mut ping = tokio::time::interval(Duration::from_secs(20));
    loop {
        tokio::select! {
            _ = ping.tick() => {
                if envio.send(Message::Ping(Vec::new().into())).await.is_err() {
                    break;
                }
                if let Some(p) = avisos.pedido().await {
                    let _ = envio.send(Message::Text(p.into())).await;
                }
            }
            msg = recebe.next() => {
                match msg {
                    Some(Ok(Message::Text(t))) => {
                        if let Ok(v) = serde_json::from_str::<Value>(&t) {
                            avisos.guardar(v).await;
                        }
                    }
                    Some(Ok(Message::Ping(d))) => {
                        let _ = envio.send(Message::Pong(d)).await;
                    }
                    Some(Ok(Message::Close(_))) | None => break,
                    Some(Err(_)) => break,
                    _ => {}
                }
            }
        }
    }
    Ok(())
}
