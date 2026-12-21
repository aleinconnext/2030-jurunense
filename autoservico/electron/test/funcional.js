const { test } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("fs");
const os = require("os");
const path = require("path");
const { carregar } = require("../src/config");
const { Totem, hashSenha } = require("../src/totem");
const { criarServidor, ouvir } = require("../src/servidor");

async function subir() {
  const pasta = fs.mkdtempSync(path.join(os.tmpdir(), "autosservico-teste-"));
  fs.mkdirSync(path.join(pasta, "renderer"), { recursive: true });
  fs.mkdirSync(path.join(pasta, "dados"), { recursive: true });
  const cfg = carregar(pasta);
  cfg.pasta = pasta;
  cfg.modo = "demo";
  const totem = new Totem(cfg);
  const { app } = criarServidor(totem);
  const srv = await ouvir(app, 0);
  const porta = srv.address().port;
  const chamar = async (metodo, caminho, corpo) => {
    const r = await fetch(`http://127.0.0.1:${porta}${caminho}`, {
      method: metodo,
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: corpo ? JSON.stringify(corpo) : undefined,
    });
    const texto = await r.text();
    return { status: r.status, json: texto ? JSON.parse(texto) : {} };
  };
  return { chamar, srv, totem, pasta };
}

test("fluxo completo demo pix e gaiola", async () => {
  const { chamar, srv, totem } = await subir();
  try {
    const status = await chamar("GET", "/status");
    assert.equal(status.status, 200);
    assert.equal(status.json.ok, true);

    const ini = await chamar("POST", "/compra/iniciar", {});
    assert.equal(ini.status, 200);

    const item = await chamar("POST", "/compra/item", { codigo: "789100010100", qtd: 1 });
    assert.equal(item.status, 200, JSON.stringify(item.json));
    assert.equal(item.json.compra.itens.length, 1);

    const pix = await chamar("POST", "/compra/pix", { forma: "pix" });
    assert.equal(pix.status, 200, JSON.stringify(pix.json));
    assert.ok(String(pix.json.qrcodePngBase64).length > 20);
    assert.equal(pix.json.demo, true);

    const conf = await chamar("POST", "/compra/pix/demo", {});
    assert.equal(conf.status, 200);

    const cupom = await chamar("POST", "/compra/finalizar", {});
    assert.equal(cupom.status, 200, JSON.stringify(cupom.json));
    const codigo = cupom.json.cupomCodigo;
    assert.ok(String(codigo).startsWith("ZN-"));

    const gaiola = await chamar("POST", "/gaiola/ler", { codigo, gaiola: 1 });
    assert.equal(gaiola.status, 200, JSON.stringify(gaiola.json));
    assert.equal(gaiola.json.ok, true);

    const repetido = await chamar("POST", "/gaiola/ler", { codigo, gaiola: 1 });
    assert.equal(repetido.status, 409, JSON.stringify(repetido.json));
  } finally {
    srv.close();
    totem.banco.close();
  }
});

test("produto desconhecido e estoque", async () => {
  const { chamar, srv, totem } = await subir();
  try {
    await chamar("POST", "/compra/iniciar", {});
    const err = await chamar("POST", "/compra/item", { codigo: "00000000", qtd: 1 });
    assert.equal(err.status, 404, JSON.stringify(err.json));
  } finally {
    srv.close();
    totem.banco.close();
  }
});

