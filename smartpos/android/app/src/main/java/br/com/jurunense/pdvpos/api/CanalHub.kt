package br.com.jurunense.pdvpos.api

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.withTimeoutOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Canal com a API: o servidor consulta o Payment Hub do WinThor e avisa aqui quando o PIX,
 * o cartão ou outra carteira digital foi confirmado, cancelado ou recusado.
 */
class CanalHub(private val api: ApiPdv) {

    private val http = OkHttpClient.Builder()
        .connectTimeout(8, TimeUnit.SECONDS)
        .readTimeout(0, TimeUnit.MILLISECONDS)
        .pingInterval(20, TimeUnit.SECONDS)
        .build()

    @Volatile private var socket: WebSocket? = null
    @Volatile var ligado: Boolean = false
        private set
    @Volatile private var tokenUsado = ""
    private val querLigado = AtomicBoolean(false)
    private val reconectando = AtomicBoolean(false)
    private val abrindo = AtomicBoolean(false)
    private val geracao = AtomicInteger(0)
    private val esperas = ConcurrentHashMap<String, CompletableDeferred<JSONObject>>()
    private val recentes = ConcurrentHashMap<String, JSONObject>()
    @Volatile private var acompanharTx = ""
    @Volatile private var acompanharForma = ""

    fun ligar() {
        querLigado.set(true)
        synchronized(this) {
            val mesmoToken = tokenUsado == api.token && api.token.isNotBlank()
            if (mesmoToken && (ligado || abrindo.get())) return
            abrir()
        }
    }

    fun desligar() {
        querLigado.set(false)
        synchronized(this) {
            geracao.incrementAndGet()
            abrindo.set(false)
            ligado = false
            tokenUsado = ""
            acompanharTx = ""
            acompanharForma = ""
            socket?.close(1000, "saiu")
            socket = null
        }
    }

    /** Pede ao servidor para acompanhar a cobrança (PIX, cartão Hub ou outra carteira). */
    fun acompanhar(transacao: String, forma: String) {
        if (transacao.isBlank()) return
        acompanharTx = transacao
        acompanharForma = forma
        enviarAcompanhar()
    }

    fun pararAcompanhar() {
        acompanharTx = ""
        acompanharForma = ""
    }

    /** Espera o aviso do Hub. Null se o canal cair ou o tempo acabar: aí o POS consulta o GET. */
    suspend fun esperar(transacao: String, tempoMs: Long): JSONObject? {
        recentes.remove(transacao)?.let { return it }
        val pronto = esperas.getOrPut(transacao) { CompletableDeferred() }
        recentes.remove(transacao)?.let {
            pronto.complete(it)
        }
        return try {
            withTimeoutOrNull(tempoMs) { pronto.await() }
        } finally {
            esperas.remove(transacao, pronto)
        }
    }

    private fun enviarAcompanhar() {
        val tx = acompanharTx
        if (tx.isBlank()) return
        socket?.send(
            JSONObject().put("acao", "acompanhar").put("transacao", tx).put("forma", acompanharForma).toString(),
        )
    }

    private fun abrir() {
        if (!querLigado.get() || api.token.isBlank() || api.baseUrl.isBlank()) return
        val minha = geracao.incrementAndGet()
        val anterior = socket
        socket = null
        ligado = false
        abrindo.set(true)
        anterior?.cancel()
        val url = api.baseUrl.trimEnd('/')
            .replaceFirst("https://", "wss://")
            .replaceFirst("http://", "ws://") + "/ws"
        val token = api.token
        tokenUsado = token
        val req = Request.Builder()
            .url(url)
            .header("Authorization", "Bearer $token")
            .build()
        socket = http.newWebSocket(req, object : WebSocketListener() {
            private fun atual(webSocket: WebSocket): Boolean {
                if (geracao.get() != minha) return false
                val atual = socket
                return atual == null || atual === webSocket
            }

            override fun onOpen(webSocket: WebSocket, response: Response) {
                if (!atual(webSocket)) {
                    webSocket.cancel()
                    return
                }
                socket = webSocket
                ligado = true
                abrindo.set(false)
                enviarAcompanhar()
            }

            override fun onMessage(webSocket: WebSocket, text: String) {
                if (!atual(webSocket)) return
                val o = runCatching { JSONObject(text) }.getOrNull() ?: return
                if (o.optString("tipo") != "pagamento") return
                val tx = o.optString("transacao")
                if (tx.isBlank()) return
                recentes[tx] = o
                esperas[tx]?.complete(o)
            }

            override fun onClosing(webSocket: WebSocket, code: Int, reason: String) {
                webSocket.close(code, reason)
            }

            override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                if (!atual(webSocket)) return
                ligado = false
                abrindo.set(false)
                reagendar()
            }

            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                if (!atual(webSocket)) return
                ligado = false
                abrindo.set(false)
                reagendar()
            }
        })
    }

    private fun reagendar() {
        if (!querLigado.get()) return
        if (!reconectando.compareAndSet(false, true)) return
        val minha = geracao.get()
        Thread {
            try {
                Thread.sleep(3000)
            } catch (_: InterruptedException) {
                reconectando.set(false)
                return@Thread
            }
            reconectando.set(false)
            if (querLigado.get() && !ligado && geracao.get() == minha) {
                synchronized(this@CanalHub) {
                    if (querLigado.get() && !ligado && !abrindo.get() && geracao.get() == minha) abrir()
                }
            }
        }.start()
    }
}
