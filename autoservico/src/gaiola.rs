use crate::erro::{ErroTotem, Resultado};

/// Cupom da gaiola: ZN-{filial}-{numero}-{token}. Vale uma vez.
pub fn codigo_cupom(filial: &str, numero: i64, token: &str) -> String {
    format!("ZN-{}-{:06}-{}", filial.trim(), numero, token)
}

pub fn parse_cupom(codigo: &str) -> Resultado<(String, i64, String)> {
    let c = codigo.trim().to_uppercase();
    let partes: Vec<&str> = c.split('-').collect();
    if partes.len() != 4 || partes[0] != "ZN" {
        return Err(ErroTotem::regra("Cupom inválido. Passe o código impresso no cupom."));
    }
    let numero = partes[2]
        .parse::<i64>()
        .map_err(|_| ErroTotem::regra("Cupom inválido. Passe o código impresso no cupom."))?;
    Ok((partes[1].to_string(), numero, partes[3].to_string()))
}

#[cfg(test)]
mod testes {
    use super::*;

    #[test]
    fn monta_e_le_cupom() {
        let c = codigo_cupom("8", 123, "AB12");
        assert_eq!(c, "ZN-8-000123-AB12");
        let (f, n, t) = parse_cupom(&c).unwrap();
        assert_eq!(f, "8");
        assert_eq!(n, 123);
        assert_eq!(t, "AB12");
        assert!(parse_cupom("XYZ").is_err());
    }
}