test("login local confere hash do POS", async () => {
  const pasta = fs.mkdtempSync(path.join(os.tmpdir(), "autosservico-login-"));
  fs.mkdirSync(path.join(pasta, "renderer"), { recursive: true });
  fs.mkdirSync(path.join(pasta, "dados"), { recursive: true });
  const cfg = carregar(pasta);
  cfg.pasta = pasta;
  cfg.modo = "loja";
  cfg.serial = "TOTEM-01";
  cfg.conexao = "pdv2030://conectar?url=http://127.0.0.1:9000&numcx=804&numcxfiscal=804&codfilial=8&chave=&sig=teste";
  const totem = new Totem(cfg);
  totem.cargaOk = true;
  totem.banco.db
    .prepare("INSERT OR REPLACE INTO EMPREGADO (CODFUNC, NOME, SENHA, CODVEND, CODSUP, SITUACAO) VALUES (50, 'CAIXA', ?, 1, 1, 'A')")
    .run(hashSenha("TOTEM-01", 50, "ABC123"));
  const { app } = criarServidor(totem);
  const srv = await ouvir(app, 0);
  const porta = srv.address().port;
  const chamar = async (metodo, caminho, corpo) => {
    const r = await fetch(`http://127.0.0.1:${porta}${caminho}`, {
      method: metodo,
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: corpo ? JSON.stringify(corpo) : undefined,
    });
    const texto = await r.text();
    return { status: r.status, json: texto ? JSON.parse(texto) : {} };
  };
  try {
    const semLogin = await chamar("POST", "/compra/iniciar", {});
    assert.equal(semLogin.status, 422);
    const ruim = await chamar("POST", "/totem/login", { matricula: 50, senha: "errada" });
    assert.equal(ruim.status, 422);
    const ok = await chamar("POST", "/totem/login", { matricula: 50, senha: "abc123" });
    assert.equal(ok.status, 200, JSON.stringify(ok.json));
    assert.equal(ok.json.operador.matricula, 50);
    const ini = await chamar("POST", "/compra/iniciar", {});
    assert.equal(ini.status, 200);
    const demo = await chamar("POST", "/compra/pix/demo", {});
    assert.equal(demo.status, 422);
    const cartao = await chamar("POST", "/compra/cartao", { forma: "debito", aprovado: true });
    assert.equal(cartao.status, 422);
  } finally {
    srv.close();
    totem.banco.close();
  }
});

