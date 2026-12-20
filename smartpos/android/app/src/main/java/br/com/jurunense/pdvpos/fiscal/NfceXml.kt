package br.com.jurunense.pdvpos.fiscal

import java.security.MessageDigest
import java.text.Normalizer
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.Random

/**
 * NFC-e modelo 65, layout 4.00, montada e assinada no POS: normal (tpEmis 1, o servidor transmite na
 * hora pelo /nfce/autorizar) ou em contingência off-line (tpEmis 9, quando a SEFAZ ou o servidor não
 * respondem).
 *
 * O conteúdo segue o TServicoNFCe.MontarNota do PDV Delphi (src/servicos/uPDV.Servico.NFCe.pas).
 * O XML já sai na forma canônica (C14N 1.0: sem espaços entre as tags, sem tag vazia "/>", atributos em
 * ordem), então o DigestValue é o SHA-1 do próprio texto do infNFe. O servidor transmite este XML como
 * está (sem regerar), para o QR Code impresso continuar valendo.
 */

data class Emitente(
    val cnpj: String, val ie: String, val nome: String,
    val endereco: String, val numero: String, val bairro: String, val cidade: String,
    val codIbge: Int, val uf: String, val cUF: Int, val cep: String, val fone: String, val crt: String,
)

data class ConfigNfce(
    val tpAmb: String,            // 1 produção, 2 homologação
    val serie: Int,
    val verProc: String,
    val idCSC: String,
    val csc: String,
    val urlQrCode: String,
    val urlChave: String,
    val vinculaPagtoNFe: Boolean = false,
)

/** Quem assina: certificado A1 (Android Keystore) no POS. */
interface Assinador {
    /** RSA-SHA1 (PKCS#1 v1.5) dos bytes. */
    fun assinar(dados: ByteArray): ByteArray
    /** Certificado X.509 (DER) para o KeyInfo. */
    val certificadoDer: ByteArray?
}

data class NfceEmitida(
    val chave: String,
    val numero: Int,
    val serie: Int,
    val dhEmi: String,
    val digestValue: String,
    val qrCode: String,
    val urlChave: String,
    val xml: String,
)

object NfceXml {
    const val NS_NFE = "http://www.portalfiscal.inf.br/nfe"
    const val NS_DSIG = "http://www.w3.org/2000/09/xmldsig#"
    const val C14N = "http://www.w3.org/TR/2001/REC-xml-c14n-20010315"
    const val JUSTIFICATIVA = "SEM COMUNICACAO COM O SERVIDOR DA LOJA"
    private const val HOMOLOG = "NOTA FISCAL EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL"

    fun soNumeros(s: String?) = (s ?: "").filter { it.isDigit() }

    /** Como o ACBr com RetirarAcentos e RetirarEspacos (padrão): sem acento, sem espaço duplo. */
    fun limpar(s: String?): String {
        val semAcento = Normalizer.normalize(s ?: "", Normalizer.Form.NFD).replace(Regex("\\p{Mn}+"), "")
        return semAcento.replace(Regex("[\\r\\n\\t]"), " ").replace(Regex(" {2,}"), " ").trim()
    }

    /** Escape de texto na forma canônica (C14N): só &, < e >. */
    fun esc(s: String): String = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")

    fun dec(v: Double, casas: Int) = String.format(Locale.US, "%.${casas}f", v)

    /** Dígito verificador da chave de acesso (módulo 11, pesos 2 a 9). */
    fun digito(chave43: String): Int {
        var soma = 0
        var peso = 2
        for (i in chave43.length - 1 downTo 0) {
            soma += (chave43[i] - '0') * peso
            peso = if (peso == 9) 2 else peso + 1
        }
        val r = 11 - soma % 11
        return if (r >= 10) 0 else r
    }

    fun dataHora(d: Date): String {
        val f = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssZ", Locale.US)
        val s = f.format(d) // -0300
        return s.substring(0, s.length - 2) + ":" + s.substring(s.length - 2)
    }

