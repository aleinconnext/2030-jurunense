package br.com.jurunense.pdvpos.offline

import br.com.jurunense.pdvpos.api.ApiErro
import br.com.jurunense.pdvpos.api.ApiPdv
import br.com.jurunense.pdvpos.local.BancoLocal
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject

/**
 * Manda ao servidor a fila de eventos do POS (_EVENTOS) na ordem em que aconteceram: vendas, sangrias e
 * suprimentos, abertura e fechamento do caixa. O servidor grava no WinThor e não duplica se o mesmo
 * evento chegar de novo (rede caiu antes da resposta). Para no primeiro que não passar, para não pular a
 * ordem: "tentarDepois" (SEFAZ ou WinThor fora) fica PENDENTE; recusa de regra fica ERRO, com a mensagem.
 */
class Sincronizador(private val api: ApiPdv, private val banco: BancoLocal) {

    data class Resultado(val enviados: Int, val pendentes: Int, val mensagens: List<String>, val semServidor: Boolean)

    private val trava = Mutex()

    suspend fun enviar(): Resultado = trava.withLock {
        withContext(Dispatchers.IO) {
            var enviados = 0
            val msgs = mutableListOf<String>()
            var semServidor = false
            loop@ while (true) {
                val lote = banco.eventosPendentes(20)
                if (lote.isEmpty()) break
                val eventos = JSONArray()
                lote.forEach { eventos.put(it.payload) }
                val r = try {
                    api.obj("POST", "/sync/eventos", JSONObject().put("eventos", eventos))
                } catch (e: ApiErro) {
                    if (e.status == 401) throw e // token vencido: o app registra de novo e repete
                    if (e.status == 0) semServidor = true
                    msgs += e.message ?: "Erro no servidor"
                    break@loop
                }
                val res = r.optJSONArray("resultados") ?: JSONArray()
                for (i in 0 until res.length()) {
                    val x = res.getJSONObject(i)
                    val ev = lote.getOrNull(i) ?: break
                    if (x.optBoolean("ok")) {
                        banco.marcarEvento(ev.seq, "OK", x.optString("mensagem"), x)
                        if (ev.tipo == "venda") marcarNota(ev.payload, x)
                        enviados++
                    } else {
                        banco.marcarEvento(ev.seq, if (x.optBoolean("tentarDepois")) "PENDENTE" else "ERRO", x.optString("mensagem"), x)
                        msgs += descricao(ev) + ": " + x.optString("mensagem")
                        break@loop
                    }
                }
                if (res.length() < lote.size) break
            }
            Resultado(enviados, banco.qtdePendentes(), msgs, semServidor)
        }
    }

    private fun descricao(ev: BancoLocal.Evento) = when (ev.tipo) {
        "venda" -> "Nota ${ev.payload.optInt("numNota")}"
        "movimento" -> if (ev.payload.optJSONObject("detalhe")?.optString("TIPO") == "A") "Sangria" else "Suprimento"
        "abertura" -> "Abertura do caixa"
        "fechamento" -> "Fechamento do caixa"
        else -> ev.tipo
    }

    /** A nota entrou no WinThor: NFSAID do POS fica como no caixa Windows depois do envio. */
    private fun marcarNota(p: JSONObject, r: JSONObject) {
        val nf = r.optJSONObject("nfce") ?: JSONObject()
        val db = banco.writableDatabase
        val cv = android.content.ContentValues().apply {
            put("NUMTRANSVENDA", r.optLong("numTransVenda"))
            put("JAVALIDOU", "S")
            if (nf.optBoolean("autorizada")) {
                put("SITUACAONFCE", "100")
                nf.optString("protocolo").takeIf { it.isNotBlank() }?.let { put("PROTOCOLONFCE", it) }
            }
        }
        val existentes = banco.colunas("NFSAID")
        val filtrado = android.content.ContentValues()
        for (k in cv.keySet()) if (k in existentes) filtrado.put(k, cv.getAsString(k))
        if (filtrado.size() > 0) db.update("NFSAID", filtrado, "NUMNOTA = ?", arrayOf(p.optInt("numNota").toString()))
    }
}
