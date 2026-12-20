pub mod api_loja;
pub mod banco;
pub mod canal_hub;
pub mod catalogo;
pub mod certificado;
pub mod config;
pub mod erro;
pub mod estado;
pub mod gaiola;
pub mod nfce;
pub mod nfce_xml;
pub mod rotas;
pub mod venda;

use crate::config::{carregar, ConfigTotem};
use crate::estado::Totem;
use std::path::Path;
use std::sync::Arc;
use tokio::sync::Mutex;

pub fn montar(pasta: &Path) -> Result<(ConfigTotem, crate::estado::Estado), crate::erro::ErroTotem> {
    let cfg = carregar(pasta);
    let totem = Totem::novo(cfg.clone())?;
    Ok((cfg, Arc::new(Mutex::new(totem))))
}
