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
}
