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
 * Carga de dados do POS, como o F5 do PDV Delphi: o servidor importa do WinThor para o GDB deste caixa
 * (TRepoImportacao) e o POS copia do GDB para o SQLite só as tabelas e colunas que usa.
 * Cada tabela entra numa tabela nova e só troca a antiga no fim, numa transação: se a rede cair no
 * meio, o POS continua com a carga anterior.
 */
class Carga(private val ctx: Context, private val api: ApiPdv, private val banco: BancoLocal) {

    data class Resumo(val linhas: Map<String, Int>, val avisos: List<String>)

    suspend fun executar(forcar: Boolean, progresso: (String) -> Unit): Resumo = withContext(Dispatchers.IO) {
        val avisos = mutableListOf<String>()
        progresso("Carga do WinThor no servidor (F5)…")
        val f5 = api.obj("POST", "/sync/carga", JSONObject().put("forcar", forcar))
        f5.optString("erros").takeIf { it.isNotBlank() }?.let { avisos += "Carga no servidor: $it" }
        if (!f5.optBoolean("executou")) avisos += "Não havia carga pendente no WinThor; o POS copiou o que o caixa já tinha."

        val schema = api.lista("/sync/schema")
        val linhas = linkedMapOf<String, Int>()
        for (i in 0 until schema.length()) {
            val t = schema.getJSONObject(i)
            val nome = t.getString("tabela")
            val colunas = t.getJSONArray("colunas")
            if (t.optBoolean("movimento")) {
                // Tabelas da venda: o POS cria vazias e grava a venda off-line nelas (não apaga o que há).
                banco.writableDatabase.let { banco.criarTabela(it, nome, colunas) }
                continue
            }
            progresso("Copiando $nome…")
            linhas[nome] = copiarTabela(nome, colunas, progresso)
        }
        banco.writableDatabase.let { banco.criarIndices(it) }
        banco.limparCacheColunas()

        progresso("Dados do caixa e certificado…")
        val contexto = api.obj("GET", "/sync/contexto")
        val nfce = contexto.optJSONObject("nfce") ?: JSONObject()
        val pfx = nfce.optString("pfxBase64")
        if (pfx.isNotBlank() && pfx != "null") {
            try {
                avisos += "Certificado: " + CertificadoPos.importar(ctx, Base64Puro.decode(pfx), nfce.optString("senhaPfx"))
            } catch (e: Exception) {
                avisos += "Não foi possível guardar o certificado A1 no POS: ${e.message}"
            }
        } else avisos += "A rotina 535 não tem certificado A1: o POS não consegue emitir NFC-e off-line."
        // Certificado e senha não ficam no SQLite.
        nfce.remove("pfxBase64"); nfce.remove("senhaPfx")
        testarQrCode(contexto)?.let { avisos += it }

        // Numeração: com vendas off-line ainda na fila, o POS mantém o próprio número (o servidor ainda não sabe delas).
        val proxServidor = contexto.optJSONObject("caixa")?.optInt("proxNumNota") ?: 0
        val proxLocal = banco.config("proxNumNota")?.toIntOrNull() ?: 0
        val prox = if (banco.qtdePendentes() > 0) maxOf(proxLocal, proxServidor) else proxServidor
        banco.salvarConfig("proxNumNota", prox.toString())
        banco.salvarConfig("contexto", contexto.toString())
        banco.salvarConfig("ultimaCarga", SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.US).format(Date()))
        Resumo(linhas, avisos)
    }

    private suspend fun copiarTabela(nome: String, colunas: JSONArray, progresso: (String) -> Unit): Int {
        val nova = "${nome}__NOVA"
        val db = banco.writableDatabase
        db.execSQL("DROP TABLE IF EXISTS \"$nova\"")
        banco.criarTabela(db, nova, colunas)
        val nomes = (0 until colunas.length()).map { colunas.getJSONObject(it).getString("nome") }
        val tipos = (0 until colunas.length()).map { colunas.getJSONObject(it).optString("tipo", "TEXT") }
        val insert = db.compileStatement(
            "INSERT INTO \"$nova\" (${nomes.joinToString(",") { "\"$it\"" }}) VALUES (${nomes.joinToString(",") { "?" }})"
        )
        var total = 0
        var pagina = 0
        while (true) {
            val r = api.obj("GET", "/sync/tabelas/$nome?pagina=$pagina&tamanho=3000")
            val ls = r.optJSONArray("linhas") ?: JSONArray()
            db.beginTransaction()
            try {
                for (i in 0 until ls.length()) {
                    val l = ls.getJSONArray(i)
                    insert.clearBindings()
                    for (c in nomes.indices) {
                        val v = l.opt(c)
                        when {
                            v == null || v == JSONObject.NULL -> insert.bindNull(c + 1)
                            v is Number && tipos[c] == "INTEGER" -> insert.bindLong(c + 1, v.toLong())
                            v is Number -> insert.bindDouble(c + 1, v.toDouble())
                            else -> insert.bindString(c + 1, v.toString())
                        }
                    }
                    insert.executeInsert()
                }
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
            total += ls.length()
            progresso("Copiando $nome… $total")
            if (r.optBoolean("fim", true) || ls.length() == 0) break
            pagina++
        }
        db.beginTransaction()
        try {
            db.execSQL("DROP TABLE IF EXISTS \"$nome\"")
            db.execSQL("ALTER TABLE \"$nova\" RENAME TO \"$nome\"")
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return total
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
