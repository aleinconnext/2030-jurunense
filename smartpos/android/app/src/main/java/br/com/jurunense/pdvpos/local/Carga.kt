package br.com.jurunense.pdvpos.local

import android.content.Context
import br.com.jurunense.pdvpos.api.ApiPdv
import br.com.jurunense.pdvpos.fiscal.Base64Puro
import br.com.jurunense.pdvpos.fiscal.CertificadoPos
import br.com.jurunense.pdvpos.fiscal.ConfigNfce
import br.com.jurunense.pdvpos.fiscal.QrNfce
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Carga de dados do POS (o F5 do caixa Windows), direto do WinThor, sem banco no servidor:
 *
 *  1. POST /carga/plano: o POS manda o PARAMETRO dele (ULTIMAATU*, DATAHORAULTIMACARGA); o servidor ativa a
 *     carga do dia no PCCAIXA deste caixa (como o F5) e devolve as etapas: tabela, chaves e se é carga
 *     completa ("substituir") ou só o que mudou ("atualizar").
 *  2. POST /carga/pagina: as linhas de cada etapa, com os mesmos SELECTs do F5.
 *     "substituir" grava numa tabela nova e troca só no fim; "atualizar" grava por cima pelas chaves (o
 *     UPDATE OR INSERT ... MATCHING do Firebird).
 *  3. POST /carga/confirmar: só depois de tudo gravado, os flags do PCCAIXA voltam a 'N' e o POS grava as
 *     datas da carga no PARAMETRO. Se a rede cair no meio, a próxima carga repete o mesmo período.
 *  4. GET /contexto: PARAMETRO do caixa, dados fiscais, certificado A1 e a estrutura das tabelas de movimento.
 */
class Carga(private val ctx: Context, private val api: ApiPdv, private val banco: BancoLocal) {

    data class Resumo(val linhas: Map<String, Int>, val avisos: List<String>, val pendente: Boolean)