    /** cTag de tPag a partir da cobrança (MapearFormaPagto do PDV). */
    fun tPag(p: PagamentoFiscal): String {
        when (p.codCobSefaz.trim()) {
            "01", "02", "03", "04", "05", "10", "11", "12", "13", "15", "17", "18", "99" -> return p.codCobSefaz.trim()
        }
        return when (p.forma) {
            "dinheiro" -> "01"
            "credito" -> "03"
            "debito" -> "04"
            "voucher" -> "10"
            "pix" -> "17"
            else -> when (p.codCob.uppercase()) {
                "D" -> "01"; "CAR", "CARTAO", "CC" -> "03"; "CD", "DEB" -> "04"; "PIX" -> "17"; else -> "99"
            }
        }
    }

    /** tBand da NFC-e a partir da bandeira devolvida pela Getnet. */
    fun tBand(bandeira: String): String {
        val b = bandeira.uppercase()
        return when {
            "VISA" in b -> "01"
            "MASTER" in b -> "02"
            "AMEX" in b || "AMERICAN" in b -> "03"
            "SOROCRED" in b -> "04"
            "DINERS" in b -> "05"
            "ELO" in b -> "06"
            "HIPER" in b -> "07"
            "AURA" in b -> "08"
            "CABAL" in b -> "09"
            else -> "99"
        }
    }

    private class Tag(private val sb: StringBuilder) {
        fun abre(nome: String, attrs: String = "") { sb.append('<').append(nome).append(attrs).append('>') }
        fun fecha(nome: String) { sb.append("</").append(nome).append('>') }
        fun campo(nome: String, valor: String) { abre(nome); sb.append(esc(valor)); fecha(nome) }
        fun grupo(nome: String, attrs: String = "", corpo: Tag.() -> Unit) { abre(nome, attrs); corpo(); fecha(nome) }
    }

