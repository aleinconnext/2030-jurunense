mod janela;

use autosservico_jurunense::canal_hub;
use autosservico_jurunense::montar;
use autosservico_jurunense::rotas::app;
use std::env;
use std::path::PathBuf;
use std::time::Duration;
use tracing_subscriber::EnvFilter;

fn main() {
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
    let rt = tokio::runtime::Builder::new_multi_thread()
        .enable_all()
        .build()
        .expect("Não foi possível iniciar o runtime.");

    let porta = cfg.porta;
    let tela = cfg.tela;
    let tela_cheia = cfg.tela_cheia;
    let modo_loja = cfg.modo_loja();
    let url_api = cfg.url_api.clone();
    let www = cfg.caminho_www();

    rt.block_on(async {
        let listener = tokio::net::TcpListener::bind(format!("0.0.0.0:{porta}"))
            .await
            .expect("porta ocupada");
        tracing::info!(
            "Autosserviço Jurunense em http://127.0.0.1:{porta}  modo={}",
            cfg.modo
        );
        let est_http = estado.clone();
        tokio::spawn(async move {
            axum::serve(listener, app(est_http, www)).await.unwrap();
        });

        if modo_loja {
            let est_loja = estado.clone();
            let token = {
                let t = est_loja.lock().await;
                t.token_hub.clone()
            };
            let avisos = {
                let t = est_loja.lock().await;
                t.hub.clone()
            };
            tokio::spawn(canal_hub::manter(url_api, token, avisos));
            tokio::spawn(async move {
                {
                    let mut t = est_loja.lock().await;
                    if let Err(e) = t.preparar_loja().await {
                        tracing::warn!("Carga inicial: {}", e.mensagem);
                    }
                }
                loop {
                    tokio::time::sleep(Duration::from_secs(8)).await;
                    let mut t = est_loja.lock().await;
                    if let Err(e) = t.sincronizar().await {
                        tracing::warn!("Sincronização: {}", e.mensagem);
                    }
                }
            });
        }

        tokio::time::sleep(Duration::from_millis(250)).await;
    });

    let url = format!("http://127.0.0.1:{porta}/");
    janela::abrir(&url, tela, tela_cheia);
    rt.shutdown_background();
}
