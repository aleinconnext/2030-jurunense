package br.com.jurunense.pdvpos.pos

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap

/** Flavor "simulado": emulador do Android Studio ou celular comum, sem a biblioteca da Getnet. */
fun criarPos(context: Context): Pos = PosSimulado()

class PosSimulado : Pos {
    override val nome = "Simulado"
    override val simulado = true
    override fun intentPagamento(forma: FormaCartao, valor: Double, parcelas: Int, pedido: String): Intent? = null
    override fun intentInfo(): Intent? = null
    override suspend fun imprimir(cupom: Bitmap) {
        // Sem impressora: o cupom aparece na tela (prévia da bobina).
    }
    override suspend fun lerCodigo(): String? = null
}
