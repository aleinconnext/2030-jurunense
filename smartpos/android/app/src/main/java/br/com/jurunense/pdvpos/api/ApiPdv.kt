package br.com.jurunense.pdvpos.api

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener
import java.io.IOException
import java.util.concurrent.TimeUnit

/** Erro devolvido pela API Delphi ({"erro": "..."}). status 0 = sem conexão. */
class ApiErro(val status: Int, mensagem: String) : Exception(mensagem) {
    val precisaSupervisor: Boolean
        get() = status == 403 && (message ?: "").contains("supervisor", ignoreCase = true)
}

/** Cliente da API REST do PDV (smartpos/api). Guarda o token da sessão do caixa. */
open class ApiPdv(var baseUrl: String) {

    var token: String = ""

    private val http = OkHttpClient.Builder()
        .connectTimeout(8, TimeUnit.SECONDS)
        // Finalizar a venda espera SEFAZ + WinThor.
        .readTimeout(90, TimeUnit.SECONDS)
        .build()

    /** Carga (páginas grandes do Oracle) e envio da fila: podem levar minutos. */
    private val httpLento = http.newBuilder().readTimeout(30, TimeUnit.MINUTES).build()

    private val json = "application/json; charset=utf-8".toMediaType()

    suspend fun get(caminho: String): Any = chamar("GET", caminho, null)
    suspend fun post(caminho: String, corpo: JSONObject? = null): Any = chamar("POST", caminho, corpo ?: JSONObject())
    suspend fun put(caminho: String, corpo: JSONObject? = null): Any = chamar("PUT", caminho, corpo ?: JSONObject())
    suspend fun delete(caminho: String, corpo: JSONObject? = null): Any = chamar("DELETE", caminho, corpo ?: JSONObject())

    suspend fun obj(metodo: String, caminho: String, corpo: JSONObject? = null): JSONObject =
        chamar(metodo, caminho, corpo) as? JSONObject ?: JSONObject()

    suspend fun lista(caminho: String): JSONArray = get(caminho) as? JSONArray ?: JSONArray()

    private suspend fun chamar(metodo: String, caminho: String, corpo: JSONObject?): Any =
        withContext(Dispatchers.IO) {
            val req = Request.Builder()
                .url(baseUrl.trimEnd('/') + caminho)
                .header("Accept", "application/json")
                .apply { if (token.isNotEmpty()) header("Authorization", "Bearer $token") }
                .method(metodo, corpo?.toString()?.toRequestBody(json))
                .build()
            try {
                (if (caminho.startsWith("/carga/") || caminho == "/sync/eventos") httpLento else http).newCall(req).execute().use { resp ->
                    val texto = resp.body?.string().orEmpty()
                    val valor: Any = if (texto.isBlank()) JSONObject() else JSONTokener(texto).nextValue()
                    if (!resp.isSuccessful) {
                        val msg = (valor as? JSONObject)?.optString("erro").takeUnless { it.isNullOrBlank() }
                            ?: "Erro ${resp.code}"
                        throw ApiErro(resp.code, msg)
                    }
                    valor
                }
            } catch (e: IOException) {
                throw ApiErro(0, "Sem conexão com o servidor da loja. Confira o Wi-Fi.\n${e.message}")
            }
        }
}
