use autosservico_jurunense::montar;
use autosservico_jurunense::rotas::app;
use axum::body::Body;
use axum::http::{Request, StatusCode};
use http_body_util::BodyExt;
use serde_json::{json, Value};
use std::path::PathBuf;
use tower::ServiceExt;

fn pasta_tmp() -> PathBuf {
    let p = std::env::temp_dir().join(format!("autosservico-teste-{}", uuid_simples()));
    std::fs::create_dir_all(p.join("www")).unwrap();
    std::fs::create_dir_all(p.join("dados")).unwrap();
    p
}

fn uuid_simples() -> String {
    format!("{}", std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos())
}

async fn json_req(app: axum::Router, metodo: &str, caminho: &str, corpo: Option<Value>) -> (StatusCode, Value) {
    let req = Request::builder().method(metodo).uri(caminho).header("content-type", "application/json");
    let body = if let Some(c) = corpo {
        Body::from(c.to_string())
    } else {
        Body::empty()
    };
    let resp = app.oneshot(req.body(body).unwrap()).await.unwrap();
    let status = resp.status();
    let bytes = resp.into_body().collect().await.unwrap().to_bytes();
    let v = if bytes.is_empty() {
        json!({})
    } else {
        serde_json::from_slice(&bytes).unwrap_or(json!({ "raw": String::from_utf8_lossy(&bytes) }))
    };
    (status, v)
}

#[tokio::test]
async fn fluxo_completo_demo_pix_e_gaiola() {
    let pasta = pasta_tmp();
    let (_cfg, estado) = montar(&pasta).unwrap();
    let app = app(estado, pasta.join("www"));

    let (st, status) = json_req(app.clone(), "GET", "/status", None).await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(status["ok"], true);

    let (st, _) = json_req(app.clone(), "POST", "/compra/iniciar", Some(json!({}))).await;
    assert_eq!(st, StatusCode::OK);

    let (st, item) = json_req(
        app.clone(),
        "POST",
        "/compra/item",
        Some(json!({ "codigo": "789100010100", "qtd": 1 })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{item}");
    assert_eq!(item["compra"]["itens"].as_array().unwrap().len(), 1);

    let (st, pix) = json_req(app.clone(), "POST", "/compra/pix", Some(json!({ "forma": "pix" }))).await;
    assert_eq!(st, StatusCode::OK, "{pix}");
    assert!(pix["qrcodePngBase64"].as_str().unwrap().len() > 20);
    assert_eq!(pix["demo"], true);

    let (st, _) = json_req(app.clone(), "POST", "/compra/pix/demo", Some(json!({}))).await;
    assert_eq!(st, StatusCode::OK);

    let (st, cupom) = json_req(app.clone(), "POST", "/compra/finalizar", Some(json!({}))).await;
    assert_eq!(st, StatusCode::OK, "{cupom}");
    let codigo = cupom["cupomCodigo"].as_str().unwrap().to_string();
    assert!(codigo.starts_with("ZN-"));

    let (st, gaiola) = json_req(
        app.clone(),
        "POST",
        "/gaiola/ler",
        Some(json!({ "codigo": codigo, "gaiola": 1 })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{gaiola}");
    assert_eq!(gaiola["ok"], true);

    let (st, repetido) = json_req(
        app.clone(),
        "POST",
        "/gaiola/ler",
        Some(json!({ "codigo": codigo, "gaiola": 1 })),
    )
    .await;
    assert_eq!(st, StatusCode::CONFLICT, "{repetido}");
}

#[tokio::test]
async fn produto_desconhecido_e_estoque() {
    let pasta = pasta_tmp();
    let (_cfg, estado) = montar(&pasta).unwrap();
    let app = app(estado, pasta.join("www"));
    json_req(app.clone(), "POST", "/compra/iniciar", Some(json!({}))).await;
    let (st, err) = json_req(
        app.clone(),
        "POST",
        "/compra/item",
        Some(json!({ "codigo": "00000000", "qtd": 1 })),
    )
    .await;
    assert_eq!(st, StatusCode::NOT_FOUND, "{err}");
}

#[tokio::test]
async fn cartao_aprovado_fecha_compra() {
    let pasta = pasta_tmp();
    let (_cfg, estado) = montar(&pasta).unwrap();
    let app = app(estado, pasta.join("www"));
    json_req(app.clone(), "POST", "/compra/iniciar", Some(json!({}))).await;
    json_req(
        app.clone(),
        "POST",
        "/compra/item",
        Some(json!({ "codigo": "789100010101", "qtd": 1 })),
    )
    .await;
    let (st, _) = json_req(
        app.clone(),
        "POST",
        "/compra/cartao",
        Some(json!({ "forma": "debito", "aprovado": true })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let (st, cupom) = json_req(app.clone(), "POST", "/compra/finalizar", Some(json!({}))).await;
    assert_eq!(st, StatusCode::OK, "{cupom}");
}
