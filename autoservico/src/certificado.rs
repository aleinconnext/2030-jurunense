use crate::erro::{ErroTotem, Resultado};
use base64::Engine;
use p12::PFX;
use rsa::pkcs1v15::SigningKey;
use rsa::pkcs8::DecodePrivateKey;
use rsa::signature::{SignatureEncoding, Signer};
use rsa::RsaPrivateKey;
use sha1::Sha1;

/// Certificado A1 da rotina 535. Fica só na memória, nunca no SQLite.
#[derive(Clone)]
pub struct CertificadoA1 {
    chave: RsaPrivateKey,
    pub der: Vec<u8>,
}

fn senha_bmp(senha: &str) -> Vec<u8> {
    let mut out = Vec::new();
    for u in senha.encode_utf16() {
        out.extend_from_slice(&u.to_be_bytes());
    }
    out.extend_from_slice(&[0, 0]);
    out
}

impl CertificadoA1 {
    pub fn abrir(pfx_base64: &str, senha: &str) -> Resultado<Self> {
        let der = base64::engine::general_purpose::STANDARD
            .decode(pfx_base64.trim())
            .map_err(|e| ErroTotem::novo(422, format!("Certificado A1 inválido: {e}")))?;
        let pfx = PFX::parse(&der).map_err(|e| ErroTotem::novo(422, format!("Não foi possível ler o A1: {e}")))?;
        let bags = pfx
            .bags(senha)
            .map_err(|e| ErroTotem::novo(422, format!("Senha do certificado A1 recusada: {e}")))?;
        let bmp = senha_bmp(senha);
        let mut chave = None;
        let mut cert = None;
        for bag in bags {
            if chave.is_none() {
                let pkcs8 = bag
                    .bag
                    .get_key(senha.as_bytes())
                    .or_else(|| bag.bag.get_key(&bmp));
                if let Some(k) = pkcs8 {
                    chave = RsaPrivateKey::from_pkcs8_der(&k).ok();
                }
            }
            if cert.is_none() {
                if let Some(c) = bag.bag.get_x509_cert() {
                    cert = Some(c);
                }
            }
        }
        let chave = chave.ok_or_else(|| ErroTotem::novo(422, "O A1 não tem chave privada RSA."))?;
        let der = cert.ok_or_else(|| ErroTotem::novo(422, "O A1 não tem o certificado X.509."))?;
        Ok(Self { chave, der })
    }

    /// RSA-SHA1 PKCS#1 v1.5, igual ao POS.
    pub fn assinar(&self, dados: &[u8]) -> Resultado<Vec<u8>> {
        let assinador = SigningKey::<Sha1>::new(self.chave.clone());
        Ok(assinador.sign(dados).to_vec())
    }
}
