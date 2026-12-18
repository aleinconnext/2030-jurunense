package br.com.jurunense.pdvpos.offline

import br.com.jurunense.pdvpos.api.ApiErro
import br.com.jurunense.pdvpos.api.ApiPdv
import br.com.jurunense.pdvpos.local.BancoLocal
import org.json.JSONObject

/**
 * Manda ao servidor as vendas feitas off-line, na ordem dos números (o servidor grava cada uma com o
 * mesmo número no GDB do caixa). Para na primeira que o servidor recusar, para não deixar buraco na
 * numeração. Uma nota que já entrou no GDB mas ainda não foi autorizada fica "GRAVADA" e é reenviada
 * (o servidor só retransmite o XML).
 */
class EnvioVendas(private val api: ApiPdv, private val banco: BancoLocal) {

    data class Resultado(val enviadas: Int, val autorizadas: Int, val pendentes: Int, val mensagens: List<String>)

    suspend fun enviar(): Resultado {
        var enviadas = 0
        var autorizadas = 0
        val msgs = mutableListOf<String>()
        var proxServidor = 0
        for (p in banco.pendentes()) {
            val num = p.optInt("numNota")
            if (p.optBoolean("demonstracao")) { banco.marcarFila(num, "OK", "demonstração: não vai ao servidor"); continue }
            val corpo = JSONObject(p.toString()).apply { remove("_estado"); remove("_mensagem"); remove("demonstracao") }
            try {
                val r = api.obj("POST", "/sync/vendas", corpo)
                enviadas++
                proxServidor = r.optInt("proxNumNota")
                if (r.optBoolean("autorizada")) {
                    autorizadas++
                    banco.marcarFila(num, "OK", "Autorizada · protocolo ${r.optString("protocolo")}" +
                        if (r.optBoolean("enviadaWinThor")) " · enviada ao WinThor" else "")
                } else {
                    banco.marcarFila(num, "GRAVADA", r.optString("mensagemNFCe").ifBlank { "Gravada no caixa; SEFAZ pendente" })
                    msgs += "Nota $num gravada no caixa; a SEFAZ ainda não autorizou: ${r.optString("mensagemNFCe")}"
                }
            } catch (e: ApiErro) {
                if (e.status == 0) { msgs += "Sem conexão com o servidor."; break }
                banco.marcarFila(num, "ERRO", e.message ?: "erro")
                msgs += "Nota $num recusada pelo servidor: ${e.message}"
                break
            }
        }
        val pend = banco.qtdePendentes()
        // Sem nada na fila, a numeração volta a ser a do servidor (que já sabe de todas as notas).
        if (pend == 0 && proxServidor > 0) banco.salvarConfig("proxNumNota", proxServidor.toString())
        return Resultado(enviadas, autorizadas, pend, msgs)
    }
}
