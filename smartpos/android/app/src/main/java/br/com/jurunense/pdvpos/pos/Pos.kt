package br.com.jurunense.pdvpos.pos

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.os.Bundle
import java.util.UUID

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
    val tipo: String = "",
    val callerId: String = "",
    val nsuHost: String = "",
)

/**
 * O que o app precisa do aparelho. Duas implementações, uma por flavor do Gradle:
 *  - getnet: PosGetnet — deeplink de pagamento + PosDigital (impressora, câmera)
 *  - simulado (build sem AAR Getnet): câmera ZXing + serial ANDROID_ID; API Delphi e SQLite de verdade.
 *    No Sunmi a impressora interna imprime o DANFE. Cartão Getnet só no flavor getnet, com o app Pagamento.
 */
interface Pos {
    val nome: String
    /** true quando este aparelho não tem impressora térmica (a prévia do cupom é só conferência). */
    val simulado: Boolean

    /** Liga o serviço de hardware do POS (PosDigital ou impressora Sunmi). */
    fun preparar() {}

    /** Intent do app de pagamento Getnet. null = cartão indisponível neste build. */
    fun intentPagamento(forma: FormaCartao, valor: Double, parcelas: Int, pedido: String): Intent?

    /** Intent getinfos (serial Getnet). null = usar [serialAparelho]. */
    fun intentInfo(): Intent?

    /** Serial estável para POST /dispositivo/registro (Getnet ou ANDROID_ID). */
    fun serialAparelho(): String = "POS-01"

    /** Imprime o cupom já desenhado (378 px de largura). Lança exceção com a mensagem da impressora. */
    suspend fun imprimir(cupom: Bitmap)

    /** Lê código de barras pela câmera do POS. null = abrir scanner ZXing na Activity. */
    suspend fun lerCodigo(): String?
}

/**
 * Deeplinks do app de pagamento da Getnet.
 * Os parâmetros vão no Bundle do Intent, todos como String (portal Get Smart e o exemplo posdigital).
 */
object GetnetDeeplink {
    const val PAGAMENTO_V3 = "getnet://pagamento/v3/payment"
    const val GETINFOS = "getnet://pagamento/v1/getinfos"

    /** 12 dígitos, últimos 2 = centavos. Ex.: 12,34 → 000000001234. */
    fun valorDeeplink(valor: Double): String {
        val centavos = Math.round(valor * 100.0).coerceAtLeast(0)
        return String.format("%012d", centavos)
    }

    fun pagamento(forma: FormaCartao, valor: Double, parcelas: Int, pedido: String): Intent {
        val extras = Bundle().apply {
            putString("paymentType", forma.deeplink)
            putString("amount", valorDeeplink(valor))
            putString("callerId", UUID.randomUUID().toString())
            putString("orderId", pedido.take(50))
            putString("currencyPosition", "CURRENCY_AFTER_AMOUNT")
            putString("currencyCode", "986")
            // false: o app Pagamento imprime as vias do cartão; o PDV imprime o cupom fiscal da NFC-e.
            putString("allowPrintCurrentTransaction", "false")
            if (forma == FormaCartao.CREDITO && parcelas > 1) {
                putString("creditType", "creditMerchant")
                putString("installments", parcelas.toString())
            }
        }
        return Intent(Intent.ACTION_VIEW, Uri.parse(PAGAMENTO_V3)).putExtras(extras)
    }

    fun info(): Intent = Intent(Intent.ACTION_VIEW, Uri.parse(GETINFOS))

    private fun extra(data: Intent?, nome: String): String {
        val extras = data?.extras ?: return ""
        if (!extras.containsKey(nome)) return ""
        @Suppress("DEPRECATION")
        return extras.get(nome)?.toString().orEmpty()
    }

    /** result: 0 aprovada, 1 negada, 2 cancelada, 3 falha, 4 desconhecido, 5 pendente. */
    fun resultado(resultCode: Int, data: Intent?, parcelasPedidas: Int): ResultadoCartao {
        val cod = extra(data, "result")
        if (resultCode != Activity.RESULT_OK && cod.isBlank()) {
            return ResultadoCartao(aprovado = false, mensagem = "Pagamento cancelado")
        }
        var msg = when (cod) {
            "0" -> "Aprovada"
            "1" -> "Negada"
            "2" -> "Cancelada"
            "3" -> "Falha na transação"
            "4" -> "Resultado desconhecido"
            "5" -> "Pendente: confira a transação no app da Getnet antes de repetir."
            "" -> "Pagamento não concluído"
            else -> "Falha na transação"
        }
        val det = extra(data, "resultDetails")
        if (det.isNotBlank()) msg += "\n$det"
        return ResultadoCartao(
            aprovado = resultCode == Activity.RESULT_OK && cod == "0",
            mensagem = msg,
            nsu = extra(data, "nsu").ifBlank { extra(data, "cvNumber") },
            autorizacao = extra(data, "authorizationCode"),
            bandeira = extra(data, "brand"),
            finalCartao = extra(data, "cardLastDigits"),
            parcelas = extra(data, "installments").toIntOrNull() ?: parcelasPedidas,
            tipo = extra(data, "type"),
            callerId = extra(data, "callerId"),
            nsuHost = extra(data, "nsuLocal").ifBlank { extra(data, "nsu") },
        )
    }

    fun serial(resultCode: Int, data: Intent?): String {
        if (resultCode != Activity.RESULT_OK) return ""
        return extra(data, "numserie")
    }

    /**
     * Tipo Getnet → CRECEBER.TIPOOPERACAOTEF do 2030: 01 crédito, 02 débito.
     * Getnet: 02 débito, 11 crédito à vista, 12 parcelado lojista, 13 parcelado emissor, 03 voucher.
     */
    fun tipoOperacaoWinThor(tipoGetnet: String, forma: FormaCartao): String = when (tipoGetnet.trim()) {
        "02" -> "02"
        "11", "12", "13" -> "01"
        "03" -> "03"
        else -> if (forma == FormaCartao.DEBITO) "02" else "01"
    }

    /**
     * Bandeira Getnet → CRECEBER.CODBANDEIRATEF (VARCHAR 5). No caixa os valores já gravados são
     * numéricos do SiTef (1 Visa, 2 Mastercard). Nome que não cabe em 5 fica nos 5 primeiros.
     */
    fun codigoBandeira(brand: String): String {
        val b = brand.trim().uppercase()
        if (b.isEmpty()) return ""
        if (b.all { it.isDigit() }) return b.take(5)
        return when {
            "VISA" in b -> "1"
            "MASTER" in b -> "2"
            else -> b.take(5)
        }
    }
}