    /**
     * Monta e assina a NFC-e. [venda] já deve estar com o rateio do desconto ([VendaFiscal.rateada]).
     * [cnf] fica exposto para o teste; na venda é aleatório.
     */
    fun emitir(
        emit: Emitente, cfg: ConfigNfce, venda: VendaFiscal, numero: Int, quando: Date,
        assinador: Assinador, cnf: Int = Random().nextInt(99_999_998) + 1,
        contingencia: Boolean = true,
    ): NfceEmitida {
        val tpEmis = if (contingencia) "9" else "1"
        val homolog = cfg.tpAmb == "2"
        val dh = dataHora(quando)
        val aamm = SimpleDateFormat("yyMM", Locale.US).format(quando)
        var cNF = cnf
        if (cNF == numero) cNF = (cNF + 1) % 100_000_000
        val chave43 = String.format(Locale.US, "%02d%s%s65%03d%09d%s%08d",
            emit.cUF, aamm, soNumeros(emit.cnpj).padStart(14, '0').take(14), cfg.serie, numero, tpEmis, cNF)
        val cDV = digito(chave43)
        val chave = chave43 + cDV
        val id = "NFe$chave"

        val corpo = StringBuilder()
        val t = Tag(corpo)
        t.grupo("ide") {
            campo("cUF", emit.cUF.toString())
            campo("cNF", String.format(Locale.US, "%08d", cNF))
            campo("natOp", "VENDA")
            campo("mod", "65")
            campo("serie", cfg.serie.toString())
            campo("nNF", numero.toString())
            campo("dhEmi", dh)
            campo("tpNF", "1")
            campo("idDest", "1")
            campo("cMunFG", emit.codIbge.toString())
            campo("tpImp", "4")
            campo("tpEmis", tpEmis)
            campo("cDV", cDV.toString())
            campo("tpAmb", cfg.tpAmb)
            campo("finNFe", "1")
            campo("indFinal", "1")
            campo("indPres", "1")
            campo("procEmi", "0")
            campo("verProc", limpar(cfg.verProc).take(20))
            if (contingencia) {
                campo("dhCont", dh)
                campo("xJust", JUSTIFICATIVA)
            }
        }
        t.grupo("emit") {
            campo("CNPJ", soNumeros(emit.cnpj))
            campo("xNome", limpar(emit.nome).take(60))
            campo("xFant", limpar(emit.nome).take(60))
            grupo("enderEmit") {
                campo("xLgr", limpar(emit.endereco).take(60))
                campo("nro", limpar(emit.numero).ifEmpty { "S/N" }.take(60))
                campo("xBairro", limpar(emit.bairro).take(60))
                campo("cMun", emit.codIbge.toString())
                campo("xMun", limpar(emit.cidade).take(60))
                campo("UF", emit.uf)
                if (soNumeros(emit.cep).isNotEmpty()) campo("CEP", soNumeros(emit.cep).padStart(8, '0'))
                campo("cPais", "1058")
                campo("xPais", "BRASIL")
                if (soNumeros(emit.fone).length >= 6) campo("fone", soNumeros(emit.fone))
            }
            campo("IE", soNumeros(emit.ie))
            campo("CRT", emit.crt)
        }
        val doc = soNumeros(venda.cpf)
        if (doc.isNotEmpty()) {
            t.grupo("dest") {
                if (doc.length == 14) campo("CNPJ", doc) else campo("CPF", doc)
                if (homolog) campo("xNome", "NF-E EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL")
                campo("indIEDest", "9")
            }
        }

        var vBC = 0.0; var vICMS = 0.0; var vProd = 0.0; var vDesc = 0.0
        var vPIS = 0.0; var vCOFINS = 0.0; var vTrib = 0.0
        venda.itens.forEachIndexed { i, it ->
            val p = it.produto
            val ean = soNumeros(p.codBarra).let { e -> if (e.length in listOf(8, 12, 13, 14)) e else "SEM GTIN" }
            val cfop = if (p.codFiscal <= 0) "5102" else p.codFiscal.toString()
            val un = limpar(p.unidade).take(6).ifEmpty { "UN" }
            val cst = p.sitTribut.trim().takeLast(2).ifEmpty { "00" }
            t.grupo("det", " nItem=\"${i + 1}\"") {
                grupo("prod") {
                    campo("cProd", p.codProd.toString())
                    campo("cEAN", ean)
                    campo("xProd", if (homolog) HOMOLOG else limpar(p.descricao).take(120))
                    campo("NCM", soNumeros(p.ncm).ifEmpty { "00000000" })
                    if (soNumeros(p.codCest).isNotEmpty()) campo("CEST", soNumeros(p.codCest))
                    campo("CFOP", cfop)
                    campo("uCom", un)
                    campo("qCom", dec(it.qtde, 4))
                    campo("vUnCom", dec(p.pVenda, 4))
                    campo("vProd", dec(it.total, 2))
                    campo("cEANTrib", ean)
                    campo("uTrib", un)
                    campo("qTrib", dec(it.qtde, 4))
                    campo("vUnTrib", dec(p.pVenda, 4))
                    if (it.vlDescRodape > 0) campo("vDesc", dec(it.vlDescRodape, 2))
                    campo("indTot", "1")
                }
                grupo("imposto") {
                    campo("vTotTrib", dec(arred(it.vlTributos), 2))
                    grupo("ICMS") {
                        if (emit.crt == "1") {
                            grupo("ICMSSN102") { campo("orig", "0"); campo("CSOSN", "102") }
                        } else when (cst) {
                            "00" -> grupo("ICMS00") {
                                campo("orig", "0"); campo("CST", "00"); campo("modBC", "3")
                                campo("vBC", dec(it.baseIcms, 2)); campo("pICMS", dec(p.perIcm, 2))
                                campo("vICMS", dec(arred(it.vlIcms), 2))
                            }
                            "20" -> grupo("ICMS20") {
                                campo("orig", "0"); campo("CST", "20"); campo("modBC", "3")
                                campo("pRedBC", dec(p.perBaseRed, 2))
                                campo("vBC", dec(it.baseIcms, 2)); campo("pICMS", dec(p.perIcm, 2))
                                campo("vICMS", dec(arred(it.vlIcms), 2))
                            }
                            "40", "41", "50" -> grupo("ICMS40") { campo("orig", "0"); campo("CST", cst) }
                            "60" -> grupo("ICMS60") { campo("orig", "0"); campo("CST", "60") }
                            else -> grupo("ICMS90") {
                                campo("orig", "0"); campo("CST", "90"); campo("modBC", "3")
                                campo("vBC", dec(it.baseIcms, 2)); campo("pICMS", dec(p.perIcm, 2))
                                campo("vICMS", dec(arred(it.vlIcms), 2))
                            }
                        }
                    }
                    grupo("PIS") {
                        grupo("PISAliq") {
                            campo("CST", "01"); campo("vBC", dec(arred(it.basePisCofins), 2))
                            campo("pPIS", dec(p.perPis, 4)); campo("vPIS", dec(it.vlPis, 2))
                        }
                    }
                    grupo("COFINS") {
                        grupo("COFINSAliq") {
                            campo("CST", "01"); campo("vBC", dec(arred(it.basePisCofins), 2))
                            campo("pCOFINS", dec(p.perCofins, 4)); campo("vCOFINS", dec(it.vlCofins, 2))
                        }
                    }
                }
            }
            val icmsDoItem = cst in listOf("00", "20") || (cst !in listOf("40", "41", "50", "60") && emit.crt != "1")
            if (icmsDoItem && emit.crt != "1") { vBC += it.baseIcms; vICMS += arred(it.vlIcms) }
            vProd += it.total; vDesc += it.vlDescRodape
            vPIS += it.vlPis; vCOFINS += it.vlCofins; vTrib += arred(it.vlTributos)
        }
        val vNF = venda.total
        t.grupo("total") {
            grupo("ICMSTot") {
                campo("vBC", dec(arred(vBC), 2)); campo("vICMS", dec(arred(vICMS), 2)); campo("vICMSDeson", "0.00")
                campo("vFCP", "0.00"); campo("vBCST", "0.00"); campo("vST", "0.00"); campo("vFCPST", "0.00")
                campo("vFCPSTRet", "0.00"); campo("vProd", dec(arred(vProd), 2)); campo("vFrete", "0.00")
                campo("vSeg", "0.00"); campo("vDesc", dec(arred(vDesc), 2)); campo("vII", "0.00"); campo("vIPI", "0.00")
                campo("vIPIDevol", "0.00"); campo("vPIS", dec(arred(vPIS), 2)); campo("vCOFINS", dec(arred(vCOFINS), 2))
                campo("vOutro", "0.00"); campo("vNF", dec(vNF, 2)); campo("vTotTrib", dec(arred(vTrib), 2))
            }
        }
        t.grupo("transp") { campo("modFrete", "9") }
        t.grupo("pag") {
            val pags = venda.pagamentos.ifEmpty {
                listOf(PagamentoFiscal("dinheiro", "D", "DINHEIRO", "01", vNF, vNF, 0.0))
            }
            pags.forEach { pg ->
                val tp = tPag(pg)
                grupo("detPag") {
                    campo("tPag", tp)
                    if (tp == "99") campo("xPag", limpar(pg.descricao).ifEmpty { "OUTROS" }.take(60))
                    campo("vPag", dec(pg.valor, 2))
                    if (tp in listOf("03", "04", "17")) {
                        grupo("card") {
                            val getnet = pg.tef["rede"].equals("GETNET", true) &&
                                !pg.tef["autorizacao"].isNullOrBlank()
                            if (getnet) {
                                campo("tpIntegra", "1")
                                campo("CNPJ", "10440482000154")
                                campo("tBand", tBand(pg.tef["bandeira"].orEmpty()))
                                campo("cAut", limpar(pg.tef["autorizacao"].orEmpty()).take(20))
                            } else {
                                campo("tpIntegra", "2")
                                pg.tef["autorizacao"]?.takeIf { a -> a.isNotBlank() }?.let { a ->
                                    campo("cAut", limpar(a).take(20))
                                }
                            }
                        }
                    }
                }
            }
        }
        if (contingencia) t.grupo("infAdic") { campo("infCpl", "EMITIDA EM CONTINGENCIA - PENDENTE DE AUTORIZACAO") }

        val atributos = " Id=\"$id\" versao=\"4.00\""
        val infNFeCanonico = "<infNFe xmlns=\"$NS_NFE\"$atributos>$corpo</infNFe>"
        val digest = Base64Puro.encode(MessageDigest.getInstance("SHA-1").digest(infNFeCanonico.toByteArray(Charsets.UTF_8)))

        val signedInfoSemNs = "<CanonicalizationMethod Algorithm=\"$C14N\"></CanonicalizationMethod>" +
            "<SignatureMethod Algorithm=\"${NS_DSIG}rsa-sha1\"></SignatureMethod>" +
            "<Reference URI=\"#$id\"><Transforms>" +
            "<Transform Algorithm=\"${NS_DSIG}enveloped-signature\"></Transform>" +
            "<Transform Algorithm=\"$C14N\"></Transform></Transforms>" +
            "<DigestMethod Algorithm=\"${NS_DSIG}sha1\"></DigestMethod>" +
            "<DigestValue>$digest</DigestValue></Reference>"
        val signedInfoCanonico = "<SignedInfo xmlns=\"$NS_DSIG\">$signedInfoSemNs</SignedInfo>"
        val assinatura = Base64Puro.encode(assinador.assinar(signedInfoCanonico.toByteArray(Charsets.UTF_8)))

        val qr = QrNfce.url(cfg, emit.cUF, chave, quando, vNF, digest)
        val cert = assinador.certificadoDer?.let { "<KeyInfo><X509Data><X509Certificate>${Base64Puro.encode(it)}</X509Certificate></X509Data></KeyInfo>" } ?: ""
        val xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>" +
            "<NFe xmlns=\"$NS_NFE\"><infNFe$atributos>$corpo</infNFe>" +
            "<infNFeSupl><qrCode><![CDATA[$qr]]></qrCode><urlChave>${esc(cfg.urlChave)}</urlChave></infNFeSupl>" +
            "<Signature xmlns=\"$NS_DSIG\"><SignedInfo>$signedInfoSemNs</SignedInfo>" +
            "<SignatureValue>$assinatura</SignatureValue>$cert</Signature></NFe>"
        return NfceEmitida(chave, numero, cfg.serie, dh, digest, qr, cfg.urlChave, xml)
    }
}

