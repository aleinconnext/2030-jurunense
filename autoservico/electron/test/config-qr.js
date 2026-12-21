const { test } = require("node:test");
const assert = require("node:assert/strict");
const { parse, basesParaTentar } = require("../src/config-qr");

test("le a connection string do QR", () => {
  const q = parse(
    "pdv2030://conectar?url=http%3A%2F%2F10.1.119.21%3A9000&numcx=801&numcxfiscal=801&codfilial=8&chave=&sig=abc123def4567890"
  );
  assert.ok(q);
  assert.equal(q.url, "http://10.1.119.21:9000");
  assert.equal(q.numCx, 801);
  assert.equal(q.numCxFiscal, 801);
  assert.equal(q.codFilial, "8");
  assert.equal(q.sig, "abc123def4567890");
});

test("le o formato antigo e o JSON", () => {
  const pipe = parse("PDV2030|1|http://10.1.119.21:9000|801|801|8||abc123def4567890");
  assert.ok(pipe);
  assert.equal(pipe.numCx, 801);
  const json = parse('{"v":1,"url":"http://loja:9000","numcx":803,"numcxfiscal":803,"codfilial":"8","chave":"x","sig":"s"}');
  assert.ok(json);
  assert.equal(json.numCx, 803);
  assert.equal(json.chave, "x");
});

test("recusa texto que nao e QR de configuracao", () => {
  assert.equal(parse("codigo-de-barras-qualquer"), null);
  assert.equal(parse("PDV2030|2|http://x|1|1|8||sig"), null);
});

test("tira quebra de linha da connection string colada", () => {
  const q = parse(
    "pdv2030://conectar?\r\nurl=http%3A%2F%2F10.1.119.21%3A9000&numcx=801\n&numcxfiscal=801&codfilial=8&chave=&sig=abc123def4567890\n"
  );
  assert.ok(q);
  assert.equal(q.conexao.includes("\n"), false);
  assert.equal(q.sig, "abc123def4567890");
  assert.equal(q.url, "http://10.1.119.21:9000");
});

test("tenta localhost se o IP do QR nao for o desta maquina", () => {
  const bases = basesParaTentar("http://192.168.15.11:9000", "http://127.0.0.1:9000");
  assert.deepEqual(bases, ["http://192.168.15.11:9000", "http://127.0.0.1:9000"]);
});
