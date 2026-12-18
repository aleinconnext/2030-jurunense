package br.com.jurunense.pdvpos.api

import br.com.jurunense.pdvpos.offline.ApiLocal
import org.json.JSONArray
import org.json.JSONObject

/**
 * As telas chamam sempre as mesmas rotas. On-line vão para a API Delphi; off-line (ou no modo
 * demonstração) quem responde é o caixa do próprio POS ([ApiLocal], sobre o SQLite).
 */
class RoteadorPdv(val online: ApiPdv, var local: ApiLocal) {
    var offline = false

    var baseUrl: String
        get() = online.baseUrl
        set(v) { online.baseUrl = v }
    var token: String
        get() = online.token
        set(v) { online.token = v }

    suspend fun obj(metodo: String, caminho: String, corpo: JSONObject? = null): JSONObject =
        if (offline) local.chamar(metodo, caminho, corpo) as? JSONObject ?: JSONObject()
        else online.obj(metodo, caminho, corpo)

    suspend fun lista(caminho: String): JSONArray =
        if (offline) local.chamar("GET", caminho, null) as? JSONArray ?: JSONArray()
        else online.lista(caminho)

    suspend fun get(caminho: String): Any = if (offline) local.chamar("GET", caminho, null) else online.get(caminho)
    suspend fun post(caminho: String, corpo: JSONObject? = null): Any = obj("POST", caminho, corpo)
    suspend fun put(caminho: String, corpo: JSONObject? = null): Any = obj("PUT", caminho, corpo)
    suspend fun delete(caminho: String, corpo: JSONObject? = null): Any = obj("DELETE", caminho, corpo)
}
