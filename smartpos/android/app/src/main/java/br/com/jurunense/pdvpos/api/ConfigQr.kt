package br.com.jurunense.pdvpos.api

import android.os.Build
import org.json.JSONObject

/**
 * QR de configuração gerado pela API em GET /setup (um por caixa do WinThor).
 *
 * Texto compacto: `PDV2030|1|<url>|<numcx>|<numcxfiscal>|<codfilial>|<chave>|<sig>`
 * Também aceita o JSON de GET /setup/caixa/:numcx.
 */
data class ConfigQr(
    val url: String,
    val numCx: Int,
    val numCxFiscal: Int,
    val codFilial: String,
    val chave: String,
    val sig: String,
) {
    /**
     * URL usada pelo OkHttp neste aparelho. No emulador Android o host da LAN do QR
     * (ex.: 10.1.x.x) vira 10.0.2.2; o [url] original continua no corpo do registro (assinatura).
     */
    fun urlConexao(simulado: Boolean): String {
        if (!simulado || !emuladorAndroid()) return url.trimEnd('/')
        return url.trimEnd('/').replace(Regex("""^http://(\d{1,3}\.){3}\d{1,3}"""), "http://10.0.2.2")
    }

    fun corpoRegistro(serial: String): JSONObject = JSONObject()
        .put("serial", serial.trim().uppercase())
        .put("chave", chave)
        .put("numcx", numCx)
        .put("numcxfiscal", numCxFiscal)
        .put("codfilial", codFilial)
        .put("url", url)
        .put("sig", sig)

    companion object {
        fun parse(texto: String): ConfigQr? {
            val t = texto.trim().removePrefix("\uFEFF")
            if (t.isEmpty()) return null
            if (t.startsWith("{")) {
                val o = runCatching { JSONObject(t) }.getOrNull() ?: return null
                if (o.optInt("v") != 1) return null
                val url = o.optString("url").ifBlank { o.optString("texto").let { parse(it)?.url } ?: "" }.trim()
                // Se veio só o campo "texto" do JSON da API, parseia o pipe.
                if (o.has("texto") && !o.has("numcx")) return parse(o.optString("texto"))
                val numCx = o.optInt("numcx")
                val numCxFiscal = o.optInt("numcxfiscal")
                val filial = o.optString("codfilial").trim()
                if (url.isBlank() || numCx <= 0 || numCxFiscal <= 0 || filial.isBlank()) return null
                return ConfigQr(url, numCx, numCxFiscal, filial, o.optString("chave").trim(), o.optString("sig").trim())
            }
            val p = t.split('|')
            if (p.size < 8 || !p[0].equals("PDV2030", ignoreCase = true) || p[1] != "1") return null
            val url = p[2].trim()
            val numCx = p[3].toIntOrNull() ?: return null
            val numCxFiscal = p[4].toIntOrNull() ?: return null
            val filial = p[5].trim()
            if (url.isBlank() || '|' in url || numCx <= 0 || numCxFiscal <= 0 || filial.isBlank()) return null
            return ConfigQr(url, numCx, numCxFiscal, filial, p[6].trim(), p[7].trim())
        }

        private fun emuladorAndroid(): Boolean {
            val fp = Build.FINGERPRINT
            return fp.startsWith("generic") || fp.contains("emulator") ||
                Build.MODEL.contains("Emulator", ignoreCase = true) ||
                Build.MODEL.contains("Android SDK", ignoreCase = true) ||
                Build.PRODUCT.contains("sdk", ignoreCase = true) ||
                Build.MANUFACTURER.contains("Genymotion", ignoreCase = true)
        }
    }
}
