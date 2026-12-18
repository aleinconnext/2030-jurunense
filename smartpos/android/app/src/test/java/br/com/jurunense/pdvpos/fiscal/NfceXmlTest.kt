package br.com.jurunense.pdvpos.fiscal

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.w3c.dom.Element
import java.io.ByteArrayInputStream
import java.security.KeyPairGenerator
import java.security.Signature
import java.util.Date
import javax.xml.crypto.dsig.XMLSignatureFactory
import javax.xml.crypto.dsig.dom.DOMValidateContext
import javax.xml.parsers.DocumentBuilderFactory

/**
 * Confere a NFC-e do POS com a implementação de XML-DSig da JVM (javax.xml.crypto, C14N de verdade):
 * se o nosso XML "já canônico" tiver qualquer diferença, o DigestValue ou a assinatura não batem.
 */
class NfceXmlTest {

    private val chaves = KeyPairGenerator.getInstance("RSA").apply { initialize(2048) }.generateKeyPair()

    private val assinador = object : Assinador {
        override fun assinar(dados: ByteArray): ByteArray =
            Signature.getInstance("SHA1withRSA").run { initSign(chaves.private); update(dados); sign() }
        override val certificadoDer: ByteArray? = null
    }

    private val emit = Emitente(
        "12.345.678/0001-95", "15.123.456-7", "Comércio Jurunense & Cia", "Av. Pedro Miranda", "1000",
        "Pedreira", "Belém", 1501402, "PA", 15, "66080-000", "(91) 3000-0000", "3",
    )
    private val cfg = ConfigNfce("2", 803, "PDV2030-JURUNENSE0.3", "000001", "ABCDEF1234567890",
        "https://appnfc.sefa.pa.gov.br/portal-homologacao/view/consultas/nfce/nfceForm.seam",
        "www.sefa.pa.gov.br/nfce/consulta")

    private fun produto(cod: Long, sit: String, icm: Double) = ProdutoFiscal(
        cod, "Cimento <CP-II> 50kg \"Votoran\"", "7891234567895", "SC", 39.9, 39.9, false, false, false,
        5, sit, icm, 0.0, 5102, 20.5, "25232910", "", 1.65, 7.6,
    )

    private fun venda() = VendaFiscal(
        itens = listOf(
            ItemFiscal(produto(101, "00", 19.0), 2.0, 79.8),
            ItemFiscal(produto(102, "60", 0.0), 1.0, 39.9),
        ),
        pagamentos = listOf(PagamentoFiscal("dinheiro", "D", "DINHEIRO", "01", 114.7, 120.0, 5.3)),
        desconto = 5.0,
        cpf = "123.456.789-09",
    ).rateada()

    @Test
    fun assinaturaValidaPelaJvm() {
        val nf = NfceXml.emitir(emit, cfg, venda(), 1234, Date(1797600000000L), assinador, cnf = 87654321)
        assertEquals(44, nf.chave.length)
        assertEquals('9', nf.chave[34])

        val f = DocumentBuilderFactory.newInstance().apply { isNamespaceAware = true }
        val doc = f.newDocumentBuilder().parse(ByteArrayInputStream(nf.xml.toByteArray(Charsets.UTF_8)))
        val inf = doc.getElementsByTagNameNS(NfceXml.NS_NFE, "infNFe").item(0) as Element
        inf.setIdAttribute("Id", true)
        val sig = doc.getElementsByTagNameNS(NfceXml.NS_DSIG, "Signature").item(0)
        val ctx = DOMValidateContext(chaves.public, sig)
        val assinatura = XMLSignatureFactory.getInstance("DOM").unmarshalXMLSignature(ctx)
        val ref = assinatura.signedInfo.references[0] as javax.xml.crypto.dsig.Reference
        assertTrue("DigestValue do infNFe não bate com o C14N da JVM", ref.validate(ctx))
        assertTrue("SignatureValue inválida", assinatura.signatureValue.validate(ctx))
        assertTrue(assinatura.validate(ctx))
    }

    @Test
    fun rateioDoDescontoFechaNoTotal() {
        val v = venda()
        assertEquals(5.0, v.itens.sumOf { it.vlDescRodape }, 0.0001)
        assertEquals(114.7, v.total, 0.0001)
    }

    @Test
    fun qrCodeContingenciaTemOsCampos() {
        val nf = NfceXml.emitir(emit, cfg, venda(), 1234, Date(1797600000000L), assinador, cnf = 87654321)
        val p = nf.qrCode.substringAfter("?p=").split("|")
        assertEquals(nf.chave, p[0])
        assertEquals("2", p[1])
        assertEquals("2", p[2])
        assertEquals("114.70", p[4])
        assertEquals("1", p[6])
        assertEquals(40, p[7].length)
    }

    @Test
    fun base64IgualAoDaJvm() {
        for (n in 0..40) {
            val b = ByteArray(n) { (it * 37 + n).toByte() }
            assertEquals(java.util.Base64.getEncoder().encodeToString(b), Base64Puro.encode(b))
            assertTrue(b.contentEquals(Base64Puro.decode(Base64Puro.encode(b))))
        }
    }
}
