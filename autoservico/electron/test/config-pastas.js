const { test } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("fs");
const os = require("os");
const path = require("path");
const { carregar, caminhoBanco, caminhoRenderer, salvarLocais } = require("../src/config");

test("separa a pasta do programa da pasta de dados do totem instalado", () => {
  const programa = fs.mkdtempSync(path.join(os.tmpdir(), "totem-prog-"));
  const dados = fs.mkdtempSync(path.join(os.tmpdir(), "totem-dados-"));
  const cfg = carregar(programa, dados);
  assert.equal(cfg.pasta, programa);
  assert.equal(cfg.pastaDados, dados);
  assert.equal(caminhoRenderer(cfg), path.join(programa, "renderer"));
  assert.equal(caminhoBanco(cfg), path.join(dados, "dados", "pdv2030.db"));
  cfg.modo = "loja";
  cfg.serial = "TOTEM-02";
  salvarLocais(cfg);
  assert.equal(fs.existsSync(path.join(dados, "autosservico.ini")), true);
  assert.equal(fs.existsSync(path.join(programa, "autosservico.ini")), false);
  const lido = carregar(programa, dados);
  assert.equal(lido.modo, "loja");
  assert.equal(lido.serial, "TOTEM-02");
  assert.equal(lido.listarCarteiraDigital, false);
});
