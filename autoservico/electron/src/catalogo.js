function garantirDemo(banco, cfg) {
  const n = banco.db.prepare("SELECT COUNT(*) AS n FROM PRODUTO").get().n;
  if (n > 0) return;
  banco.db
    .prepare(
      `INSERT OR IGNORE INTO TRIBUTACAO (CODTRIBUT, SITTRIBUT, ALIQICMS, ALIQICMS1, PERBASERED, CODFISCALEST, CODICMTAB, PERCTRIBUTOS)
       VALUES (5, '00', 17, 17, 0, 5102, 17, 17)`
    )
    .run();
  banco.db
    .prepare(
      `INSERT OR IGNORE INTO COBRANCA (CODCOB, DESCRICAO, CODCOBSEFAZ, CARTEIRADIGITAL, NOMECARTEIRADIGITAL) VALUES
       ('D','DINHEIRO','01','N',''),
       ('CAR','CARTAO','03','N',''),
       ('PIX','PIX','17','S','pix')`
    )
    .run();
  banco.db
    .prepare(
      "INSERT OR IGNORE INTO CLIENTE (CODCLI, CLIENTE, CODPLPAG, CODCOB, CODVEND, NUMREGIAO) VALUES (1, 'CONSUMIDOR FINAL', 1, 'D', 1, ?)"
    )
    .run(cfg.numRegiao);
  banco.db.prepare("INSERT OR IGNORE INTO PLANOPAGTO (CODPLPAG, DESCRICAO) VALUES (1, 'A VISTA')").run();
  banco.db
    .prepare(
      "INSERT OR IGNORE INTO EMPREGADO (CODFUNC, NOME, SENHA, CODVEND, CODSUP, SITUACAO) VALUES (?, 'CAIXA TOTEM', '', 1, 1, 'A')"
    )
    .run(cfg.codFunc);

  const itens = [
    [1001, "Água de coco Bom Dia 500 ml", 36.71, 24.0, "Bebidas"],
    [1002, "Refrigerante Aurora 2 L", 9.9, 40.0, "Bebidas"],
    [1003, "Água mineral Delta 1,5 L", 3.49, 80.0, "Bebidas"],
    [1004, "Suco Sol laranja 1 L", 8.75, 18.0, "Bebidas"],
    [1005, "Arroz Mais tipo 1 5 kg", 27.8, 30.0, "Mercearia"],
    [1006, "Feijão Real carioca 1 kg", 8.4, 35.0, "Mercearia"],
    [1007, "Açúcar Top cristal 1 kg", 4.29, 50.0, "Mercearia"],
    [1008, "Café Bom Dia 500 g", 18.9, 22.0, "Mercearia"],
    [1009, "Sabonete Higiene 90 g", 2.79, 60.0, "Higiene"],
    [1010, "Papel higiênico 12 un", 16.5, 20.0, "Higiene"],
    [1011, "Detergente Limpeza 500 ml", 2.99, 45.0, "Limpeza"],
    [1012, "Água sanitária 1 L", 4.15, 28.0, "Limpeza"],
  ];
  itens.forEach((it, i) => {
    const [cod, desc, preco, saldo, grupo] = it;
    const ean = `78910001${String(100 + i).padStart(4, "0")}`;
    banco.db
      .prepare(
        `INSERT INTO PRODUTO (CODPROD, DESCRICAO, ACEITAVENDAFRACAO, PROIBIDAVENDA, NBM, CODCEST, PERPIS, PERCOFINS, GRUPO)
         VALUES (?, ?, 'N', 'N', '22021000', '', 1.65, 7.6, ?)`
      )
      .run(cod, desc, grupo);
    banco.db
      .prepare(
        `INSERT INTO EMBALAGEM (CODPROD, CODBARRA, UNIDADE, PVENDA, POFERTA, EXCLUIDO, QTUNIT)
         VALUES (?, ?, 'UN', ?, 0, 'N', 1)`
      )
      .run(cod, ean, preco);
    banco.db.prepare("INSERT INTO ESTOQUE (CODPROD, CODFILIAL, QTESTGER) VALUES (?, ?, ?)").run(cod, cfg.codFilial, saldo);
    banco.db.prepare("INSERT INTO TABPR (CODPROD, NUMREGIAO, CODST) VALUES (?, ?, 5)").run(cod, cfg.numRegiao);
  });
  banco.salvarConfig("catalogo", "demo");
}

module.exports = { garantirDemo };