    suspend fun executar(completa: Boolean, flags: List<String> = emptyList(), progresso: (String) -> Unit): Resumo =
        withContext(Dispatchers.IO) {
        val avisos = mutableListOf<String>()
        val linhas = linkedMapOf<String, Int>()

        progresso("Perguntando ao WinThor o que mudou…")
        val corpo = JSONObject().put("parametro", banco.valoresDoPos()).put("completa", completa)
        if (flags.isNotEmpty()) corpo.put("flags", JSONArray(flags))
        val plano = api.obj("POST", "/carga/plano", corpo)
        val limite = plano.optInt("limiteRegistros")
        if (limite > 0) avisos += "Teste: no máximo $limite registro(s) por tabela."
        val etapas = plano.optJSONArray("etapas") ?: JSONArray()
        for (i in 0 until etapas.length()) {
            val e = etapas.getJSONObject(i)
            progresso("Copiando ${e.getString("tabela")}…")
            linhas[e.getString("tabela")] = copiarEtapa(e, progresso)
        }
        banco.writableDatabase.let { banco.criarIndices(it) }
        banco.limparCacheColunas()

        val confirmar = plano.optJSONArray("confirmar") ?: JSONArray()
        if (confirmar.length() > 0) {
            progresso("Confirmando a carga no WinThor…")
            val r = api.obj("POST", "/carga/confirmar",
                JSONObject().put("flags", confirmar).put("parametro", banco.valoresDoPos()))
            val db = banco.writableDatabase
            for (c in listOf("ULTIMAATUCLI", "ULTIMAATUPROD", "ULTIMAATUPRECO", "DATAHORAULTIMACARGA"))
                if (r.has(c)) banco.definirParametro(db, c, r.opt(c))
        }

        atualizarContexto(avisos, progresso)
        banco.salvarConfig("ultimaCarga", SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.US).format(Date()))
        Resumo(linhas, avisos, plano.optBoolean("pendente"))
        }

    private suspend fun copiarEtapa(e: JSONObject, progresso: (String) -> Unit): Int {
        val tabela = e.getString("tabela")
        val substituir = e.optString("modo") == "substituir"
        val chaves = (0 until (e.optJSONArray("chaves")?.length() ?: 0)).map { e.getJSONArray("chaves").getString(it) }
        val destino = if (substituir) "${tabela}__NOVA" else tabela
        val db = banco.writableDatabase
        if (substituir) db.execSQL("DROP TABLE IF EXISTS \"$destino\"")
        var total = 0
        var pagina = 0
        var nomes: List<String> = emptyList()
        var tipos: List<String> = emptyList()
        while (true) {
            val r = api.obj("POST", "/carga/pagina", JSONObject().put("etapa", e.getString("id")).put("pagina", pagina)
                .put("tamanho", 3000).put("parametro", banco.valoresDoPos()))
            val colunas = r.optJSONArray("colunas") ?: JSONArray()
            if (pagina == 0) {
                banco.garantirColunas(db, destino, colunas)
                nomes = (0 until colunas.length()).map { colunas.getJSONObject(it).getString("nome") }
                tipos = (0 until colunas.length()).map { colunas.getJSONObject(it).optString("tipo", "TEXT") }
                if (!substituir) e.optString("apagarOnde").takeIf { it.isNotBlank() }?.let { db.execSQL("DELETE FROM \"$destino\" WHERE $it") }
            }
            val ls = r.optJSONArray("linhas") ?: JSONArray()
            val excluir = r.optJSONArray("excluir") ?: JSONArray()
            val insert = db.compileStatement(
                "INSERT INTO \"$destino\" (${nomes.joinToString(",") { "\"$it\"" }}) VALUES (${nomes.joinToString(",") { "?" }})"
            )
            val apagar = if (chaves.isEmpty() || substituir) null else db.compileStatement(
                "DELETE FROM \"$destino\" WHERE " + chaves.joinToString(" AND ") { "\"$it\" = ?" }
            )
            val idxChaves = chaves.map { nomes.indexOf(it) }
            db.beginTransaction()
            try {
                for (i in 0 until excluir.length()) {
                    val k = excluir.getJSONArray(i)
                    apagar?.let { st -> st.clearBindings(); for (c in chaves.indices) ligar(st, c + 1, k.opt(c), "TEXT"); st.executeUpdateDelete() }
                }
                for (i in 0 until ls.length()) {
                    val l = ls.getJSONArray(i)
                    if (apagar != null && idxChaves.all { it >= 0 }) {
                        apagar.clearBindings()
                        idxChaves.forEachIndexed { c, idx -> ligar(apagar, c + 1, l.opt(idx), tipos[idx]) }
                        apagar.executeUpdateDelete()
                    }
                    insert.clearBindings()
                    for (c in nomes.indices) ligar(insert, c + 1, l.opt(c), tipos[c])
                    insert.executeInsert()
                }
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
            total += ls.length()
            progresso("Copiando $tabela… $total")
            if (r.optBoolean("fim", true) || ls.length() == 0) break
            pagina++
        }
        if (substituir) {
            db.beginTransaction()
            try {
                db.execSQL("DROP TABLE IF EXISTS \"$tabela\"")
                db.execSQL("ALTER TABLE \"$destino\" RENAME TO \"$tabela\"")
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
        }
        banco.limparCacheColunas()
        return total
    }

    private fun ligar(st: android.database.sqlite.SQLiteStatement, i: Int, v: Any?, tipo: String) {
        when {
            v == null || v == JSONObject.NULL -> st.bindNull(i)
            v is Number && tipo == "INTEGER" -> st.bindLong(i, v.toLong())
            v is Number -> st.bindDouble(i, v.toDouble())
            else -> st.bindString(i, v.toString())
        }
    }

    /** PARAMETRO, dados fiscais e certificado do caixa; cria as tabelas de movimento. */
    suspend fun atualizarContexto(avisos: MutableList<String>, progresso: (String) -> Unit) {
        progresso("Dados do caixa e certificado…")
        val contexto = api.obj("GET", "/contexto")
        val db = banco.writableDatabase
        val estrutura = contexto.optJSONArray("estrutura") ?: JSONArray()
        for (i in 0 until estrutura.length()) {
            val t = estrutura.getJSONObject(i)
            banco.garantirColunas(db, t.getString("tabela"), t.getJSONArray("colunas"))
        }
        banco.garantirParametro(db)
        contexto.optJSONObject("parametro")?.let { par ->
            for (k in par.keys()) if (k.uppercase() !in banco.colunasDoPos) banco.definirParametro(db, k, par.opt(k))
        }

        val nfce = contexto.optJSONObject("nfce") ?: JSONObject()
        val pfx = nfce.optString("pfxBase64")
        if (pfx.isNotBlank() && pfx != "null") {
            try {
                avisos += "Certificado: " + CertificadoPos.importar(ctx, Base64Puro.decode(pfx), nfce.optString("senhaPfx"))
            } catch (e: Exception) {
                avisos += "Não foi possível guardar o certificado A1 no POS: ${e.message}"
            }
        } else avisos += "A rotina 535 não tem certificado A1: o POS não consegue emitir NFC-e."
        // Certificado e senha não ficam no SQLite.
        nfce.remove("pfxBase64"); nfce.remove("senhaPfx")
        testarQrCode(contexto)?.let { avisos += it }

        // Numeração: o POS é o dono. O sugerido (maior número da série no WinThor + 1) só vale se for maior,
        // como num POS novo ou reinstalado.
        val sugerido = contexto.optJSONObject("caixa")?.optInt("proxNumNotaSugerido") ?: 0
        val local = banco.proxNumNota()
        if (sugerido > local) banco.definirParametro(db, "PROXNUMAUX", sugerido)
        if ((banco.parametro("PROXNUMCOO")?.toIntOrNull() ?: 0) <= 0) banco.definirParametro(db, "PROXNUMCOO", 1)
        banco.salvarConfig("contexto", contexto.apply { remove("parametro"); remove("estrutura") }.toString())
        banco.limparCacheColunas()
    }

    /** Confere o cálculo do QR Code do POS com o do ACBr do servidor. */
    private fun testarQrCode(contexto: JSONObject): String? {
        val n = contexto.optJSONObject("nfce") ?: return null
        val t = n.optJSONObject("testeQrCode") ?: return null
        val cfg = configNfce(n)
        val cUF = contexto.optJSONObject("emitente")?.optInt("cUF") ?: 15
        val quando = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).parse(t.getString("dhEmi")) ?: Date()
        val meu = QrNfce.url(cfg, cUF, t.getString("chave"), quando, t.getDouble("vNF"), t.getString("digestValue"))
        val ok = meu == t.getString("qrCode")
        banco.salvarConfig("qrTesteOk", ok.toString())
        return if (ok) null else "Atenção: o QR Code do POS difere do ACBr do servidor. POS: $meu · ACBr: ${t.getString("qrCode")}"
    }

    companion object {
        fun configNfce(n: JSONObject) = ConfigNfce(
            tpAmb = n.optString("tpAmb", "2"), serie = n.optInt("serie", 1), verProc = n.optString("verProc"),
            idCSC = n.optString("idCSC"), csc = n.optString("csc"), urlQrCode = n.optString("urlQrCode"),
            urlChave = n.optString("urlChave"), vinculaPagtoNFe = n.optBoolean("vinculaPagtoNFe"),
        )
    }
}