/** QR Code da NFC-e versão 2.00 (NT 2015.002 v1.50), igual ao TACBrNFe.GetURLQRCodeV2. */
object QrNfce {
    private fun hex(b: ByteArray) = b.joinToString("") { String.format("%02X", it.toInt() and 0xFF) }

    fun url(cfg: ConfigNfce, cUF: Int, chave: String, quando: Date, vNF: Double, digestValue: String): String {
        val idCsc = (cfg.idCSC.trim().toIntOrNull() ?: 0).toString()
        var digVal = hex(digestValue.toByteArray(Charsets.US_ASCII))
        if (cUF in listOf(35, 41, 50)) digVal = digVal.lowercase()
        var entrada = "$chave|2|${cfg.tpAmb}|"
        if (chave.length == 44 && chave[34] == '9') {
            val dia = SimpleDateFormat("dd", Locale.US).format(quando)
            entrada += "$dia|${String.format(Locale.US, "%.2f", vNF)}|$digVal|"
        }
        val hash = hex(MessageDigest.getInstance("SHA-1").digest((entrada + idCsc + cfg.csc).toByteArray(Charsets.UTF_8)))
        val base = if (cfg.urlQrCode.contains("?p=")) cfg.urlQrCode else cfg.urlQrCode + "?p="
        return base + entrada + idCsc + "|" + hash
    }
}

