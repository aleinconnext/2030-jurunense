package br.com.jurunense.pdvpos.pos

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.provider.Settings

/**
 * Flavor sem lib PosDigital da Getnet: celular, emulador ou Sunmi sem o app Pagamento da Getnet.
 * No Sunmi P3H a impressora interna imprime o DANFE da NFC-e. Cartão Getnet continua no flavor getnet.
 */
fun criarPos(context: Context): Pos = PosHardware(context.applicationContext)

class PosHardware(private val ctx: Context) : Pos {
    private val sunmi = ImpressoraSunmi(ctx)

    override val nome = if (sunmi.disponivel()) "Sunmi" else "POS"
    /** Sem impressora térmica (celular/emulador). No Sunmi a bobina imprime o cupom. */
    override val simulado: Boolean get() = !sunmi.disponivel()
    override fun preparar() {
        sunmi.preparar()
    }
    override fun intentPagamento(forma: FormaCartao, valor: Double, parcelas: Int, pedido: String): Intent? = null
    override fun intentInfo(): Intent? = null
    override suspend fun imprimir(cupom: Bitmap) {
        if (sunmi.disponivel()) sunmi.imprimir(cupom)
        else throw IllegalStateException("Este aparelho não tem impressora térmica. No Sunmi o cupom sai na bobina; no POS Getnet, instale o APK getnet.")
    }
    override suspend fun lerCodigo(): String? = null

    /** Identificação estável do aparelho para POST /dispositivo/registro. */
    override fun serialAparelho(): String {
        val id = Settings.Secure.getString(ctx.contentResolver, Settings.Secure.ANDROID_ID)
            ?.trim().orEmpty()
        return if (id.isBlank()) "POS-SEM-ID" else "POS-${id.uppercase()}"
    }
}
