use serde::{Deserialize, Serialize};

/// SimpleRoundTo do Delphi (meio para cima, longe do zero).
pub fn arred(valor: f64, casas: i32) -> f64 {
    let fator = 10f64.powi(casas);
    if valor >= 0.0 {
        (valor * fator + 0.5).floor() / fator
    } else {
        (valor * fator - 0.5).ceil() / fator
    }
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Produto {
    pub codprod: i64,
    pub descricao: String,
    pub codbarra: String,
    pub unidade: String,
    pub preco: f64,
    pub em_oferta: bool,
    pub aceita_fracao: bool,
    pub proibida_venda: bool,
    pub saldo: f64,
    pub grupo: String,
    pub ncm: String,
    pub per_pis: f64,
    pub per_cofins: f64,
    pub per_icm: f64,
    pub sit_tribut: String,
    pub cod_fiscal: i64,
    pub perc_tributos: f64,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Item {
    pub codigo: i64,
    pub descricao: String,
    pub ean: String,
    pub qtd: f64,
    pub preco: f64,
    pub total: f64,
    pub produto: Produto,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Pagamento {
    pub forma: String,
    pub codcob: String,
    pub descricao: String,
    pub valor: f64,
    pub parcelas: i64,
    pub autorizacao: String,
    pub nsu: String,
    pub transacao: String,
    pub processador: String,
}

#[derive(Clone, Debug, Default)]
pub struct Compra {
    pub aberta: bool,
    pub itens: Vec<Item>,
    pub pagamentos: Vec<Pagamento>,
    pub cpf: Option<String>,
    pub hora_inicio: Option<String>,
}

impl Compra {
    pub fn total(&self) -> f64 {
        arred(self.itens.iter().map(|i| i.total).sum(), 2)
    }

    pub fn pago(&self) -> f64 {
        arred(self.pagamentos.iter().map(|p| p.valor).sum(), 2)
    }

    pub fn falta(&self) -> f64 {
        arred((self.total() - self.pago()).max(0.0), 2)
    }

    pub fn quantidade(&self) -> f64 {
        self.itens.iter().map(|i| i.qtd).sum()
    }
}

/// CPF com dígitos verificadores. Vazio é consumidor sem identificação.
pub fn cpf_valido(cpf: &str) -> bool {
    let d: Vec<u32> = cpf.chars().filter(|c| c.is_ascii_digit()).map(|c| c.to_digit(10).unwrap()).collect();
    if d.len() != 11 || d.iter().all(|x| *x == d[0]) {
        return false;
    }
    let dv = |ate: usize| {
        let soma: u32 = d[..ate].iter().enumerate().map(|(i, n)| n * (ate as u32 + 1 - i as u32)).sum();
        let r = (soma * 10) % 11;
        if r == 10 { 0 } else { r }
    };
    dv(9) == d[9] && dv(10) == d[10]
}

#[cfg(test)]
mod testes {
    use super::*;

    #[test]
    fn arredonda_meio_para_cima() {
        assert_eq!(arred(1.225, 2), 1.23);
        assert_eq!(arred(10.0 / 3.0, 2), 3.33);
    }

    #[test]
    fn cpf_conhecido() {
        assert!(cpf_valido("529.982.247-25"));
        assert!(!cpf_valido("111.111.111-11"));
        assert!(!cpf_valido("123"));
    }
}
