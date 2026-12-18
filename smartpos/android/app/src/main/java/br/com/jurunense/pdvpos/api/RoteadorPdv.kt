package br.com.jurunense.pdvpos.api

import br.com.jurunense.pdvpos.offline.ApiLocal
import org.json.JSONArray
import org.json.JSONObject

/**
 * As telas chamam sempre as mesmas rotas, e quem responde é sempre o caixa do próprio POS ([ApiLocal],
 * sobre o SQLite). O servidor da loja só é chamado por dentro do caixa (NFC-e, PIX, venda assistida), pela
 * carga e pela fila de eventos. No modo demonstração [local] aponta para o banco de exemplo.
 */
class RoteadorPdv(var local: ApiLocal) {
    suspend fun obj(metodo: String, caminho: String, corpo: JSONObject? = null): JSONObject =
        local.chamar(metodo, caminho, corpo) as? JSONObject ?: JSONObject()

    suspend fun lista(caminho: String): JSONArray = local.chamar("GET", caminho, null) as? JSONArray ?: JSONArray()

    suspend fun post(caminho: String, corpo: JSONObject? = null): Any = obj("POST", caminho, corpo)
    suspend fun delete(caminho: String, corpo: JSONObject? = null): Any = obj("DELETE", caminho, corpo)
}
