/**
 * QR de configuração gerado pela API Delphi em /setup.
 * Connection string: pdv2030://conectar?url=...&numcx=...&numcxfiscal=...&codfilial=...&chave=...&sig=...
 * Também aceita o formato antigo PDV2030|1|... e o JSON do caixa.
 */

function limpar(texto) {
  return String(texto || "")
    .replace(/^\uFEFF/, "")
    .trim();
}

/** Tira quebra de linha e espaço da connection string colada ou lida pelo scanner. */
function limparConexao(texto) {
  const t = limpar(texto);
  if (!t || t.startsWith("{")) return t;
  return t.replace(/\s+/g, "");
}

function basesParaTentar(urlQr, urlIni) {
  const lista = [];
  const add = (u) => {
    const base = String(u || "").replace(/\/+$/, "");
    if (base && !lista.includes(base)) lista.push(base);
  };
  add(urlQr);
  try {
    const u = new URL(urlQr);
    if (u.hostname !== "127.0.0.1" && u.hostname !== "localhost") {
      add(`${u.protocol}//127.0.0.1${u.port ? `:${u.port}` : ""}`);
    }
  } catch (_) {}
  add(urlIni);
  return lista;
}

function queryCampo(query, nome) {
  for (const par of String(query || "").split("&")) {
    const i = par.indexOf("=");
    if (i <= 0) continue;
    if (par.slice(0, i).toLowerCase() !== String(nome).toLowerCase()) continue;
    const bruto = par.slice(i + 1);
    try {
      return decodeURIComponent(bruto.replace(/\+/g, "%20")).trim();
    } catch (_) {
      return bruto.trim();
    }
  }
  return "";
}

function montar(url, numCx, numCxFiscal, codFilial, chave, sig, conexao) {
  if (!url || !(numCx > 0) || !(numCxFiscal > 0) || !codFilial) return null;
  return {
    url: String(url).replace(/\/+$/, ""),
    numCx,
    numCxFiscal,
    codFilial: String(codFilial),
    chave: String(chave || ""),
    sig: String(sig || ""),
    conexao: String(conexao || ""),
  };
}

function parseConexao(texto) {
  const t = limpar(texto);
  let query = "";
  if (t.includes("?")) query = t.slice(t.indexOf("?") + 1);
  else if (t.includes("numcx=") && t.includes("sig=")) query = t;
  else return null;
  const baixo = t.toLowerCase();
  if (!baixo.startsWith("pdv2030:") && !(t.includes("numcx=") && t.includes("sig="))) return null;
  const url = queryCampo(query, "url");
  const numCx = Number(queryCampo(query, "numcx")) || 0;
  const numCxFiscal = Number(queryCampo(query, "numcxfiscal")) || 0;
  const filial = queryCampo(query, "codfilial");
  const sig = queryCampo(query, "sig");
  if (!url || numCx <= 0 || numCxFiscal <= 0 || !filial || !sig) return null;
  return montar(url, numCx, numCxFiscal, filial, queryCampo(query, "chave"), sig, limparConexao(texto));
}

function parseJson(texto) {
  let o;
  try {
    o = JSON.parse(texto);
  } catch (_) {
    return null;
  }
  if (!o || typeof o !== "object") return null;
  if (o.texto && o.numcx == null) return parse(o.texto);
  if (Number(o.v) !== 1 && o.numcx == null) return null;
  return montar(o.url, Number(o.numcx) || 0, Number(o.numcxfiscal) || 0, String(o.codfilial || "").trim(), o.chave, o.sig, texto);
}

function parsePipe(texto) {
  const p = String(texto).split("|");
  if (p.length < 8 || p[0].toUpperCase() !== "PDV2030" || p[1] !== "1") return null;
  const url = String(p[2] || "").trim();
  if (!url || url.includes("|")) return null;
  return montar(url, Number(p[3]) || 0, Number(p[4]) || 0, String(p[5] || "").trim(), p[6], p[7], texto);
}

function parse(texto) {
  const t = limparConexao(texto);
  if (!t) return null;
  const conexao = parseConexao(t);
  if (conexao) return conexao;
  if (t.startsWith("{")) return parseJson(limpar(texto));
  return parsePipe(t);
}

module.exports = { parse, limpar, limparConexao, basesParaTentar };
