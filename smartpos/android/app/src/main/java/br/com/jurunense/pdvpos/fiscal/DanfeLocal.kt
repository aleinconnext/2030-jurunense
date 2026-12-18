package br.com.jurunense.pdvpos.fiscal

import com.google.zxing.BarcodeFormat
import com.google.zxing.EncodeHintType
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import org.json.JSONArray
import org.json.JSONObject
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * DANFE NFC-e da venda off-line, no mesmo formato JSON que o servidor monta (uApi.Danfe.TDanfeBuilder)
 * e que o pos/Cupom.kt desenha: {"colunas":32,"linhas":[...]}.
 */
object DanfeLocal {
    const val COLUNAS = 32
    private val br = DecimalFormatSymbols(Locale("pt", "BR"))
    private fun v(x: Double) = DecimalFormat("#,##0.00", br).format(x)
    private fun q(x: Double) = DecimalFormat("0.###", br).format(x)

    private class Linhas {
        val a = JSONArray()
        fun texto(t: String, al: String = "esquerda", tam: String = "normal") {
            a.put(JSONObject().put("tipo", "texto").put("texto", t).put("alinhamento", al).put("tamanho", tam))
        }
        fun centro(t: String) = texto(t, "centro")
        fun par(e: String, d: String) {
            val esq = e.take(maxOf(1, COLUNAS - d.length - 1))
            texto(esq + " ".repeat(maxOf(1, COLUNAS - esq.length - d.length)) + d)
        }
        fun linha() { a.put(JSONObject().put("tipo", "linha")) }
        fun qr(t: String) {
            val m = QRCodeWriter().encode(t, BarcodeFormat.QR_CODE, 0, 0, mapOf(
                EncodeHintType.MARGIN to 2, EncodeHintType.CHARACTER_SET to "UTF-8",
                EncodeHintType.ERROR_CORRECTION to ErrorCorrectionLevel.M))
            val mods = JSONArray()
            for (y in 0 until m.height) mods.put(buildString { for (x in 0 until m.width) append(if (m[x, y]) '1' else '0') })
            a.put(JSONObject().put("tipo", "qrcode").put("texto", t).put("modulos", mods))
        }
    }

    fun montar(
        emit: Emitente, venda: VendaFiscal, nf: NfceEmitida, numCx: Int, codFunc: Int,
        demonstracao: Boolean, quando: Date, protocolo: String? = null,
    ): JSONObject {
        val autorizada = !protocolo.isNullOrBlank()
        val l = Linhas()
        l.centro(emit.nome)
        l.centro("CNPJ ${emit.cnpj}  IE ${emit.ie}")
        l.centro("${emit.endereco}, ${emit.numero}".trim())
        l.centro("${emit.bairro} - ${emit.cidade} - ${emit.uf}")
        l.linha()
        l.centro("DANFE NFC-e - Documento Auxiliar")
        l.centro("da Nota Fiscal de Consumidor")
        l.centro("Eletrônica")
        l.linha()
        if (!autorizada) {
            l.texto("EMITIDA EM CONTINGÊNCIA", "centro", "grande")
            l.centro("Pendente de autorização")
        }
        if (demonstracao) l.texto("DEMONSTRAÇÃO - SEM VALOR FISCAL", "centro", "grande")
        l.linha()
        l.texto("#  CÓDIGO  DESCRIÇÃO", "esquerda", "pequeno")
        l.texto("QTD UN x VL UNIT          VL TOTAL", "esquerda", "pequeno")
        venda.itens.forEachIndexed { i, it ->
            l.texto(String.format(Locale.US, "%03d %d %s", i + 1, it.produto.codProd, it.produto.descricao))
            l.par("${q(it.qtde)} ${it.produto.unidade} x ${v(it.produto.pVenda)}", v(it.total))
        }
        l.linha()
        l.par("Qtde. total de itens", q(venda.itens.sumOf { it.qtde }))
        l.par("Valor total R$", v(venda.subtotal))
        if (venda.desconto > 0) l.par("Desconto R$", "-" + v(venda.desconto))
        l.par("Valor a pagar R$", v(venda.total))
        l.par("FORMA PAGAMENTO", "VALOR PAGO R$")
        venda.pagamentos.forEach { l.par(it.descricao, v(it.valorEntregue)) }
        if (venda.troco > 0) l.par("Troco R$", v(venda.troco))
        l.linha()
        l.centro("Consulte pela Chave de Acesso em")
        l.centro(nf.urlChave.ifBlank { "portal da SEFAZ-PA" })
        l.texto(nf.chave.chunked(4).joinToString(" "), "centro", "pequeno")
        l.linha()
        val cpf = NfceXml.soNumeros(venda.cpf)
        l.centro(if (cpf.isNotEmpty()) "CONSUMIDOR - CPF $cpf" else "CONSUMIDOR NÃO IDENTIFICADO")
        l.centro("NFC-e nº ${nf.numero}  Série ${nf.serie}")
        l.centro(SimpleDateFormat("dd/MM/yyyy HH:mm:ss", Locale.US).format(quando))
        if (autorizada) l.centro("Protocolo de autorização $protocolo")
        l.qr(nf.qrCode)
        l.centro("Tributos totais incidentes")
        l.centro("(Lei 12.741/2012) R$ " + v(venda.itens.sumOf { arred(it.vlTributos) }))
        l.centro("Caixa $numCx - Operador $codFunc")
        if (!autorizada) l.centro("Venda off-line no POS")
        return JSONObject().put("colunas", COLUNAS).put("linhas", l.a)
    }
}
