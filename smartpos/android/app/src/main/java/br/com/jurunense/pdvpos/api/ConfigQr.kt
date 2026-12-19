package br.com.jurunense.pdvpos.api

import android.os.Build
import org.json.JSONObject
import java.net.URLDecoder
import java.nio.charset.StandardCharsets

/**
 * QR de configuração gerado pela API em GET /setup (um por caixa do WinThor).
 *
 * Connection string (formato atual):
 * `pdv2030://conectar?url=...&numcx=...&numcxfiscal=...&codfilial=...&chave=...&sig=...`
 * Também aceita o formato antigo `PDV2030|1|...` e o JSON de GET /setup/caixa/:numcx.
 */
data class ConfigQr(
    val url: String,
    val numCx: Int,
    val numCxFiscal: Int,
    val codFilial: String,
    val chave: String,
    val sig: String,
    val conexao: String = "",
) {
    /**
     * URL usada pelo OkHttp neste aparelho. No emulador Android o host da LAN do QR
     * (ex.: 10.1.x.x) vira 10.0.2.2; o [url] original continua no corpo do registro (assinatura).
     */
    fun urlConexao(): String {
        if (!emuladorAndroid()) return url.trimEnd('/')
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
        .put("conexao", conexao.ifBlank { url })

    companion object {
        fun limpar(texto: String?): String =
            texto?.trim()?.removePrefix("\uFEFF")?.trim().orEmpty()

        fun parse(texto: String): ConfigQr? {
            val t = limpar(texto)
            if (t.isEmpty()) return null
            parseConexao(t)?.let { return it }
            if (t.startsWith("{")) {
                val o = runCatching { JSONObject(t) }.getOrNull() ?: return null
                if (o.has("texto") && !o.has("numcx")) return parse(o.optString("texto"))
                if (o.optInt("v") != 1 && !o.has("numcx")) return null
                val url = o.optString("url").trim()
                val numCx = o.optInt("numcx")
                val numCxFiscal = o.optInt("numcxfiscal")
                val filial = o.optString("codfilial").trim()
                if (url.isBlank() || numCx <= 0 || numCxFiscal <= 0 || filial.isBlank()) return null
                return ConfigQr(
                    url, numCx, numCxFiscal, filial,
                    o.optString("chave").trim(), o.optString("sig").trim(), t,
                )
            }
            val p = t.split('|')
            if (p.size < 8 || !p[0].equals("PDV2030", ignoreCase = true) || p[1] != "1") return null
            val url = p[2].trim()
            val numCx = p[3].toIntOrNull() ?: return null
            val numCxFiscal = p[4].toIntOrNull() ?: return null
            val filial = p[5].trim()
            if (url.isBlank() || '|' in url || numCx <= 0 || numCxFiscal <= 0 || filial.isBlank()) return null
            return ConfigQr(url, numCx, numCxFiscal, filial, p[6].trim(), p[7].trim(), t)
        }

        private fun queryCampo(query: String, nome: String): String {
            query.split('&').forEach { par ->
                val i = par.indexOf('=')
                if (i <= 0) return@forEach
                if (par.substring(0, i).equals(nome, ignoreCase = true)) {
                    return runCatching {
                        URLDecoder.decode(par.substring(i + 1), StandardCharsets.UTF_8.name())
                    }.getOrDefault(par.substring(i + 1)).trim()
                }
            }
            return ""
        }

        private fun parseConexao(t: String): ConfigQr? {
            val q = when {
                t.contains('?') -> t.substringAfter('?')
                t.contains("numcx=") && t.contains("sig=") -> t
                else -> return null
            }
            if (!t.startsWith("pdv2030:", ignoreCase = true) &&
                !(t.contains("numcx=") && t.contains("sig="))
            ) return null
            val url = queryCampo(q, "url")
            val numCx = queryCampo(q, "numcx").toIntOrNull() ?: 0
            val numCxFiscal = queryCampo(q, "numcxfiscal").toIntOrNull() ?: 0
            val filial = queryCampo(q, "codfilial")
            val sig = queryCampo(q, "sig")
            if (url.isBlank() || numCx <= 0 || numCxFiscal <= 0 || filial.isBlank() || sig.isBlank()) return null
            return ConfigQr(url, numCx, numCxFiscal, filial, queryCampo(q, "chave"), sig, t)
        }

        fun emuladorAndroid(): Boolean {
            val fp = Build.FINGERPRINT
            return fp.startsWith("generic") || fp.contains("emulator") ||
                Build.MODEL.contains("Emulator", ignoreCase = true) ||
                Build.MODEL.contains("Android SDK", ignoreCase = true) ||
                Build.PRODUCT.contains("sdk", ignoreCase = true) ||
                Build.MANUFACTURER.contains("Genymotion", ignoreCase = true)
        }
    }
}