/** Base64 sem quebra de linha (java.util.Base64 só existe a partir do Android 8). */
object Base64Puro {
    private const val ALFA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    fun encode(b: ByteArray): String {
        val sb = StringBuilder((b.size + 2) / 3 * 4)
        var i = 0
        while (i < b.size) {
            val b0 = b[i].toInt() and 0xFF
            val b1 = if (i + 1 < b.size) b[i + 1].toInt() and 0xFF else 0
            val b2 = if (i + 2 < b.size) b[i + 2].toInt() and 0xFF else 0
            sb.append(ALFA[b0 shr 2]).append(ALFA[((b0 and 3) shl 4) or (b1 shr 4)])
            sb.append(if (i + 1 < b.size) ALFA[((b1 and 15) shl 2) or (b2 shr 6)] else '=')
            sb.append(if (i + 2 < b.size) ALFA[b2 and 63] else '=')
            i += 3
        }
        return sb.toString()
    }

    fun decode(s: String): ByteArray {
        val limpo = s.filter { it in ALFA }
        val out = java.io.ByteArrayOutputStream(limpo.length * 3 / 4)
        var buf = 0; var bits = 0
        for (c in limpo) {
            buf = (buf shl 6) or ALFA.indexOf(c); bits += 6
            if (bits >= 8) { bits -= 8; out.write((buf shr bits) and 0xFF) }
        }
        return out.toByteArray()
    }
}
