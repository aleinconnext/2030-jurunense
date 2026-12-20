use sha1::{Digest, Sha1};

/// Dígito verificador da chave de acesso (módulo 11, pesos 2 a 9).
pub fn digito_chave(chave43: &str) -> u8 {
    let mut soma = 0u32;
    let mut peso = 2u32;
    for c in chave43.chars().rev() {
        soma += c.to_digit(10).unwrap_or(0) * peso;
        peso = if peso == 9 { 2 } else { peso + 1 };
    }
    let r = 11 - (soma % 11);
    if r >= 10 { 0 } else { r as u8 }
}

pub fn montar_chave(cuf: u8, aamm: &str, cnpj: &str, serie: i64, numero: i64, tp_emis: &str, cnf: i64) -> String {
    let mut cnpj = cnpj.chars().filter(|c| c.is_ascii_digit()).collect::<String>();
    while cnpj.len() < 14 {
        cnpj.insert(0, '0');
    }
    let chave43 = format!(
        "{:02}{}{}65{:03}{:09}{}{:08}",
        cuf,
        aamm,
        &cnpj[..14],
        serie,
        numero,
        tp_emis,
        cnf
    );
    format!("{}{}", chave43, digito_chave(&chave43))
}

/// QR Code da NFC-e versão 2.00, igual ao POS (NT 2015.002).
pub fn url_qr(
    url_base: &str,
    chave: &str,
    tp_amb: &str,
    id_csc: &str,
    csc: &str,
    dia: &str,
    v_nf: f64,
    digest: &str,
    cuf: u8,
) -> String {
    let id = id_csc.trim().parse::<i64>().unwrap_or(0).to_string();
    let mut dig_val = hex::encode_upper(digest.as_bytes());
    if matches!(cuf, 35 | 41 | 50) {
        dig_val = dig_val.to_lowercase();
    }
    let mut entrada = format!("{chave}|2|{tp_amb}|");
    if chave.len() == 44 && chave.as_bytes()[34] == b'9' {
        entrada.push_str(&format!("{dia}|{:.2}|{dig_val}|", v_nf));
    }
    let hash = hex::encode_upper(Sha1::digest(format!("{entrada}{id}{csc}").as_bytes()));
    let base = if url_base.contains("?p=") {
        url_base.to_string()
    } else {
        format!("{url_base}?p=")
    };
    format!("{base}{entrada}{id}|{hash}")
}

#[cfg(test)]
mod testes {
    use super::*;

    #[test]
    fn chave_tem_44_digitos() {
        let c = montar_chave(15, "2612", "12345678000199", 804, 123, "1", 12345678);
        assert_eq!(c.len(), 44);
        assert_eq!(c.chars().last().unwrap().to_digit(10).unwrap() as u8, digito_chave(&c[..43]));
    }
}
