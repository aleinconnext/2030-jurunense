const crypto = require("crypto");

function digitoChave(chave43) {
  let soma = 0;
  let peso = 2;
  for (let i = chave43.length - 1; i >= 0; i--) {
    soma += Number(chave43[i] || 0) * peso;
    peso = peso === 9 ? 2 : peso + 1;
  }
  const r = 11 - (soma % 11);
  return r >= 10 ? 0 : r;
}

function montarChave(cuf, aamm, cnpj, serie, numero, tpEmis, cnf) {
  let doc = String(cnpj).replace(/\D/g, "");
  while (doc.length < 14) doc = "0" + doc;
  const chave43 =
    String(cuf).padStart(2, "0") +
    aamm +
    doc.slice(0, 14) +
    "65" +
    String(serie).padStart(3, "0") +
    String(numero).padStart(9, "0") +
    tpEmis +
    String(cnf).padStart(8, "0");
  return chave43 + String(digitoChave(chave43));
}

function urlQr(urlBase, chave, tpAmb, idCsc, csc, dia, vNf, digest, cuf) {
  const id = String(Number(String(idCsc).trim()) || 0);
  let digVal = Buffer.from(digest, "utf8").toString("hex").toUpperCase();
  if ([35, 41, 50].includes(Number(cuf))) digVal = digVal.toLowerCase();
  let entrada = `${chave}|2|${tpAmb}|`;
  if (chave.length === 44 && chave[34] === "9") {
    entrada += `${dia}|${Number(vNf).toFixed(2)}|${digVal}|`;
  }
  const hash = crypto.createHash("sha1").update(`${entrada}${id}${csc}`, "utf8").digest("hex").toUpperCase();
  const base = urlBase.includes("?p=") ? urlBase : `${urlBase}?p=`;
  return `${base}${entrada}${id}|${hash}`;
}

module.exports = { digitoChave, montarChave, urlQr };
