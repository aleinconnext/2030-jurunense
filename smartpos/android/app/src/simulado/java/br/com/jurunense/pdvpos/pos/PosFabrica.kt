package br.com.jurunense.pdvpos.pos

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.provider.Settings

/**
 * Flavor sem lib PosDigital da Getnet: celular ou POS com câmera comum.
 * Integração real com a API Delphi (login, venda, NFC-e, PIX, carga). Cartão Getnet
 * fica indisponível até o flavor getnet com a AAR.
 */
fun criarPos(context: Context): Pos = PosHardware(context)

class PosHardware(private val ctx: Context) : Pos {
    override val nome = "POS"
    /** Sem PosDigital: cartão e impressora térmica recusam; venda e API seguem reais. */
    override val simulado = true
    override fun intentPagamento(forma: FormaCartao, valor: Double, parcelas: Int, pedido: String): Intent? = null
    override fun intentInfo(): Intent? = null
    override suspend fun imprimir(cupom: Bitmap) {
        throw IllegalStateException("Este aparelho não tem a impressora Getnet. Instale o APK getnet no POS para imprimir o cupom.")
    }
    override suspend fun lerCodigo(): String? = null

    /** Identificação estável do aparelho para POST /dispositivo/registro. */
    override fun serialAparelho(): String {
        val id = Settings.Secure.getString(ctx.contentResolver, Settings.Secure.ANDROID_ID)
            ?.trim().orEmpty()
        return if (id.isBlank()) "POS-SEM-ID" else "POS-${id.uppercase()}"
    }
}
