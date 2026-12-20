package br.com.jurunense.pdvpos.pos

import org.junit.Assert.assertEquals
import org.junit.Test

class GetnetDeeplinkTest {
    @Test
    fun valorDozeDigitos() {
        assertEquals("000000001234", GetnetDeeplink.valorDeeplink(12.34))
        assertEquals("000000000100", GetnetDeeplink.valorDeeplink(1.0))
        assertEquals("000000000001", GetnetDeeplink.valorDeeplink(0.01))
    }

    @Test
    fun tipoEBandeiraCabemNoWinThor() {
        assertEquals("02", GetnetDeeplink.tipoOperacaoWinThor("02", FormaCartao.DEBITO))
        assertEquals("01", GetnetDeeplink.tipoOperacaoWinThor("11", FormaCartao.CREDITO))
        assertEquals("01", GetnetDeeplink.tipoOperacaoWinThor("12", FormaCartao.CREDITO))
        assertEquals("1", GetnetDeeplink.codigoBandeira("VISA"))
        assertEquals("2", GetnetDeeplink.codigoBandeira("MASTERCARD"))
        assertEquals("ELO", GetnetDeeplink.codigoBandeira("ELO"))
    }
}
