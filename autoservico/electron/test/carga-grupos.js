const { test } = require("node:test");
const assert = require("node:assert/strict");
const { flagsDosGrupos, pedidoCarga } = require("../src/carga-grupos");

test("carga seletiva monta os mesmos flags do POS Android", () => {
  const r = flagsDosGrupos({
    cliente: true,
    produto: true,
    preco: true,
    empregado: true,
    planoForma: true,
    fiscal: true,
  });
  assert.equal(r.completa, false);
  assert.deepEqual(r.flags, [
    "ATUALIZACLIENTE",
    "ATUALIZAPRODUTO",
    "ATUALIZAPRECOREGIAO",
    "ATUALIZAPRECOEMBALAGEM",
    "ATUALIZACESTABASICA",
    "ATUALIZAEMPREGADO",
    "ATUALIZAPLANO",
    "ATUALIZAFORMAPG",
    "ATUALIZAPCCOMISSAOPLPAG",
    "ATUALIZAPCCOMISSAOUSUR",
    "ATUALIZALAYOUT",
    "ATUALIZASETOR",
    "ATUALIZATRIBUTACAO",
    "ATUALIZACFO",
  ]);
});

test("carga completa nao manda flags", () => {
  const r = pedidoCarga({ completa: true, grupos: { cliente: true } });
  assert.equal(r.completa, true);
  assert.deepEqual(r.flags, []);
});

test("carga seletiva de um grupo manda so os flags daquele grupo", () => {
  const r = pedidoCarga({
    completa: false,
    grupos: { cliente: false, produto: true, preco: false, empregado: false, planoForma: false, fiscal: false },
  });
  assert.equal(r.seletiva, true);
  assert.equal(r.completa, false);
  assert.deepEqual(r.flags, ["ATUALIZAPRODUTO"]);
});

test("carga do dia nao e seletiva", () => {
  const r = pedidoCarga({ completa: false });
  assert.equal(r.seletiva, false);
  assert.deepEqual(r.flags, []);
});

test("recusa flag que o POS nao usa", () => {
  assert.throws(() => pedidoCarga({ flags: ["ATUALIZA_INVENTADO"] }), /inválido/);
});
