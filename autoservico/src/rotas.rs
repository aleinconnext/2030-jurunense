use crate::erro::Resultado;
use crate::estado::Estado;
use axum::extract::{Path, State};
use axum::routing::{get, post, put};
use axum::{Json, Router};
use serde::Deserialize;
use serde_json::{json, Value};
use tower_http::services::ServeDir;

pub fn app(estado: Estado, www: std::path::PathBuf) -> Router {
    Router::new()
        .route("/status", get(status))
        .route("/totem/estado", get(totem_estado))
        .route("/totem/preparar", post(preparar))
        .route("/totem/carga", post(carga))
        .route("/totem/sync", post(sync))
        .route("/totem/produto-qualquer", get(produto_qualquer))
        .route("/totem/atendente", post(atendente))
        .route("/compra/iniciar", post(iniciar))
        .route("/compra/atual", get(compra_atual).delete(cancelar))
        .route("/compra/item", post(item))
        .route("/compra/item/{codigo}", put(alterar).delete(remover))
        .route("/compra/cpf", put(cpf))
        .route("/compra/pix", post(pix).get(pix_status))
        .route("/compra/pix/demo", post(pix_demo))
        .route("/compra/cartao", post(cartao))
        .route("/compra/finalizar", post(finalizar))
        .route("/gaiola/ler", post(gaiola))
        .fallback_service(ServeDir::new(www).append_index_html_on_directories(true))
        .with_state(estado)
}

async fn status(State(st): State<Estado>) -> Json<Value> {
    let t = st.lock().await;
    Json(json!({
        "ok": true,
        "servico": "autosservico-jurunense",
        "modo": t.cfg.modo,
        "serial": t.cfg.serial,
    }))
}

async fn totem_estado(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let t = st.lock().await;
    Ok(Json(t.json_estado()?))
}

async fn preparar(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.preparar_loja().await?))
}

async fn carga(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.executar_carga(true).await?))
}

async fn sync(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.sincronizar().await?))
}

async fn produto_qualquer(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let t = st.lock().await;
    Ok(Json(t.produto_qualquer()?))
}

async fn atendente(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    t.chamados += 1;
    Ok(Json(json!({ "ok": true, "chamados": t.chamados, "mensagem": "Um atendente foi chamado." })))
}

async fn iniciar(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.iniciar()?))
}

async fn compra_atual(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let t = st.lock().await;
    Ok(Json(t.compra_json()))
}

async fn cancelar(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.cancelar()?))
}

#[derive(Deserialize)]
struct ItemIn {
    codigo: String,
    #[serde(default = "um")]
    qtd: f64,
}
fn um() -> f64 { 1.0 }

async fn item(State(st): State<Estado>, Json(b): Json<ItemIn>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.adicionar(&b.codigo, b.qtd)?))
}

#[derive(Deserialize)]
struct DeltaIn {
    #[serde(default)]
    delta: f64,
}

async fn alterar(State(st): State<Estado>, Path(codigo): Path<i64>, Json(b): Json<DeltaIn>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.alterar_qtd(codigo, b.delta)?))
}

async fn remover(State(st): State<Estado>, Path(codigo): Path<i64>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.remover(codigo)?))
}

#[derive(Deserialize)]
struct CpfIn { cpf: String }

async fn cpf(State(st): State<Estado>, Json(b): Json<CpfIn>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.cpf(&b.cpf)?))
}

#[derive(Deserialize)]
struct PixIn {
    #[serde(default = "pix_padrao")]
    forma: String,
}
fn pix_padrao() -> String { "pix".into() }

async fn pix(State(st): State<Estado>, Json(b): Json<PixIn>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.iniciar_pix(&b.forma).await?))
}

async fn pix_status(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.status_pix().await?))
}

async fn pix_demo(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.confirmar_pix_demo()?))
}

#[derive(Deserialize)]
struct CartaoIn {
    forma: String,
    #[serde(default = "um_i")]
    parcelas: i64,
    #[serde(default = "sim")]
    aprovado: bool,
    #[serde(default)]
    motivo: String,
}
fn um_i() -> i64 { 1 }
fn sim() -> bool { true }

async fn cartao(State(st): State<Estado>, Json(b): Json<CartaoIn>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.pagar_cartao(&b.forma, b.parcelas, b.aprovado, &b.motivo)?))
}

async fn finalizar(State(st): State<Estado>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    let r = t.finalizar().await?;
    let _ = t.sincronizar().await;
    Ok(Json(r))
}

#[derive(Deserialize)]
struct GaiolaIn {
    codigo: String,
    #[serde(default = "um_g")]
    gaiola: i64,
}
fn um_g() -> i64 { 1 }

async fn gaiola(State(st): State<Estado>, Json(b): Json<GaiolaIn>) -> Resultado<Json<Value>> {
    let mut t = st.lock().await;
    Ok(Json(t.ler_gaiola(&b.codigo, b.gaiola)?))
}

