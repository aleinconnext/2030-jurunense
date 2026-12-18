package br.com.jurunense.pdvpos.fiscal

import java.math.BigDecimal
import java.math.RoundingMode

/**
 * Venda do POS com os mesmos cálculos do PDV Delphi (src/dominio/uPDV.Venda.pas):
 * BaseIcms, VlIcms, VlTributos, BasePisCofins por item e o rateio do desconto no rodapé
 * (prc_RateioDescontoAcrescimo). Código puro Kotlin, sem Android, para ser testado na JVM.
 */

/** SimpleRoundTo do Delphi (arredonda meio para cima, longe do zero). */
fun arred(valor: Double, casas: Int = 2): Double =
    BigDecimal.valueOf(valor).setScale(casas, RoundingMode.HALF_UP).toDouble()

/** Produto como a venda encontra no SQLite (EMBALAGEM + PRODUTO + ESTOQUE + TABPR + TRIBUTACAO). */
data class ProdutoFiscal(
    val codProd: Long,
    val descricao: String,
    val codBarra: String,
    val unidade: String,
    val pTabela: Double,
    val pVenda: Double,
    val emOferta: Boolean,
    val aceitaFracao: Boolean,
    val proibidaVenda: Boolean,
    val codSt: Int,
    val sitTribut: String,
    val perIcm: Double,
    val perBaseRed: Double,
    val codFiscal: Int,
    val percTributos: Double,
    val ncm: String,
    val codCest: String,
    val perPis: Double,
    val perCofins: Double,
)

data class ItemFiscal(
    val produto: ProdutoFiscal,
    val qtde: Double,
    val total: Double,
    val vlDescRodape: Double = 0.0,
) {
    val baseIcms: Double get() = if (produto.perIcm <= 0) 0.0 else arred(total * (1 - produto.perBaseRed / 100))
    val vlIcms: Double get() = arred(baseIcms * produto.perIcm / 100, 4)
    val vlTributos: Double get() = arred(total * produto.percTributos / 100, 4)
    val basePisCofins: Double get() = arred(total - vlIcms, 4)
    val vlPis: Double get() = arred(basePisCofins * produto.perPis / 100)
    val vlCofins: Double get() = arred(basePisCofins * produto.perCofins / 100)
}

data class PagamentoFiscal(
    val forma: String,          // dinheiro, credito, debito, voucher
    val codCob: String,
    val descricao: String,
    val codCobSefaz: String,
    val valor: Double,          // aplicado à venda (CRECEBER.VALOR)
    val valorEntregue: Double,  // informado (CRECEBER.VLAUX)
    val troco: Double,
    val tef: Map<String, String> = emptyMap(),
)

data class VendaFiscal(
    val itens: List<ItemFiscal> = emptyList(),
    val pagamentos: List<PagamentoFiscal> = emptyList(),
    val desconto: Double = 0.0,
    val codFuncLibDesc: Int = 0,
    val cpf: String? = null,
    val horaInicio: Long = 0L,
) {
    val subtotal: Double get() = arred(itens.sumOf { it.total })
    val total: Double get() = maxOf(0.0, arred(subtotal - desconto))
    val pago: Double get() = arred(pagamentos.sumOf { it.valor })
    val troco: Double get() = arred(pagamentos.sumOf { it.troco })
    val falta: Double get() = maxOf(0.0, arred(total - pago))

    /** prc_RateioDescontoAcrescimo: distribui o desconto nos itens; o último leva o centavo. */
    fun rateada(): VendaFiscal {
        if (itens.isEmpty()) return this
        val base = subtotal
        if (base <= 0) return copy(itens = itens.mapIndexed { i, it -> it.copy(vlDescRodape = if (i == 0) desconto else 0.0) })
        var acum = 0.0
        val novos = itens.mapIndexed { i, it ->
            if (i < itens.lastIndex) {
                val parte = arred(desconto * arred(it.total / base, 4)) // Currency do Delphi: 4 casas
                acum += parte
                it.copy(vlDescRodape = parte)
            } else it.copy(vlDescRodape = arred(desconto - acum))
        }
        return copy(itens = novos)
    }
}
