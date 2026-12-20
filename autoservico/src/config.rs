use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};

/// Configuração do totem. O .ini local não vai para o git.
#[derive(Clone, Debug)]
pub struct ConfigTotem {
    pub porta: u16,
    pub modo: String,
    pub url_api: String,
    pub serial: String,
    pub chave_registro: String,
    pub conexao: String,
    pub num_cx: i64,
    pub num_cx_fiscal: i64,
    pub cod_filial: String,
    pub num_regiao: i64,
    pub cod_func: i64,
    #[allow(dead_code)]
    pub senha: String,
    pub gaiola: i64,
    pub filial_nome: String,
    pub loja_nome: String,
    pub ocioso_segundos: u64,
    pub aviso_segundos: u64,
    pub pix_timeout_segundos: u64,
    pub tela: u8,
    pub tela_cheia: bool,
    pub pasta: PathBuf,
}

impl Default for ConfigTotem {
    fn default() -> Self {
        Self {
            porta: 9100,
            modo: "demo".into(),
            url_api: "http://127.0.0.1:9000".into(),
            serial: "TOTEM-01".into(),
            chave_registro: String::new(),
            conexao: String::new(),
            num_cx: 804,
            num_cx_fiscal: 804,
            cod_filial: "8".into(),
            num_regiao: 1,
            cod_func: 50,
            senha: String::new(),
            gaiola: 1,
            filial_nome: "Matriz".into(),
            loja_nome: "Jurunense Homecenter".into(),
            ocioso_segundos: 60,
            aviso_segundos: 15,
            pix_timeout_segundos: 120,
            tela: 2,
            tela_cheia: true,
            pasta: PathBuf::from("."),
        }
    }
}

impl ConfigTotem {
    pub fn modo_loja(&self) -> bool {
        self.modo.eq_ignore_ascii_case("loja")
    }

    pub fn caminho_banco(&self) -> PathBuf {
        let novo = self.pasta.join("dados").join("pdv2030.db");
        let antigo = self.pasta.join("dados").join("autosservico.db");
        if !novo.exists() && antigo.exists() {
            let _ = std::fs::copy(&antigo, &novo);
        }
        novo
    }

    pub fn caminho_www(&self) -> PathBuf {
        self.pasta.join("www")
    }
}

/// Lê um INI simples [Seção] chave=valor. Linhas com ; ou # são comentário.
pub fn carregar(pasta: &Path) -> ConfigTotem {
    let mut cfg = ConfigTotem::default();
    cfg.pasta = pasta.to_path_buf();
    let arquivo = pasta.join("autosservico.ini");
    let texto = match fs::read_to_string(&arquivo) {
        Ok(t) => t,
        Err(_) => return cfg,
    };
    let mapa = parse_ini(&texto);
    cfg.porta = ler_u16(&mapa, "Servidor", "Porta", cfg.porta);
    cfg.modo = ler(&mapa, "Servidor", "Modo", &cfg.modo);
    cfg.url_api = ler(&mapa, "Api", "Url", &cfg.url_api);
    cfg.serial = ler(&mapa, "Api", "Serial", &cfg.serial).to_uppercase();
    cfg.chave_registro = ler(&mapa, "Api", "ChaveRegistro", &cfg.chave_registro);
    cfg.conexao = ler(&mapa, "Api", "Conexao", &cfg.conexao);
    cfg.num_cx = ler_i64(&mapa, "Caixa", "NumCx", cfg.num_cx);
    cfg.num_cx_fiscal = ler_i64(&mapa, "Caixa", "NumCxFiscal", cfg.num_cx_fiscal);
    cfg.cod_filial = ler(&mapa, "Caixa", "CodFilial", &cfg.cod_filial);
    cfg.num_regiao = ler_i64(&mapa, "Caixa", "NumRegiao", cfg.num_regiao);
    cfg.cod_func = ler_i64(&mapa, "Caixa", "CodFunc", cfg.cod_func);
    cfg.senha = ler(&mapa, "Caixa", "Senha", &cfg.senha);
    cfg.gaiola = ler_i64(&mapa, "Caixa", "Gaiola", cfg.gaiola);
    cfg.filial_nome = ler(&mapa, "Caixa", "FilialNome", &cfg.filial_nome);
    cfg.loja_nome = ler(&mapa, "Caixa", "LojaNome", &cfg.loja_nome);
    cfg.ocioso_segundos = ler_u64(&mapa, "Totem", "OciosoSegundos", cfg.ocioso_segundos);
    cfg.aviso_segundos = ler_u64(&mapa, "Totem", "AvisoSegundos", cfg.aviso_segundos);
    cfg.pix_timeout_segundos = ler_u64(&mapa, "Totem", "PixTimeoutSegundos", cfg.pix_timeout_segundos);
    cfg.tela = ler_u16(&mapa, "Totem", "Tela", cfg.tela as u16) as u8;
    cfg.tela_cheia = !matches!(
        ler(&mapa, "Totem", "TelaCheia", "S").to_uppercase().as_str(),
        "N" | "NAO" | "0" | "FALSE"
    );
    cfg
}

fn parse_ini(texto: &str) -> HashMap<(String, String), String> {
    let mut mapa = HashMap::new();
    let mut secao = String::new();
    for linha in texto.lines() {
        let l = linha.trim();
        if l.is_empty() || l.starts_with(';') || l.starts_with('#') {
            continue;
        }
        if l.starts_with('[') && l.ends_with(']') {
            secao = l[1..l.len() - 1].trim().to_string();
            continue;
        }
        if let Some((k, v)) = l.split_once('=') {
            mapa.insert((secao.clone(), k.trim().to_string()), v.trim().to_string());
        }
    }
    mapa
}

fn ler(mapa: &HashMap<(String, String), String>, secao: &str, chave: &str, padrao: &str) -> String {
    mapa.get(&(secao.to_string(), chave.to_string()))
        .cloned()
        .unwrap_or_else(|| padrao.to_string())
}

fn ler_i64(mapa: &HashMap<(String, String), String>, secao: &str, chave: &str, padrao: i64) -> i64 {
    ler(mapa, secao, chave, "").parse().unwrap_or(padrao)
}

fn ler_u16(mapa: &HashMap<(String, String), String>, secao: &str, chave: &str, padrao: u16) -> u16 {
    ler(mapa, secao, chave, "").parse().unwrap_or(padrao)
}

fn ler_u64(mapa: &HashMap<(String, String), String>, secao: &str, chave: &str, padrao: u64) -> u64 {
    ler(mapa, secao, chave, "").parse().unwrap_or(padrao)
}
