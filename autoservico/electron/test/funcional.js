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
