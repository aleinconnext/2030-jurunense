const { test } = require("node:test");
const assert = require("node:assert/strict");
const { arred, cpfValido } = require("../src/venda");
const { montarChave, digitoChave } = require("../src/nfce");
const { codigoCupom, parseCupom } = require("../src/gaiola");

test("arredondamento e CPF", () => {
  assert.equal(arred(1.006, 2), 1.01);
  assert.equal(arred(8.4, 2), 8.4);
  assert.equal(cpfValido("52998224725"), true);
  assert.equal(cpfValido("11111111111"), false);
});

test("chave NFC-e com digito", () => {
  const chave = montarChave(15, "2612", "00000000000000", 804, 1, "9", 2);
  assert.equal(chave.length, 44);
  assert.equal(Number(chave[43]), digitoChave(chave.slice(0, 43)));
});

test("cupom da gaiola", () => {
  const codigo = codigoCupom("8", 1, "BCFA8F0C");
  assert.equal(codigo, "ZN-8-000001-BCFA8F0C");
  const p = parseCupom(codigo);
  assert.equal(p.filial, "8");
  assert.equal(p.numero, 1);
  assert.equal(p.token, "BCFA8F0C");
});
