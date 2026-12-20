const { regra } = require("./erro");

function codigoCupom(filial, numero, token) {
  return `ZN-${String(filial).trim()}-${String(numero).padStart(6, "0")}-${token}`;
}

function parseCupom(codigo) {
  const c = String(codigo || "").trim().toUpperCase();
  const partes = c.split("-");
  if (partes.length !== 4 || partes[0] !== "ZN") {
    throw regra("Cupom inválido. Passe o código impresso no cupom.");
  }
  const numero = Number(partes[2]);
  if (!Number.isFinite(numero)) throw regra("Cupom inválido. Passe o código impresso no cupom.");
  return { filial: partes[1], numero, token: partes[3] };
}

module.exports = { codigoCupom, parseCupom };
