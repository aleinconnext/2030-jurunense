const crypto = require("crypto");
const { arred } = require("./venda");
const { digitoChave, montarChave, urlQr } = require("./nfce");

const NS_NFE = "http://www.portalfiscal.inf.br/nfe";
const NS_DSIG = "http://www.w3.org/2000/09/xmldsig#";
const C14N = "http://www.w3.org/TR/2001/REC-xml-c14n-20010315";
const JUSTIFICATIVA = "SEM COMUNICACAO COM O SERVIDOR DA LOJA";
const HOMOLOG = "NOTA FISCAL EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL";

function soNumeros(s) {
  return String(s || "").replace(/\D/g, "");
}
function limpar(s) {
  return String(s || "")
    .replace(/[\r\n\t]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}
function esc(s) {
  return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}
function campo(nome, valor) {
  return `<${nome}>${esc(valor)}</${nome}>`;
}
function tPag(p) {
  if (p.forma === "debito") return "04";
  if (p.forma === "credito") return "03";
  if (p.forma === "pix" || p.forma === "carteira") return "17";
  return "99";
}
function dhEmi(quando) {
  const d = quando instanceof Date ? quando : new Date(quando);
  const p = (n) => String(n).padStart(2, "0");
  const tz = -d.getTimezoneOffset();
  const sinal = tz >= 0 ? "+" : "-";
  const abs = Math.abs(tz);
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}${sinal}${p(Math.floor(abs / 60))}:${p(abs % 60)}`;
}

function emitir(emit, cfg, itens, pagamentos, cpf, numero, quando, cert, contingencia, cnf) {
  const tpEmis = contingencia ? "9" : "1";
  const homolog = cfg.tpAmb === "2";
  const dh = dhEmi(quando);
  const aamm = `${String(quando.getFullYear()).slice(-2)}${String(quando.getMonth() + 1).padStart(2, "0")}`;
  let cNf = cnf <= 0 ? (numero % 99999998) + 1 : cnf;
  if (cNf === numero) cNf = (cNf + 1) % 100000000;
  const chave = montarChave(emit.cUF, aamm, emit.cnpj, cfg.serie, numero, tpEmis, cNf);
  const cdv = digitoChave(chave.slice(0, 43));
  const id = `NFe${chave}`;

  let corpo = "";
  corpo += "<ide>";
  corpo += campo("cUF", String(emit.cUF));
  corpo += campo("cNF", String(cNf).padStart(8, "0"));
  corpo += campo("natOp", "VENDA");
  corpo += campo("mod", "65");
  corpo += campo("serie", String(cfg.serie));
  corpo += campo("nNF", String(numero));
  corpo += campo("dhEmi", dh);
  corpo += campo("tpNF", "1");
  corpo += campo("idDest", "1");
  corpo += campo("cMunFG", String(emit.codIbge));
  corpo += campo("tpImp", "4");
  corpo += campo("tpEmis", tpEmis);
  corpo += campo("cDV", String(cdv));
  corpo += campo("tpAmb", cfg.tpAmb);
  corpo += campo("finNFe", "1");
  corpo += campo("indFinal", "1");
  corpo += campo("indPres", "1");
  corpo += campo("procEmi", "0");
  corpo += campo("verProc", limpar(cfg.verProc).slice(0, 20));
  if (contingencia) {
    corpo += campo("dhCont", dh);
    corpo += campo("xJust", JUSTIFICATIVA);
  }
  corpo += "</ide>";

  corpo += "<emit>";
  corpo += campo("CNPJ", soNumeros(emit.cnpj));
  corpo += campo("xNome", limpar(emit.nome).slice(0, 60));
  corpo += campo("xFant", limpar(emit.nome).slice(0, 60));
  corpo += "<enderEmit>";
  corpo += campo("xLgr", limpar(emit.endereco).slice(0, 60));
  corpo += campo("nro", (limpar(emit.numero) || "S/N").slice(0, 60));
  corpo += campo("xBairro", limpar(emit.bairro).slice(0, 60));
  corpo += campo("cMun", String(emit.codIbge));
  corpo += campo("xMun", limpar(emit.cidade).slice(0, 60));
  corpo += campo("UF", emit.uf);
  const cep = soNumeros(emit.cep);
  if (cep) corpo += campo("CEP", cep.padStart(8, "0"));
  corpo += campo("cPais", "1058");
  corpo += campo("xPais", "BRASIL");
  corpo += "</enderEmit>";
  corpo += campo("IE", soNumeros(emit.ie));
  corpo += campo("CRT", emit.crt);
  corpo += "</emit>";

  const doc = soNumeros(cpf);
  if (doc) {
    corpo += "<dest>";
    corpo += campo(doc.length === 14 ? "CNPJ" : "CPF", doc);
    if (homolog) corpo += campo("xNome", "NF-E EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL");
    corpo += campo("indIEDest", "9");
    corpo += "</dest>";
  }

  let vBc = 0;
  let vIcms = 0;
  let vProd = 0;
  let vPis = 0;
  let vCofins = 0;
  let vTrib = 0;
  itens.forEach((it, i) => {
    const p = it.produto;
    const eanN = soNumeros(p.codbarra);
    const ean = [8, 12, 13, 14].includes(eanN.length) ? eanN : "SEM GTIN";
    const cfop = !p.codFiscal || p.codFiscal <= 0 ? 5102 : p.codFiscal;
    const un = limpar(p.unidade).slice(0, 6) || "UN";
    const sit = String(p.sitTribut || "").trim();
    const cst = sit.length >= 2 ? sit.slice(-2) : sit || "00";
    const vlIcms = arred((it.total * p.perIcm) / 100, 2);
    const vlPis = arred((it.total * p.perPis) / 100, 2);
    const vlCof = arred((it.total * p.perCofins) / 100, 2);
    const vlTrib = arred((it.total * p.percTributos) / 100, 2);
    corpo += `<det nItem="${i + 1}"><prod>`;
    corpo += campo("cProd", String(p.codprod));
    corpo += campo("cEAN", ean);
    corpo += campo("xProd", homolog ? HOMOLOG : limpar(p.descricao).slice(0, 120));
    const ncm = soNumeros(p.ncm);
    corpo += campo("NCM", ncm || "00000000");
    corpo += campo("CFOP", String(cfop));
    corpo += campo("uCom", un);
    corpo += campo("qCom", Number(it.qtd).toFixed(4));
    corpo += campo("vUnCom", Number(it.preco).toFixed(4));
    corpo += campo("vProd", Number(it.total).toFixed(2));
    corpo += campo("cEANTrib", ean);
    corpo += campo("uTrib", un);
    corpo += campo("qTrib", Number(it.qtd).toFixed(4));
    corpo += campo("vUnTrib", Number(it.preco).toFixed(4));
    corpo += campo("indTot", "1");
    corpo += "</prod><imposto>";
    corpo += campo("vTotTrib", vlTrib.toFixed(2));
    corpo += "<ICMS>";
    if (emit.crt === "1") {
      corpo += "<ICMSSN102>" + campo("orig", "0") + campo("CSOSN", "102") + "</ICMSSN102>";
    } else if (cst === "00") {
      corpo += "<ICMS00>" + campo("orig", "0") + campo("CST", "00") + campo("modBC", "3");
      corpo += campo("vBC", Number(it.total).toFixed(2)) + campo("pICMS", Number(p.perIcm).toFixed(2));
      corpo += campo("vICMS", vlIcms.toFixed(2)) + "</ICMS00>";
      vBc += it.total;
      vIcms += vlIcms;
    } else if (cst === "60") {
      corpo += "<ICMS60>" + campo("orig", "0") + campo("CST", "60") + "</ICMS60>";
    } else {
      const cst40 = ["40", "41", "50"].includes(cst) ? cst : "40";
      corpo += "<ICMS40>" + campo("orig", "0") + campo("CST", cst40) + "</ICMS40>";
    }
    corpo += "</ICMS><PIS><PISAliq>";
    corpo += campo("CST", "01") + campo("vBC", Number(it.total).toFixed(2));
    corpo += campo("pPIS", Number(p.perPis).toFixed(4)) + campo("vPIS", vlPis.toFixed(2));
    corpo += "</PISAliq></PIS><COFINS><COFINSAliq>";
    corpo += campo("CST", "01") + campo("vBC", Number(it.total).toFixed(2));
    corpo += campo("pCOFINS", Number(p.perCofins).toFixed(4)) + campo("vCOFINS", vlCof.toFixed(2));
    corpo += "</COFINSAliq></COFINS></imposto></det>";
    vProd += it.total;
    vPis += vlPis;
    vCofins += vlCof;
    vTrib += vlTrib;
  });

  const vNf = arred(
    itens.reduce((s, i) => s + i.total, 0),
    2
  );
  corpo += "<total><ICMSTot>";
  corpo += campo("vBC", arred(vBc, 2).toFixed(2)) + campo("vICMS", arred(vIcms, 2).toFixed(2));
  for (const z of ["vICMSDeson", "vFCP", "vBCST", "vST", "vFCPST", "vFCPSTRet"]) corpo += campo(z, "0.00");
  corpo += campo("vProd", arred(vProd, 2).toFixed(2));
  for (const z of ["vFrete", "vSeg", "vDesc", "vII", "vIPI", "vIPIDevol"]) corpo += campo(z, "0.00");
  corpo += campo("vPIS", arred(vPis, 2).toFixed(2)) + campo("vCOFINS", arred(vCofins, 2).toFixed(2));
  corpo += campo("vOutro", "0.00") + campo("vNF", vNf.toFixed(2)) + campo("vTotTrib", arred(vTrib, 2).toFixed(2));
  corpo += "</ICMSTot></total>";
  corpo += "<transp>" + campo("modFrete", "9") + "</transp>";
  corpo += "<pag>";
  for (const pg of pagamentos) {
    const tp = tPag(pg);
    corpo += "<detPag>";
    corpo += campo("tPag", tp) + campo("vPag", Number(pg.valor).toFixed(2));
    if (["03", "04", "17"].includes(tp)) {
      corpo += "<card>" + campo("tpIntegra", "2");
      if (pg.autorizacao) corpo += campo("cAut", limpar(pg.autorizacao).slice(0, 20));
      corpo += "</card>";
    }
    corpo += "</detPag>";
  }
  corpo += "</pag>";
  if (contingencia) {
    corpo += "<infAdic>" + campo("infCpl", "EMITIDA EM CONTINGENCIA - PENDENTE DE AUTORIZACAO") + "</infAdic>";
  }

  const atributos = ` Id="${id}" versao="4.00"`;
  const inf = `<infNFe xmlns="${NS_NFE}"${atributos}>${corpo}</infNFe>`;
  const digestBytes = crypto.createHash("sha1").update(inf, "utf8").digest();
  const digestB64 = digestBytes.toString("base64");
  const digestHex = digestBytes.toString("hex").toUpperCase();
  const signedSemNs =
    `<CanonicalizationMethod Algorithm="${C14N}"></CanonicalizationMethod>` +
    `<SignatureMethod Algorithm="${NS_DSIG}rsa-sha1"></SignatureMethod>` +
    `<Reference URI="#${id}"><Transforms>` +
    `<Transform Algorithm="${NS_DSIG}enveloped-signature"></Transform>` +
    `<Transform Algorithm="${C14N}"></Transform></Transforms>` +
    `<DigestMethod Algorithm="${NS_DSIG}sha1"></DigestMethod>` +
    `<DigestValue>${digestB64}</DigestValue></Reference>`;
  const signedCanon = `<SignedInfo xmlns="${NS_DSIG}">${signedSemNs}</SignedInfo>`;
  const assinatura = cert.assinar(Buffer.from(signedCanon, "utf8")).toString("base64");
  const dia = String(quando.getDate()).padStart(2, "0");
  const qr = urlQr(cfg.urlQr, chave, cfg.tpAmb, cfg.idCsc, cfg.csc, dia, vNf, digestHex, emit.cUF);
  const certB64 = Buffer.from(cert.der).toString("base64");
  const xml =
    `<?xml version="1.0" encoding="UTF-8"?>` +
    `<NFe xmlns="${NS_NFE}"><infNFe${atributos}>${corpo}</infNFe>` +
    `<infNFeSupl><qrCode><![CDATA[${qr}]]></qrCode><urlChave>${esc(cfg.urlChave)}</urlChave></infNFeSupl>` +
    `<Signature xmlns="${NS_DSIG}"><SignedInfo>${signedSemNs}</SignedInfo>` +
    `<SignatureValue>${assinatura}</SignatureValue>` +
    `<KeyInfo><X509Data><X509Certificate>${certB64}</X509Certificate></X509Data></KeyInfo>` +
    `</Signature></NFe>`;
  return { chave, digest: digestB64, qr, xml, tpEmis };
}

module.exports = { emitir };
