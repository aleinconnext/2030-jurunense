package br.com.jurunense.pdvpos.fiscal

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.w3c.dom.Element
import java.io.ByteArrayInputStream
import java.security.KeyPairGenerator
import java.security.Signature
import java.util.Date
import org.apache.xml.security.signature.XMLSignature
import javax.xml.parsers.DocumentBuilderFactory

/**
 * Confere a NFC-e do POS com o Apache Santuario (XML-DSig com C14N de verdade, o mesmo motor de muitos
 * validadores de NF-e):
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
    fun assinaturaValidaPeloSantuario() {
        val nf = NfceXml.emitir(emit, cfg, venda(), 1234, Date(1797600000000L), assinador, cnf = 87654321)
        assertEquals(44, nf.chave.length)
        assertEquals('9', nf.chave[34])

        val f = DocumentBuilderFactory.newInstance().apply { isNamespaceAware = true }
        val doc = f.newDocumentBuilder().parse(ByteArrayInputStream(nf.xml.toByteArray(Charsets.UTF_8)))
        val inf = doc.getElementsByTagNameNS(NfceXml.NS_NFE, "infNFe").item(0) as Element
        inf.setIdAttribute("Id", true)
        org.apache.xml.security.Init.init()
        val sigEl = doc.getElementsByTagNameNS(NfceXml.NS_DSIG, "Signature").item(0) as Element
        val assinatura = XMLSignature(sigEl, "")
        assertTrue("DigestValue do infNFe não bate com o C14N", assinatura.signedInfo.verify())
        assertTrue("SignatureValue inválida", assinatura.checkSignatureValue(chaves.public))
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
    fun emissaoNormalOnline() {
        val nf = NfceXml.emitir(emit, cfg, venda(), 1235, Date(1797600000000L), assinador, cnf = 87654321, contingencia = false)
        assertEquals('1', nf.chave[34])
        assertTrue(nf.xml.contains("<tpEmis>1</tpEmis>"))
        assertTrue(!nf.xml.contains("<dhCont>"))
        // QR Code v2 on-line: chave|2|tpAmb|idCSC|hash (sem dia, valor e digest).
        val p = nf.qrCode.substringAfter("?p=").split("|")
        assertEquals(5, p.size)
        assertEquals(nf.chave, p[0])
        assertEquals("1", p[3])
        assertEquals(40, p[4].length)
    }

    @Test
    fun cartaoGetnetVaiNoGrupoCard() {
        val vendaCartao = VendaFiscal(
            itens = listOf(ItemFiscal(produto(101, "00", 19.0), 1.0, 39.9)),
            pagamentos = listOf(
                PagamentoFiscal(
                    "credito", "CAR", "CARTAO CREDITO", "03", 39.9, 39.9, 0.0,
                    tef = mapOf("rede" to "GETNET", "autorizacao" to "123456", "bandeira" to "VISA", "nsu" to "998877"),
                ),
            ),
        )
        val nf = NfceXml.emitir(emit, cfg, vendaCartao, 1236, Date(1797600000000L), assinador, cnf = 87654321)
        assertTrue(nf.xml.contains("<tpIntegra>1</tpIntegra>"))
        assertTrue(nf.xml.contains("<CNPJ>10440482000154</CNPJ>"))
        assertTrue(nf.xml.contains("<tBand>01</tBand>"))
        assertTrue(nf.xml.contains("<cAut>123456</cAut>"))
        assertEquals("02", NfceXml.tBand("MASTERCARD"))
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
