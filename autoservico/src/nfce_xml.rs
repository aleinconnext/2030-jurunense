use crate::certificado::CertificadoA1;
use crate::erro::{ErroTotem, Resultado};
use crate::nfce::{digito_chave, montar_chave, url_qr};
use crate::venda::{arred, Item, Pagamento};
use base64::Engine;
use chrono::{DateTime, Local};
use sha1::{Digest, Sha1};

const NS_NFE: &str = "http://www.portalfiscal.inf.br/nfe";
const NS_DSIG: &str = "http://www.w3.org/2000/09/xmldsig#";
const C14N: &str = "http://www.w3.org/TR/2001/REC-xml-c14n-20010315";
const JUSTIFICATIVA: &str = "SEM COMUNICACAO COM O SERVIDOR DA LOJA";
const HOMOLOG: &str = "NOTA FISCAL EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL";

#[derive(Clone, Debug)]
pub struct Emitente {
    pub cnpj: String,
    pub ie: String,
    pub nome: String,
    pub endereco: String,
    pub numero: String,
    pub bairro: String,
    pub cidade: String,
    pub cod_ibge: i64,
    pub uf: String,
    pub cuf: u8,
    pub cep: String,
    pub fone: String,
    pub crt: String,
}

#[derive(Clone, Debug)]
pub struct ConfigNfce {
    pub tp_amb: String,
    pub serie: i64,
    pub ver_proc: String,
    pub id_csc: String,
    pub csc: String,
    pub url_qr: String,
    pub url_chave: String,
}

pub struct NfceEmitida {
    pub chave: String,
    pub digest: String,
    pub qr: String,
    pub xml: String,
    pub tp_emis: String,
}

fn so_numeros(s: &str) -> String {
    s.chars().filter(|c| c.is_ascii_digit()).collect()
}

fn limpar(s: &str) -> String {
    s.replace(['\r', '\n', '\t'], " ")
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
}

fn esc(s: &str) -> String {
    s.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;")
}

fn campo(nome: &str, valor: &str) -> String {
    format!("<{nome}>{}</{nome}>", esc(valor))
}

fn t_pag(p: &Pagamento) -> &'static str {
    match p.forma.as_str() {
        "debito" => "04",
        "credito" => "03",
        "pix" | "carteira" => "17",
        _ => "99",
    }
}

