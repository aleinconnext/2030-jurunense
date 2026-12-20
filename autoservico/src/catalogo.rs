use crate::banco::Banco;
use crate::config::ConfigTotem;
use crate::erro::Resultado;

/// Catálogo de demonstração, no mesmo espírito do protótipo (mercearia, bebidas, higiene, limpeza).
pub fn garantir_demo(banco: &Banco, cfg: &ConfigTotem) -> Resultado<()> {
    let n: i64 = banco.conn.query_row("SELECT COUNT(*) FROM PRODUTO", [], |r| r.get(0))?;
    if n > 0 {
        return Ok(());
    }
    banco.conn.execute(
        "INSERT OR IGNORE INTO TRIBUTACAO (CODTRIBUT, SITTRIBUT, ALIQICMS, ALIQICMS1, PERBASERED, CODFISCALEST, CODICMTAB, PERCTRIBUTOS)
         VALUES (5, '00', 17, 17, 0, 5102, 17, 17)",
        [],
    )?;
    banco.conn.execute(
        "INSERT OR IGNORE INTO COBRANCA (CODCOB, DESCRICAO, CODCOBSEFAZ, CARTEIRADIGITAL, NOMECARTEIRADIGITAL) VALUES
         ('D','DINHEIRO','01','N',''),
         ('CAR','CARTAO','03','N',''),
         ('PIX','PIX','17','S','pix')",
        [],
    )?;
    banco.conn.execute(
        "INSERT OR IGNORE INTO CLIENTE (CODCLI, CLIENTE, CODPLPAG, CODCOB, CODVEND, NUMREGIAO) VALUES (1, 'CONSUMIDOR FINAL', 1, 'D', 1, ?1)",
        [cfg.num_regiao],
    )?;
    banco.conn.execute("INSERT OR IGNORE INTO PLANOPAGTO (CODPLPAG, DESCRICAO) VALUES (1, 'A VISTA')", [])?;
    banco.conn.execute(
        "INSERT OR IGNORE INTO EMPREGADO (CODFUNC, NOME, SENHA, CODVEND, CODSUP, SITUACAO) VALUES (?1, 'CAIXA TOTEM', '', 1, 1, 'A')",
        [cfg.cod_func],
    )?;

    let itens: &[(&str, &str, f64, f64, &str)] = &[
        ("1001", "Água de coco Bom Dia 500 ml", 36.71, 24.0, "Bebidas"),
        ("1002", "Refrigerante Aurora 2 L", 9.90, 40.0, "Bebidas"),
        ("1003", "Água mineral Delta 1,5 L", 3.49, 80.0, "Bebidas"),
        ("1004", "Suco Sol laranja 1 L", 8.75, 18.0, "Bebidas"),
        ("1005", "Arroz Mais tipo 1 5 kg", 27.80, 30.0, "Mercearia"),
        ("1006", "Feijão Real carioca 1 kg", 8.40, 35.0, "Mercearia"),
        ("1007", "Açúcar Top cristal 1 kg", 4.29, 50.0, "Mercearia"),
        ("1008", "Café Bom Dia 500 g", 18.90, 22.0, "Mercearia"),
        ("1009", "Sabonete Higiene 90 g", 2.79, 60.0, "Higiene"),
        ("1010", "Papel higiênico 12 un", 16.50, 20.0, "Higiene"),
        ("1011", "Detergente Limpeza 500 ml", 2.99, 45.0, "Limpeza"),
        ("1012", "Água sanitária 1 L", 4.15, 28.0, "Limpeza"),
    ];
    for (i, (cod, desc, preco, saldo, grupo)) in itens.iter().enumerate() {
        let ean = format!("78910001{:04}", 100 + i);
        banco.conn.execute(
            "INSERT INTO PRODUTO (CODPROD, DESCRICAO, ACEITAVENDAFRACAO, PROIBIDAVENDA, NBM, CODCEST, PERPIS, PERCOFINS, GRUPO)
             VALUES (?1, ?2, 'N', 'N', '22021000', '', 1.65, 7.6, ?3)",
            rusqlite::params![cod.parse::<i64>().unwrap(), *desc, *grupo],
        )?;
        banco.conn.execute(
            "INSERT INTO EMBALAGEM (CODPROD, CODBARRA, UNIDADE, PVENDA, POFERTA, EXCLUIDO, QTUNIT)
             VALUES (?1, ?2, 'UN', ?3, 0, 'N', 1)",
            rusqlite::params![cod.parse::<i64>().unwrap(), ean, *preco],
        )?;
        banco.conn.execute(
            "INSERT INTO ESTOQUE (CODPROD, CODFILIAL, QTESTGER) VALUES (?1, ?2, ?3)",
            rusqlite::params![cod.parse::<i64>().unwrap(), cfg.cod_filial, *saldo],
        )?;
        banco.conn.execute(
            "INSERT INTO TABPR (CODPROD, NUMREGIAO, CODST) VALUES (?1, ?2, 5)",
            rusqlite::params![cod.parse::<i64>().unwrap(), cfg.num_regiao],
        )?;
    }
    banco.salvar_config("catalogo", "demo")?;
    Ok(())
}