test("loja: caixa, parametros, cancelamento e logout", async () => {
  const pasta = fs.mkdtempSync(path.join(os.tmpdir(), "autosservico-caixa-"));
  fs.mkdirSync(path.join(pasta, "renderer"), { recursive: true });
  fs.mkdirSync(path.join(pasta, "dados"), { recursive: true });
  const cfg = carregar(pasta);
  cfg.pasta = pasta;
  cfg.modo = "loja";
  cfg.serial = "TOTEM-01";
  cfg.conexao = "pdv2030://conectar?url=http://127.0.0.1:9000&numcx=804&numcxfiscal=804&codfilial=8&chave=&sig=teste";
  const totem = new Totem(cfg);
  totem.cargaOk = true;
  totem.banco.db
    .prepare("INSERT OR REPLACE INTO EMPREGADO (CODFUNC, NOME, SENHA, CODVEND, CODSUP, SITUACAO) VALUES (50, 'CAIXA', ?, 1, 1, 'A')")
    .run(hashSenha("TOTEM-01", 50, "ABC123"));
  totem.banco.db
    .prepare("INSERT OR REPLACE INTO EMPREGADO (CODFUNC, NOME, SENHA, CODVEND, CODSUP, SITUACAO) VALUES (9, 'SUPER', ?, 1, 1, 'A')")
    .run(hashSenha("TOTEM-01", 9, "SUP123"));
  totem.banco.db
    .prepare(
      `INSERT INTO PRODUTO (CODPROD, DESCRICAO, ACEITAVENDAFRACAO, PROIBIDAVENDA, NBM, CODCEST, PERPIS, PERCOFINS, GRUPO)
       VALUES (2001, 'Produto teste', 'N', 'N', '22021000', '', 1.65, 7.6, 'Mercearia')`
    )
    .run();
  totem.banco.db
    .prepare(`INSERT INTO EMBALAGEM (CODPROD, CODBARRA, UNIDADE, PVENDA, POFERTA, EXCLUIDO, QTUNIT) VALUES (2001, '789100099001', 'UN', 10, 0, 'N', 1)`)
    .run();
  totem.banco.db.prepare("INSERT INTO ESTOQUE (CODPROD, CODFILIAL, QTESTGER) VALUES (2001, ?, 20)").run(cfg.codFilial);
  totem.banco.db.prepare("INSERT INTO TABPR (CODPROD, NUMREGIAO, CODST) VALUES (2001, ?, 5)").run(cfg.numRegiao);
  const { app } = criarServidor(totem);
  const srv = await ouvir(app, 0);
  const porta = srv.address().port;
  const chamar = async (metodo, caminho, corpo) => {
    const r = await fetch(`http://127.0.0.1:${porta}${caminho}`, {
      method: metodo,
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: corpo ? JSON.stringify(corpo) : undefined,
    });
    const texto = await r.text();
    return { status: r.status, json: texto ? JSON.parse(texto) : {} };
  };
  try {
    const login = await chamar("POST", "/totem/login", { matricula: 50, senha: "abc123" });
    assert.equal(login.status, 200, JSON.stringify(login.json));
    const params = await chamar("GET", "/totem/parametros");
    assert.equal(params.status, 200);
    assert.equal(params.json.cancelarItem, "S");
    const semCaixa = await chamar("PUT", "/totem/parametros", { ociosoSegundos: 45 });
    assert.equal(semCaixa.status, 403);
    const caixaRuim = await chamar("POST", "/totem/caixa/login", { matricula: 50, senha: "errada" });
    assert.equal(caixaRuim.status, 422);
    const caixa = await chamar("POST", "/totem/caixa/login", { matricula: 50, senha: "abc123" });
    assert.equal(caixa.status, 200, JSON.stringify(caixa.json));
    const semGrupo = await chamar("POST", "/totem/carga", {
      grupos: { cliente: false, produto: false, preco: false, empregado: false, planoForma: false, fiscal: false },
    });
    assert.equal(semGrupo.status, 422);
    assert.match(String(semGrupo.json.erro), /grupo/);
    const flagRuim = await chamar("POST", "/totem/carga", { flags: ["ATUALIZA_INVENTADO"] });
    assert.equal(flagRuim.status, 422);
    const gravou = await chamar("PUT", "/totem/parametros", { ociosoSegundos: 45, avisoSegundos: 10, pixTimeoutSegundos: 90, gaiola: 1 });
    assert.equal(gravou.status, 200, JSON.stringify(gravou.json));
    assert.equal(gravou.json.ociosoSegundos, 45);
    await chamar("POST", "/compra/iniciar", {});
    const item = await chamar("POST", "/compra/item", { codigo: "789100099001", qtd: 1 });
    assert.equal(item.status, 200, JSON.stringify(item.json));
    const logoutCedo = await chamar("POST", "/sessao/logout", { senha: "abc123" });
    assert.equal(logoutCedo.status, 409);
    await chamar("POST", "/totem/caixa/sair", {});
    const clienteCancela = await chamar("DELETE", "/compra/item/2001", {});
    assert.equal(clienteCancela.status, 403);
    await chamar("POST", "/totem/caixa/login", { matricula: 50, senha: "abc123" });
    totem.banco.garantirColunaParametro("CANCELARITEM");
    totem.banco.definirParametro("CANCELARITEM", "N");
    totem.banco.garantirColunaParametro("CANCELARVENDA");
    totem.banco.definirParametro("CANCELARVENDA", "N");
    const semSup = await chamar("DELETE", "/compra/item/2001", {});
    assert.equal(semSup.status, 403);
    const senhaRuim = await chamar("DELETE", "/compra/item/2001", { supervisor: { matricula: 9, senha: "errada" } });
    assert.equal(senhaRuim.status, 403);
    assert.equal(senhaRuim.json.erro, "Usuário/Senha não Autorizado");
    const comSup = await chamar("DELETE", "/compra/item/2001", { supervisor: { matricula: 9, senha: "sup123" } });
    assert.equal(comSup.status, 200, JSON.stringify(comSup.json));
    await chamar("POST", "/compra/item", { codigo: "789100099001", qtd: 1 });
    const vendaSemSup = await chamar("DELETE", "/compra/atual", {});
    assert.equal(vendaSemSup.status, 403);
    const venda = await chamar("DELETE", "/compra/atual", { supervisor: { matricula: 9, senha: "sup123" } });
    assert.equal(venda.status, 200, JSON.stringify(venda.json));
    const carga = await chamar("POST", "/totem/carga", { completa: false });
    assert.equal(carga.status, 422);
    const logoutRuim = await chamar("POST", "/sessao/logout", { senha: "errada" });
    assert.equal(logoutRuim.status, 422);
    const logout = await chamar("POST", "/sessao/logout", { senha: "abc123" });
    assert.equal(logout.status, 200, JSON.stringify(logout.json));
    const estado = await chamar("GET", "/totem/estado");
    assert.equal(estado.json.logado, false);
  } finally {
    srv.close();
    totem.banco.close();
  }
});

