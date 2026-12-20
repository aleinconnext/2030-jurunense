package br.com.jurunense.pdvpos.ui

import android.graphics.Bitmap
import org.json.JSONArray
import org.json.JSONObject
import java.text.NumberFormat
import java.util.Locale

/** Telas do app, na ordem da trilha (Caixa → Itens → Cliente → Pagar → Nota) e as de apoio. */
enum class Tela(val passo: Int) {
    LOGIN(0), MENU(0), ITENS(1), CLIENTE(2), PAGAR(3), NOTA(4),
    VENDA_ASSISTIDA(-1), MOVIMENTO(-1), FIM_DIA(-1), CONFIG(-1)
}

val TRILHA = listOf("Caixa", "Itens", "Cliente", "Pagar", "Nota")

private val moeda = NumberFormat.getCurrencyInstance(Locale("pt", "BR"))
fun brl(v: Double): String = moeda.format(v)

data class CarteiraHub(val codCob: String, val descricao: String, val nome: String)

data class Sessao(
    val operador: String = "",
    val matricula: Int = 0,
    val numCx: Int = 0,
    val filial: String = "",
    val empresa: String = "",
    val pixHabilitado: Boolean = false,
    val winthorOnline: Boolean = false,
    val carteiras: List<CarteiraHub> = emptyList(),
) {
    companion object {
        fun de(o: JSONObject): Sessao {
            val op = o.optJSONObject("operador") ?: JSONObject()
            val cx = o.optJSONObject("caixa") ?: JSONObject()
            val arr = cx.optJSONArray("carteiras")
            val carteiras = if (arr == null) emptyList() else (0 until arr.length()).map {
                val c = arr.getJSONObject(it)
                CarteiraHub(c.optString("codcob"), c.optString("descricao"), c.optString("nome"))
            }
            return Sessao(
                operador = op.optString("nome"),
                matricula = op.optInt("matricula"),
                numCx = cx.optInt("numcx"),
                filial = cx.optString("filial"),
                empresa = cx.optString("empresa"),
                pixHabilitado = cx.optBoolean("pixHabilitado"),
                winthorOnline = o.optBoolean("winthorOnline"),
                carteiras = carteiras,
            )
        }
    }
}

data class ItemVenda(
    val seq: Int, val codprod: Long, val descricao: String, val unidade: String,
    val qtde: Double, val preco: Double, val total: Double, val emOferta: Boolean, val codbarra: String = "",
)

data class PagamentoVenda(val descricao: String, val valor: Double, val troco: Double)

data class Venda(
    val aberta: Boolean = false,
    val itens: List<ItemVenda> = emptyList(),
    val pagamentos: List<PagamentoVenda> = emptyList(),
    val subtotal: Double = 0.0,
    val desconto: Double = 0.0,
    val total: Double = 0.0,
    val pago: Double = 0.0,
    val falta: Double = 0.0,
    val troco: Double = 0.0,
    val cpf: String? = null,
) {
    val qtdItens: Double get() = itens.sumOf { it.qtde }

    companion object {
        fun de(o: JSONObject): Venda {
            val itens = o.optJSONArray("itens") ?: JSONArray()
            val pags = o.optJSONArray("pagamentos") ?: JSONArray()
            return Venda(
                aberta = o.optBoolean("aberta"),
                itens = (0 until itens.length()).map { i ->
                    val x = itens.getJSONObject(i)
                    ItemVenda(
                        x.optInt("seq"), x.optLong("codprod"), x.optString("descricao"), x.optString("unidade"),
                        x.optDouble("qtde"), x.optDouble("preco"), x.optDouble("total"), x.optBoolean("emOferta"),
                        x.optString("codbarra"),
                    )
                },
                pagamentos = (0 until pags.length()).map { i ->
                    val x = pags.getJSONObject(i)
                    PagamentoVenda(x.optString("descricao"), x.optDouble("valor"), x.optDouble("troco"))
                },
                subtotal = o.optDouble("subtotal"),
                desconto = o.optDouble("desconto"),
                total = o.optDouble("total"),
                pago = o.optDouble("pago"),
                falta = o.optDouble("falta"),
                troco = o.optDouble("troco"),
                cpf = if (o.isNull("cpf")) null else o.optString("cpf"),
            )
        }
    }
}

enum class EstadoPasso { ESPERA, RODANDO, OK, AVISO, ERRO }
data class Passo(val titulo: String, val estado: EstadoPasso = EstadoPasso.ESPERA, val detalhe: String = "")

data class Nota(
    val numNota: Int = 0,
    val chave: String = "",
    val contingencia: Boolean = false,
    val passos: List<Passo> = emptyList(),
    val concluida: Boolean = false,
)

data class PedidoVA(
    val numped: Long, val cliente: String, val vendedor: String, val valor: Double, val cobranca: String,
)

data class DetalhePedidoVA(
    val pedido: PedidoVA,
    val itens: List<Triple<String, Double, Double>>, // descrição, qtde, preço
    val formas: List<String>,
    val faturado: Boolean = false,
    val mensagem: String = "",
)

data class ProdutoBusca(val codigo: String, val descricao: String, val preco: Double)

/** Pedido de senha de supervisor pendente: motivo + o que fazer com matrícula e senha. */
data class PedidoSupervisor(val motivo: String, val continuar: (JSONObject) -> Unit)

/** Diálogos que a tela pode estar mostrando. */
sealed class Dialogo {
    data class Mensagem(val titulo: String, val texto: String) : Dialogo()
    data class Confirmar(val titulo: String, val texto: String, val botao: String, val acao: () -> Unit) : Dialogo()
    /** Escolha dos grupos da carga, como uPDV.UI.EscolherCarga no PDV Windows. */
    data object EscolherCarga : Dialogo()
    data class Progresso(val titulo: String, val texto: String) : Dialogo()
    data class Supervisor(val pedido: PedidoSupervisor) : Dialogo()
    data class Dinheiro(val falta: Double) : Dialogo()
    data class Parcelas(val falta: Double) : Dialogo()
    data class Desconto(val subtotal: Double) : Dialogo()
    data class Pix(val valor: Double, val qr: Bitmap?, val status: String, val titulo: String = "PIX") : Dialogo()
    data class Busca(val termo: String, val resultados: List<ProdutoBusca>) : Dialogo()
    /** Texto do QR do /setup (câmera, clipboard ou edição manual). [aviso] explica falha sem limpar o campo. */
    data class ColarQr(val texto: String = "", val aviso: String = "") : Dialogo()
}
