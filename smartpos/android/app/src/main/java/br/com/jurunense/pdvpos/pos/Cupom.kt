package br.com.jurunense.pdvpos.pos

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.Typeface
import org.json.JSONObject

/**
 * Desenha o cupom que a API manda ({"colunas":32,"linhas":[...]}, ver smartpos/api/src/uApi.Danfe.pas)
 * num Bitmap de 378 px (máximo da impressora Getnet para alinhar a imagem). O mesmo Bitmap vai para a
 * impressora do POS e para a prévia na tela.
 */
object Cupom {
    const val LARGURA = 378
    private const val MARGEM = 4

    fun desenhar(cupom: JSONObject): Bitmap {
        val colunas = cupom.optInt("colunas", 32)
        val linhas = cupom.optJSONArray("linhas") ?: return Bitmap.createBitmap(LARGURA, 10, Bitmap.Config.ARGB_8888)
        val normal = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.BLACK
            typeface = Typeface.MONOSPACE
        }
        // Tamanho da fonte para caber exatamente "colunas" caracteres na largura útil.
        normal.textSize = 20f
        val largChar = normal.measureText("M")
        normal.textSize = 20f * (LARGURA - 2 * MARGEM) / (largChar * colunas)
        val pequeno = Paint(normal).apply { textSize = normal.textSize * 0.85f }
        val grande = Paint(normal).apply {
            textSize = normal.textSize * 1.35f
            typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
        }
        val tracejado = Paint().apply {
            color = Color.BLACK
            strokeWidth = 2f
            pathEffect = DashPathEffect(floatArrayOf(6f, 4f), 0f)
        }

        // 1ª passada mede a altura, 2ª desenha.
        fun passar(canvas: Canvas?): Int {
            var y = 8f
            for (i in 0 until linhas.length()) {
                val l = linhas.getJSONObject(i)
                when (l.optString("tipo")) {
                    "linha" -> {
                        y += 8f
                        canvas?.drawLine(MARGEM.toFloat(), y, (LARGURA - MARGEM).toFloat(), y, tracejado)
                        y += 10f
                    }
                    "qrcode" -> {
                        val mods = l.optJSONArray("modulos")
                        if (mods != null && mods.length() > 0) {
                            val n = mods.length()
                            val escala = maxOf(1, 240 / n)
                            val x0 = (LARGURA - n * escala) / 2f
                            val p = Paint().apply { color = Color.BLACK }
                            for (r in 0 until n) {
                                val row = mods.getString(r)
                                for (c in row.indices) if (row[c] == '1')
                                    canvas?.drawRect(x0 + c * escala, y + r * escala, x0 + (c + 1) * escala, y + (r + 1) * escala, p)
                            }
                            y += n * escala + 8f
                        }
                    }
                    else -> {
                        val paint = when (l.optString("tamanho")) {
                            "grande" -> grande
                            "pequeno" -> pequeno
                            else -> normal
                        }
                        for (trecho in quebrar(l.optString("texto"), paint)) {
                            y += paint.textSize * 1.15f
                            val w = paint.measureText(trecho)
                            val x = when (l.optString("alinhamento")) {
                                "centro" -> (LARGURA - w) / 2f
                                "direita" -> LARGURA - MARGEM - w
                                else -> MARGEM.toFloat()
                            }
                            canvas?.drawText(trecho, x, y, paint)
                        }
                        y += 2f
                    }
                }
            }
            return (y + 40f).toInt()
        }

        val altura = passar(null)
        val bmp = Bitmap.createBitmap(LARGURA, altura, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        canvas.drawColor(Color.WHITE)
        passar(canvas)
        return bmp
    }

    private fun quebrar(texto: String, paint: Paint): List<String> {
        val max = LARGURA - 2 * MARGEM
        if (paint.measureText(texto) <= max) return listOf(texto)
        val saida = mutableListOf<String>()
        var atual = ""
        for (palavra in texto.split(' ')) {
            val teste = if (atual.isEmpty()) palavra else "$atual $palavra"
            if (paint.measureText(teste) <= max) {
                atual = teste
            } else {
                if (atual.isNotEmpty()) saida += atual
                atual = palavra
                while (paint.measureText(atual) > max) {
                    var n = atual.length
                    while (n > 1 && paint.measureText(atual, 0, n) > max) n--
                    saida += atual.substring(0, n)
                    atual = atual.substring(n)
                }
            }
        }
        if (atual.isNotEmpty()) saida += atual
        return saida
    }
}
