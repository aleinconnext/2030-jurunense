package br.com.jurunense.pdvpos.pos

import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri

enum class FormaCartao(val deeplink: String, val nome: String, val api: String) {
    CREDITO("credit", "Crédito", "credito"),
    DEBITO("debit", "Débito", "debito"),
    VOUCHER("voucher", "Voucher", "voucher"),
}

data class ResultadoCartao(
    val aprovado: Boolean,
    val mensagem: String,
    val nsu: String = "",
    val autorizacao: String = "",
    val bandeira: String = "",
    val finalCartao: String = "",
    val parcelas: Int = 1,
)

/**
 * O que o app precisa do aparelho. Duas implementações, uma por flavor do Gradle:
 *  - getnet: PosGetnet — deeplink de pagamento + PosDigital (impressora, câmera)
 *  - simulado (build sem AAR Getnet): câmera ZXing + serial ANDROID_ID; API Delphi e SQLite de verdade.
 *    Cartão e impressora térmica só no flavor getnet.
 */
interface Pos {
    val nome: String
    /** true neste build não há PosDigital: cartão e impressora térmica ficam indisponíveis. */
    val simulado: Boolean

    /** Intent do app de pagamento Getnet. null = cartão indisponível neste build. */
    fun intentPagamento(forma: FormaCartao, valor: Double, parcelas: Int, pedido: String): Intent?

    /** Intent getinfos (serial Getnet). null = usar [serialAparelho]. */
    fun intentInfo(): Intent?

    /** Serial estável para POST /dispositivo/registro (Getnet ou ANDROID_ID). */
    fun serialAparelho(): String = "POS-01"

    /** Imprime o cupom já desenhado (384 px de largura). Lança exceção com a mensagem da impressora. */
    suspend fun imprimir(cupom: Bitmap)

    /** Lê código de barras pela câmera do POS. null = abrir scanner ZXing na Activity. */
    suspend fun lerCodigo(): String?
}

/** Deeplinks do app de pagamento da Getnet (os mesmos dos SDKs públicos para Getnet POS). */
object GetnetDeeplink {

    fun pagamento(forma: FormaCartao, valor: Double, parcelas: Int, pedido: String): Intent {
        val centavos = Math.round(valor * 100)
        val b = Uri.Builder().scheme("getnet").authority("pagamento").appendPath("v3").appendPath("payment")
            .appendQueryParameter("paymentType", forma.deeplink)
            .appendQueryParameter("amount", String.format("%012d", centavos))
            .appendQueryParameter("callerId", pedido + System.currentTimeMillis())
            .appendQueryParameter("orderId", pedido)
            .appendQueryParameter("currencyCode", "986")
            .appendQueryParameter("allowPrintCurrentTransaction", "true")
        if (forma == FormaCartao.CREDITO && parcelas > 1) {
            b.appendQueryParameter("creditType", "creditMerchant")
            b.appendQueryParameter("installments", parcelas.toString())
        }
        return Intent(Intent.ACTION_VIEW, b.build())
    }

    fun info(): Intent = Intent(Intent.ACTION_VIEW, Uri.parse("getnet://pagamento/v1/getinfos"))

    private fun extra(data: Intent?, nome: String): String = data?.extras?.get(nome)?.toString().orEmpty()

    /** result: 0 aprovada, 1 negada, 2 cancelada, 3 falha, 4 desconhecido, 5 pendente. */
    fun resultado(data: Intent?, parcelasPedidas: Int): ResultadoCartao {
        val cod = extra(data, "result")
        var msg = when (cod) {
            "0" -> "Aprovada"
            "1" -> "Negada"
            "2" -> "Cancelada"
            "5" -> "Pendente: confira a transação no app da Getnet antes de repetir."
            "" -> "Pagamento não concluído"
            else -> "Falha na transação"
        }
        val det = extra(data, "resultDetails")
        if (det.isNotBlank()) msg += "\n$det"
        return ResultadoCartao(
            aprovado = cod == "0",
            mensagem = msg,
            nsu = extra(data, "nsu"),
            autorizacao = extra(data, "authorizationCode"),
            bandeira = extra(data, "brand"),
            finalCartao = extra(data, "cardLastDigits"),
            parcelas = extra(data, "installments").toIntOrNull() ?: parcelasPedidas,
        )
    }

    fun serial(data: Intent?): String = extra(data, "numserie")
}