/// Monta e assina a NFC-e 4.00 no mesmo desenho do POS (normal ou contingência).
pub fn emitir(
    emit: &Emitente,
    cfg: &ConfigNfce,
    itens: &[Item],
    pagamentos: &[Pagamento],
    cpf: Option<&str>,
    numero: i64,
    quando: DateTime<Local>,
    cert: &CertificadoA1,
    contingencia: bool,
    cnf: i64,
) -> Resultado<NfceEmitida> {
    let tp_emis = if contingencia { "9" } else { "1" };
    let homolog = cfg.tp_amb == "2";
    let dh = quando.format("%Y-%m-%dT%H:%M:%S%:z").to_string();
    let aamm = quando.format("%y%m").to_string();
    let mut c_nf = if cnf <= 0 { (numero % 99_999_998) + 1 } else { cnf };
    if c_nf == numero {
        c_nf = (c_nf + 1) % 100_000_000;
    }
    let chave = montar_chave(emit.cuf, &aamm, &emit.cnpj, cfg.serie, numero, tp_emis, c_nf);
    let cdv = digito_chave(&chave[..43]);
    let id = format!("NFe{chave}");

    let mut corpo = String::new();
    corpo.push_str("<ide>");
    corpo.push_str(&campo("cUF", &emit.cuf.to_string()));
    corpo.push_str(&campo("cNF", &format!("{c_nf:08}")));
    corpo.push_str(&campo("natOp", "VENDA"));
    corpo.push_str(&campo("mod", "65"));
    corpo.push_str(&campo("serie", &cfg.serie.to_string()));
    corpo.push_str(&campo("nNF", &numero.to_string()));
    corpo.push_str(&campo("dhEmi", &dh));
    corpo.push_str(&campo("tpNF", "1"));
    corpo.push_str(&campo("idDest", "1"));
    corpo.push_str(&campo("cMunFG", &emit.cod_ibge.to_string()));
    corpo.push_str(&campo("tpImp", "4"));
    corpo.push_str(&campo("tpEmis", tp_emis));
    corpo.push_str(&campo("cDV", &cdv.to_string()));
    corpo.push_str(&campo("tpAmb", &cfg.tp_amb));
    corpo.push_str(&campo("finNFe", "1"));
    corpo.push_str(&campo("indFinal", "1"));
    corpo.push_str(&campo("indPres", "1"));
    corpo.push_str(&campo("procEmi", "0"));
    corpo.push_str(&campo("verProc", &limpar(&cfg.ver_proc).chars().take(20).collect::<String>()));
    if contingencia {
        corpo.push_str(&campo("dhCont", &dh));
        corpo.push_str(&campo("xJust", JUSTIFICATIVA));
    }
    corpo.push_str("</ide>");

    corpo.push_str("<emit>");
    corpo.push_str(&campo("CNPJ", &so_numeros(&emit.cnpj)));
    corpo.push_str(&campo("xNome", &limpar(&emit.nome).chars().take(60).collect::<String>()));
    corpo.push_str(&campo("xFant", &limpar(&emit.nome).chars().take(60).collect::<String>()));
    corpo.push_str("<enderEmit>");
    corpo.push_str(&campo("xLgr", &limpar(&emit.endereco).chars().take(60).collect::<String>()));
    let nro = {
        let n = limpar(&emit.numero);
        if n.is_empty() { "S/N".to_string() } else { n.chars().take(60).collect::<String>() }
    };
    corpo.push_str(&campo("nro", &nro));
    corpo.push_str(&campo("xBairro", &limpar(&emit.bairro).chars().take(60).collect::<String>()));
    corpo.push_str(&campo("cMun", &emit.cod_ibge.to_string()));
    corpo.push_str(&campo("xMun", &limpar(&emit.cidade).chars().take(60).collect::<String>()));
    corpo.push_str(&campo("UF", &emit.uf));
    let cep = so_numeros(&emit.cep);
    if !cep.is_empty() {
        corpo.push_str(&campo("CEP", &format!("{cep:0>8}")));
    }
    corpo.push_str(&campo("cPais", "1058"));
    corpo.push_str(&campo("xPais", "BRASIL"));
    corpo.push_str("</enderEmit>");
    corpo.push_str(&campo("IE", &so_numeros(&emit.ie)));
    corpo.push_str(&campo("CRT", &emit.crt));
    corpo.push_str("</emit>");

    if let Some(doc) = cpf {
        let d = so_numeros(doc);
        if !d.is_empty() {
            corpo.push_str("<dest>");
            if d.len() == 14 {
                corpo.push_str(&campo("CNPJ", &d));
            } else {
                corpo.push_str(&campo("CPF", &d));
            }
            if homolog {
                corpo.push_str(&campo("xNome", "NF-E EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL"));
            }
            corpo.push_str(&campo("indIEDest", "9"));
            corpo.push_str("</dest>");
        }
    }

    let mut v_bc = 0.0;
    let mut v_icms = 0.0;
    let mut v_prod = 0.0;
    let mut v_pis = 0.0;
    let mut v_cofins = 0.0;
    let mut v_trib = 0.0;
    for (i, it) in itens.iter().enumerate() {
        let p = &it.produto;
        let ean_n = so_numeros(&p.codbarra);
        let ean = if [8, 12, 13, 14].contains(&ean_n.len()) {
            ean_n
        } else {
            "SEM GTIN".into()
        };
        let cfop = if p.cod_fiscal <= 0 { 5102 } else { p.cod_fiscal };
        let un = {
            let u = limpar(&p.unidade);
            if u.is_empty() { "UN".to_string() } else { u.chars().take(6).collect::<String>() }
        };
        let cst = {
            let s = p.sit_tribut.trim();
            if s.len() >= 2 { s[s.len() - 2..].to_string() } else if s.is_empty() { "00".into() } else { s.to_string() }
        };
        let vl_icms = arred(it.total * p.per_icm / 100.0, 2);
        let vl_pis = arred(it.total * p.per_pis / 100.0, 2);
        let vl_cof = arred(it.total * p.per_cofins / 100.0, 2);
        let vl_trib = arred(it.total * p.perc_tributos / 100.0, 2);
        corpo.push_str(&format!("<det nItem=\"{}\">", i + 1));
        corpo.push_str("<prod>");
        corpo.push_str(&campo("cProd", &p.codprod.to_string()));
        corpo.push_str(&campo("cEAN", &ean));
        let xprod = if homolog {
            HOMOLOG.to_string()
        } else {
            limpar(&p.descricao).chars().take(120).collect()
        };
        corpo.push_str(&campo("xProd", &xprod));
        let ncm = so_numeros(&p.ncm);
        corpo.push_str(&campo("NCM", if ncm.is_empty() { "00000000" } else { &ncm }));
        corpo.push_str(&campo("CFOP", &cfop.to_string()));
        corpo.push_str(&campo("uCom", &un));
        corpo.push_str(&campo("qCom", &format!("{:.4}", it.qtd)));
        corpo.push_str(&campo("vUnCom", &format!("{:.4}", it.preco)));
        corpo.push_str(&campo("vProd", &format!("{:.2}", it.total)));
        corpo.push_str(&campo("cEANTrib", &ean));
        corpo.push_str(&campo("uTrib", &un));
        corpo.push_str(&campo("qTrib", &format!("{:.4}", it.qtd)));
        corpo.push_str(&campo("vUnTrib", &format!("{:.4}", it.preco)));
        corpo.push_str(&campo("indTot", "1"));
        corpo.push_str("</prod><imposto>");
        corpo.push_str(&campo("vTotTrib", &format!("{:.2}", vl_trib)));
        corpo.push_str("<ICMS>");
        if emit.crt == "1" {
            corpo.push_str("<ICMSSN102>");
            corpo.push_str(&campo("orig", "0"));
            corpo.push_str(&campo("CSOSN", "102"));
            corpo.push_str("</ICMSSN102>");
        } else if cst == "00" {
            corpo.push_str("<ICMS00>");
            corpo.push_str(&campo("orig", "0"));
            corpo.push_str(&campo("CST", "00"));
            corpo.push_str(&campo("modBC", "3"));
            corpo.push_str(&campo("vBC", &format!("{:.2}", it.total)));
            corpo.push_str(&campo("pICMS", &format!("{:.2}", p.per_icm)));
            corpo.push_str(&campo("vICMS", &format!("{:.2}", vl_icms)));
            corpo.push_str("</ICMS00>");
            v_bc += it.total;
            v_icms += vl_icms;
        } else if cst == "60" {
            corpo.push_str("<ICMS60>");
            corpo.push_str(&campo("orig", "0"));
            corpo.push_str(&campo("CST", "60"));
            corpo.push_str("</ICMS60>");
        } else {
            corpo.push_str("<ICMS40>");
            corpo.push_str(&campo("orig", "0"));
            corpo.push_str(&campo("CST", if ["40", "41", "50"].contains(&cst.as_str()) { &cst } else { "40" }));
            corpo.push_str("</ICMS40>");
        }
        corpo.push_str("</ICMS><PIS><PISAliq>");
        corpo.push_str(&campo("CST", "01"));
        corpo.push_str(&campo("vBC", &format!("{:.2}", it.total)));
        corpo.push_str(&campo("pPIS", &format!("{:.4}", p.per_pis)));
        corpo.push_str(&campo("vPIS", &format!("{:.2}", vl_pis)));
        corpo.push_str("</PISAliq></PIS><COFINS><COFINSAliq>");
        corpo.push_str(&campo("CST", "01"));
        corpo.push_str(&campo("vBC", &format!("{:.2}", it.total)));
        corpo.push_str(&campo("pCOFINS", &format!("{:.4}", p.per_cofins)));
        corpo.push_str(&campo("vCOFINS", &format!("{:.2}", vl_cof)));
        corpo.push_str("</COFINSAliq></COFINS></imposto></det>");
        v_prod += it.total;
        v_pis += vl_pis;
        v_cofins += vl_cof;
        v_trib += vl_trib;
    }

    let v_nf = arred(itens.iter().map(|i| i.total).sum(), 2);
    corpo.push_str("<total><ICMSTot>");
    corpo.push_str(&campo("vBC", &format!("{:.2}", arred(v_bc, 2))));
    corpo.push_str(&campo("vICMS", &format!("{:.2}", arred(v_icms, 2))));
    for z in ["vICMSDeson", "vFCP", "vBCST", "vST", "vFCPST", "vFCPSTRet"] {
        corpo.push_str(&campo(z, "0.00"));
    }
    corpo.push_str(&campo("vProd", &format!("{:.2}", arred(v_prod, 2))));
    for z in ["vFrete", "vSeg", "vDesc", "vII", "vIPI", "vIPIDevol"] {
        corpo.push_str(&campo(z, "0.00"));
    }
    corpo.push_str(&campo("vPIS", &format!("{:.2}", arred(v_pis, 2))));
    corpo.push_str(&campo("vCOFINS", &format!("{:.2}", arred(v_cofins, 2))));
    corpo.push_str(&campo("vOutro", "0.00"));
    corpo.push_str(&campo("vNF", &format!("{:.2}", v_nf)));
    corpo.push_str(&campo("vTotTrib", &format!("{:.2}", arred(v_trib, 2))));
    corpo.push_str("</ICMSTot></total>");
    corpo.push_str("<transp>");
    corpo.push_str(&campo("modFrete", "9"));
    corpo.push_str("</transp><pag>");
    for pg in pagamentos {
        let tp = t_pag(pg);
        corpo.push_str("<detPag>");
        corpo.push_str(&campo("tPag", tp));
        corpo.push_str(&campo("vPag", &format!("{:.2}", pg.valor)));
        if ["03", "04", "17"].contains(&tp) {
            corpo.push_str("<card>");
            corpo.push_str(&campo("tpIntegra", "2"));
            if !pg.autorizacao.is_empty() {
                corpo.push_str(&campo("cAut", &limpar(&pg.autorizacao).chars().take(20).collect::<String>()));
            }
            corpo.push_str("</card>");
        }
        corpo.push_str("</detPag>");
    }
    corpo.push_str("</pag>");
    if contingencia {
        corpo.push_str("<infAdic>");
        corpo.push_str(&campo("infCpl", "EMITIDA EM CONTINGENCIA - PENDENTE DE AUTORIZACAO"));
        corpo.push_str("</infAdic>");
    }

    let atributos = format!(" Id=\"{id}\" versao=\"4.00\"");
    let inf = format!("<infNFe xmlns=\"{NS_NFE}\"{atributos}>{corpo}</infNFe>");
    let digest_bytes = Sha1::digest(inf.as_bytes());
    let digest_b64 = base64::engine::general_purpose::STANDARD.encode(digest_bytes);
    let digest_hex = hex::encode_upper(digest_bytes);

    let signed_sem_ns = format!(
        "<CanonicalizationMethod Algorithm=\"{C14N}\"></CanonicalizationMethod>\
         <SignatureMethod Algorithm=\"{NS_DSIG}rsa-sha1\"></SignatureMethod>\
         <Reference URI=\"#{id}\"><Transforms>\
         <Transform Algorithm=\"{NS_DSIG}enveloped-signature\"></Transform>\
         <Transform Algorithm=\"{C14N}\"></Transform></Transforms>\
         <DigestMethod Algorithm=\"{NS_DSIG}sha1\"></DigestMethod>\
         <DigestValue>{digest_b64}</DigestValue></Reference>"
    );
    let signed_canon = format!("<SignedInfo xmlns=\"{NS_DSIG}\">{signed_sem_ns}</SignedInfo>");
    let assinatura = base64::engine::general_purpose::STANDARD.encode(cert.assinar(signed_canon.as_bytes())?);
    let qr = url_qr(
        &cfg.url_qr,
        &chave,
        &cfg.tp_amb,
        &cfg.id_csc,
        &cfg.csc,
        &quando.format("%d").to_string(),
        v_nf,
        &digest_hex,
        emit.cuf,
    );
    let cert_b64 = base64::engine::general_purpose::STANDARD.encode(&cert.der);
    let xml = format!(
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\
         <NFe xmlns=\"{NS_NFE}\"><infNFe{atributos}>{corpo}</infNFe>\
         <infNFeSupl><qrCode><![CDATA[{qr}]]></qrCode><urlChave>{}</urlChave></infNFeSupl>\
         <Signature xmlns=\"{NS_DSIG}\"><SignedInfo>{signed_sem_ns}</SignedInfo>\
         <SignatureValue>{assinatura}</SignatureValue>\
         <KeyInfo><X509Data><X509Certificate>{cert_b64}</X509Certificate></X509Data></KeyInfo>\
         </Signature></NFe>",
        esc(&cfg.url_chave)
    );
    if xml.is_empty() {
        return Err(ErroTotem::novo(500, "Não foi possível montar a NFC-e."));
    }
    Ok(NfceEmitida {
        chave,
        digest: digest_b64,
        qr,
        xml,
        tp_emis: tp_emis.into(),
    })
}
