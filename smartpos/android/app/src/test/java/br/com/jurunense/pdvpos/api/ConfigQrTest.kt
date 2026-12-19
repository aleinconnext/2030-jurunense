package br.com.jurunense.pdvpos.api

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class ConfigQrTest {
    @Test
    fun parseConexao() {
        val q = ConfigQr.parse(
            "pdv2030://conectar?url=http%3A%2F%2F10.1.119.21%3A9000&numcx=801&numcxfiscal=801&codfilial=8&chave=&sig=abc123def4567890",
        )
        assertNotNull(q)
        assertEquals("http://10.1.119.21:9000", q!!.url)
        assertEquals(801, q.numCx)
        assertEquals(801, q.numCxFiscal)
        assertEquals("8", q.codFilial)
        assertEquals("abc123def4567890", q.sig)
    }

    @Test
    fun parsePipe() {
        val q = ConfigQr.parse("PDV2030|1|http://10.1.119.21:9000|801|801|8||abc123def4567890")
        assertNotNull(q)
        assertEquals("http://10.1.119.21:9000", q!!.url)
        assertEquals(801, q.numCx)
        assertEquals(801, q.numCxFiscal)
        assertEquals("8", q.codFilial)
        assertEquals("", q.chave)
        assertEquals("abc123def4567890", q.sig)
    }

    @Test
    fun parseJson() {
        val q = ConfigQr.parse("""{"v":1,"url":"http://loja:9000","numcx":803,"numcxfiscal":803,"codfilial":"8","chave":"x","sig":"s"}""")
        assertNotNull(q)
        assertEquals(803, q!!.numCx)
        assertEquals("x", q.chave)
    }

    @Test
    fun rejeitaLixo() {
        assertNull(ConfigQr.parse("codigo-de-barras-qualquer"))
        assertNull(ConfigQr.parse("PDV2030|2|http://x|1|1|8||sig"))
    }
}
