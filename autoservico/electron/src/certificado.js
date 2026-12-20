const forge = require("node-forge");
const { ErroTotem } = require("./erro");

function abrir(pfxBase64, senha) {
  let der;
  try {
    der = Buffer.from(String(pfxBase64).trim(), "base64");
  } catch (e) {
    throw new ErroTotem(422, `Certificado A1 inválido: ${e.message}`);
  }
  let p12;
  try {
    const asn1 = forge.asn1.fromDer(forge.util.createBuffer(der.toString("binary")));
    p12 = forge.pkcs12.pkcs12FromAsn1(asn1, false, senha || "");
  } catch (e) {
    throw new ErroTotem(422, `Senha do certificado A1 recusada: ${e.message}`);
  }
  let chave = null;
  let cert = null;
  const bagsChave = p12.getBags({ bagType: forge.pki.oids.pkcs8ShroudedKeyBag })[forge.pki.oids.pkcs8ShroudedKeyBag] || [];
  const bagsChave2 = p12.getBags({ bagType: forge.pki.oids.keyBag })[forge.pki.oids.keyBag] || [];
  const bagsCert = p12.getBags({ bagType: forge.pki.oids.certBag })[forge.pki.oids.certBag] || [];
  for (const b of [...bagsChave, ...bagsChave2]) {
    if (b.key) {
      chave = b.key;
      break;
    }
  }
  for (const b of bagsCert) {
    if (b.cert) {
      cert = b.cert;
      break;
    }
  }
  if (!chave) throw new ErroTotem(422, "O A1 não tem chave privada RSA.");
  if (!cert) throw new ErroTotem(422, "O A1 não tem o certificado X.509.");
  const derCert = Buffer.from(forge.asn1.toDer(forge.pki.certificateToAsn1(cert)).getBytes(), "binary");
  return {
    chave,
    der: derCert,
    assinar(dados) {
      const md = forge.md.sha1.create();
      md.update(Buffer.from(dados).toString("binary"));
      return Buffer.from(chave.sign(md), "binary");
    },
  };
}

module.exports = { abrir };
