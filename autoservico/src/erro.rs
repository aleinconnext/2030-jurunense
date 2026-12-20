use axum::http::StatusCode;
use axum::response::{IntoResponse, Response};
use axum::Json;
use serde_json::json;

/// Erro de negócio do totem, no mesmo formato da API do SmartPOS: {"erro": "..."}.
#[derive(Debug, thiserror::Error)]
#[error("{mensagem}")]
pub struct ErroTotem {
    pub status: u16,
    pub mensagem: String,
}

impl ErroTotem {
    pub fn novo(status: u16, mensagem: impl Into<String>) -> Self {
        Self {
            status,
            mensagem: mensagem.into(),
        }
    }

    pub fn regra(mensagem: impl Into<String>) -> Self {
        Self::novo(422, mensagem)
    }

    pub fn conflito(mensagem: impl Into<String>) -> Self {
        Self::novo(409, mensagem)
    }

    pub fn nao_encontrado(mensagem: impl Into<String>) -> Self {
        Self::novo(404, mensagem)
    }
}

impl IntoResponse for ErroTotem {
    fn into_response(self) -> Response {
        let codigo = StatusCode::from_u16(self.status).unwrap_or(StatusCode::INTERNAL_SERVER_ERROR);
        (codigo, Json(json!({ "erro": self.mensagem }))).into_response()
    }
}

impl From<rusqlite::Error> for ErroTotem {
    fn from(e: rusqlite::Error) -> Self {
        Self::novo(500, format!("Falha no banco local do totem: {e}"))
    }
}

impl From<reqwest::Error> for ErroTotem {
    fn from(e: reqwest::Error) -> Self {
        Self::novo(503, format!("Sem conexão com o servidor da loja. {e}"))
    }
}

pub type Resultado<T> = Result<T, ErroTotem>;