test("loja sem QR pede a connection string", async () => {
  const pasta = fs.mkdtempSync(path.join(os.tmpdir(), "autosservico-qr-"));
  fs.mkdirSync(path.join(pasta, "renderer"), { recursive: true });
  fs.mkdirSync(path.join(pasta, "dados"), { recursive: true });
  const cfg = carregar(pasta);
  cfg.pasta = pasta;
  cfg.modo = "loja";
  cfg.serial = "TOTEM-01";
  cfg.conexao = "";
  const totem = new Totem(cfg);
  const { app } = criarServidor(totem);
  const srv = await ouvir(app, 0);
  const porta = srv.address().port;
  const chamar = async (metodo, caminho, corpo) => {
    const r = await fetch(`http://127.0.0.1:${porta}${caminho}`, {
      method: metodo,
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: corpo ? JSON.stringify(corpo) : undefined,
    });
    const texto = await r.text();
    return { status: r.status, json: texto ? JSON.parse(texto) : {} };
  };
  try {
    const estado = await chamar("GET", "/totem/estado");
    assert.equal(estado.json.precisaConfigurar, true);
    const login = await chamar("POST", "/totem/login", { matricula: 50, senha: "abc123" });
    assert.equal(login.status, 422);
    assert.match(String(login.json.erro), /QR/);
    const ruim = await chamar("POST", "/totem/configurar", { conexao: "codigo-qualquer", serial: "TOTEM-01" });
    assert.equal(ruim.status, 422);
    assert.match(String(ruim.json.erro), /QR inválido/);
    const preparar = await chamar("POST", "/totem/preparar", {});
    assert.equal(preparar.status, 200);
    assert.equal(preparar.json.precisaConfigurar, true);
  } finally {
    srv.close();
    totem.banco.close();
  }
});

test("padrao nao lista carteira digital e aceita mais de um pagamento", async () => {
  const { chamar, srv, totem } = await subir();
  try {
    const estado = await chamar("GET", "/totem/estado");
    assert.equal(estado.status, 200);
    assert.equal((estado.json.formas || []).some((f) => f.id === "carteira"), false);
    assert.equal((estado.json.formas || []).some((f) => f.id === "pix"), true);

    await chamar("POST", "/compra/iniciar", {});
    const item = await chamar("POST", "/compra/item", { codigo: "789100010100", qtd: 1 });
    assert.equal(item.status, 200, JSON.stringify(item.json));
    const total = item.json.compra.total;
    assert.ok(total > 10);

    const carteira = await chamar("POST", "/compra/pix", { forma: "carteira", valor: 10 });
    assert.equal(carteira.status, 422, JSON.stringify(carteira.json));

    const parcial = await chamar("POST", "/compra/pix", { forma: "pix", valor: 10 });
    assert.equal(parcial.status, 200, JSON.stringify(parcial.json));
    assert.equal(parcial.json.valor, 10);
    const conf = await chamar("POST", "/compra/pix/demo", {});
    assert.equal(conf.status, 200, JSON.stringify(conf.json));
    assert.equal(conf.json.compra.pago, 10);
    assert.equal(conf.json.compra.falta, Math.round((total - 10) * 100) / 100);
    assert.equal(conf.json.compra.pagamentos.length, 1);

    const cedo = await chamar("POST", "/compra/finalizar", {});
    assert.equal(cedo.status, 409);

    const resto = Math.round((total - 10) * 100) / 100;
    const cartao = await chamar("POST", "/compra/cartao", { forma: "debito", aprovado: true, valor: resto });
    assert.equal(cartao.status, 200, JSON.stringify(cartao.json));
    assert.equal(cartao.json.falta, 0);
    assert.equal(cartao.json.pagamentos.length, 2);

    const cupom = await chamar("POST", "/compra/finalizar", {});
    assert.equal(cupom.status, 200, JSON.stringify(cupom.json));
    assert.equal((cupom.json.pagamentos || []).length, 2);
  } finally {
    srv.close();
    totem.banco.close();
  }
});

test("cartao aprovado fecha compra", async () => {
  const { chamar, srv, totem } = await subir();
  try {
    await chamar("POST", "/compra/iniciar", {});
    await chamar("POST", "/compra/item", { codigo: "789100010101", qtd: 1 });
    const cartao = await chamar("POST", "/compra/cartao", { forma: "debito", aprovado: true });
    assert.equal(cartao.status, 200, JSON.stringify(cartao.json));
    const cupom = await chamar("POST", "/compra/finalizar", {});
    assert.equal(cupom.status, 200, JSON.stringify(cupom.json));
    assert.ok(String(cupom.json.cupomCodigo).startsWith("ZN-"));
  } finally {
    srv.close();
    totem.banco.close();
  }
});
