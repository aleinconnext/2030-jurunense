use autosservico_jurunense::rotas::app;
use autosservico_jurunense::montar;
use std::env;
use std::path::PathBuf;
use tracing_subscriber::EnvFilter;

#[tokio::main]
async fn main() {
    tracing_subscriber::fmt()
        .with_env_filter(EnvFilter::from_default_env().add_directive("info".parse().unwrap()))
        .init();

    let pasta = env::current_dir().unwrap_or_else(|_| PathBuf::from("."));
    let pasta = if pasta.join("www").is_dir() {
        pasta
    } else if pasta.join("autoservico").join("www").is_dir() {
        pasta.join("autoservico")
    } else {
        PathBuf::from(env!("CARGO_MANIFEST_DIR"))
    };

    let (cfg, estado) = montar(&pasta).expect("Não foi possível abrir o banco do totem.");

    if cfg.modo_loja() {
        let est = estado.clone();
        tokio::spawn(async move {
            let mut t = est.lock().await;
            if let Err(e) = t.preparar_loja().await {
                tracing::warn!("Carga inicial: {}", e.mensagem);
            }
        });
    }

    let www = cfg.caminho_www();
    let addr = format!("0.0.0.0:{}", cfg.porta);
    tracing::info!(
        "Autosserviço Jurunense em http://127.0.0.1:{}  modo={}",
        cfg.porta,
        cfg.modo
    );
    let listener = tokio::net::TcpListener::bind(&addr).await.expect("porta ocupada");
    axum::serve(listener, app(estado, www)).await.unwrap();
}
