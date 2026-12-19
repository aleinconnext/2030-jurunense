package br.com.jurunense.pdvpos.local

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import org.json.JSONArray
import org.json.JSONObject

/**
 * SQLite do POS: o banco do caixa. Tem as mesmas tabelas e colunas do Firebird do caixa Windows (só as que
 * o POS usa). Os cadastros vêm da carga (colunas dos SELECTs do F5); PARAMETRO e as tabelas de movimento
 * (NFSAID, SAIDAI, CRECEBER, PCDETALHECUPOM...) vêm da estrutura que o servidor manda no /contexto.
 *
 * O POS é dono da numeração: PARAMETRO.PROXNUMAUX (NFC-e) e PROXNUMCOO (sangria/suprimento), e das datas da
 * carga (ULTIMAATU*, DATAHORAULTIMACARGA). O servidor não guarda nada disso.
 *
 * Tabelas próprias do POS (prefixo _):
 *   _CONFIG   chave/valor (contexto do caixa, data da última carga);
 *   _EVENTOS  o que o WinThor ainda precisa receber, na ordem (venda, movimento, abertura, fechamento).
 */
class BancoLocal(context: Context, nome: String = "pdv2030.db") : SQLiteOpenHelper(context, nome, null, 2) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("CREATE TABLE IF NOT EXISTS _CONFIG (CHAVE TEXT PRIMARY KEY, VALOR TEXT)")
        criarEventos(db)
    }

    private fun criarEventos(db: SQLiteDatabase) {
        db.execSQL(
            "CREATE TABLE IF NOT EXISTS _EVENTOS (SEQ INTEGER PRIMARY KEY AUTOINCREMENT, ID TEXT UNIQUE, TIPO TEXT, " +
                "CRIADO TEXT, PAYLOAD TEXT, ESTADO TEXT, MENSAGEM TEXT, TENTATIVAS INTEGER DEFAULT 0, RESPOSTA TEXT)"
        )
    }

    /** Versão 1 tinha a _FILA (vendas off-line para o servidor antigo, com GDB): vira _EVENTOS. */
    override fun onUpgrade(db: SQLiteDatabase, old: Int, new: Int) {
        criarEventos(db)
        if (old < 2 && existeTabelaEm(db, "_FILA")) {
            db.rawQuery("SELECT NUMNOTA, CRIADO, PAYLOAD FROM _FILA WHERE ESTADO <> 'OK' ORDER BY NUMNOTA", null).use { c ->
                while (c.moveToNext()) {
                    val p = JSONObject(c.getString(2)).put("tipo", "venda").put("id", "venda-${c.getInt(0)}")
                    db.insert("_EVENTOS", null, ContentValues().apply {
                        put("ID", p.getString("id")); put("TIPO", "venda"); put("CRIADO", c.getString(1))
                        put("PAYLOAD", p.toString()); put("ESTADO", "PENDENTE"); put("MENSAGEM", "")
                    })
                }
            }
            db.execSQL("DROP TABLE _FILA")
        }
    }

    // ---------- _CONFIG ----------

    fun config(chave: String): String? =
        readableDatabase.rawQuery("SELECT VALOR FROM _CONFIG WHERE CHAVE = ?", arrayOf(chave)).use {
            if (it.moveToFirst()) it.getString(0) else null
        }

    fun salvarConfig(chave: String, valor: String?) {
        writableDatabase.insertWithOnConflict("_CONFIG", null,
            ContentValues().apply { put("CHAVE", chave); put("VALOR", valor) }, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun salvarConfigEm(db: SQLiteDatabase, chave: String, valor: String?) {
        db.insertWithOnConflict("_CONFIG", null,
            ContentValues().apply { put("CHAVE", chave); put("VALOR", valor) }, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun contexto(): JSONObject? = config("contexto")?.let { JSONObject(it) }

    // ---------- tabelas espelho ----------

    fun existeTabela(nome: String): Boolean =
        readableDatabase.rawQuery("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", arrayOf(nome)).use { it.moveToFirst() }

    fun colunas(nome: String): Set<String> =
        readableDatabase.rawQuery("PRAGMA table_info(\"$nome\")", null).use { c ->
            buildSet { while (c.moveToNext()) add(c.getString(1).uppercase()) }
        }

    /** CREATE TABLE com as colunas do schema do servidor ([{"nome","tipo"}]). */
    fun criarTabela(db: SQLiteDatabase, nome: String, colunas: JSONArray) {
        val defs = (0 until colunas.length()).joinToString(", ") {
            val c = colunas.getJSONObject(it)
            "\"${c.getString("nome")}\" ${c.optString("tipo", "TEXT")}"
        }
        db.execSQL("CREATE TABLE IF NOT EXISTS \"$nome\" ($defs)")
    }

    /** Índices das buscas da venda (mesmos campos dos WHERE do TRepoCadastros). */
    fun criarIndices(db: SQLiteDatabase) {
        val idx = mapOf(
            "EMBALAGEM" to listOf("CODBARRA", "CODPROD"), "PRODUTO" to listOf("CODPROD"),
            "ESTOQUE" to listOf("CODPROD"), "TABPR" to listOf("CODPROD"), "CLIENTE" to listOf("CODCLI", "CPFCNPJ"),
            "EMPREGADO" to listOf("CODFUNC"), "TRIBUTACAO" to listOf("CODTRIBUT"), "COBRANCA" to listOf("CODCOB"),
        )
        for ((t, cols) in idx) {
            if (!existeTabelaEm(db, t)) continue
            for (c in cols) db.execSQL("CREATE INDEX IF NOT EXISTS \"IX_${t}_$c\" ON \"$t\" (\"$c\")")
        }
    }

    fun existeTabelaEm(db: SQLiteDatabase, nome: String): Boolean =
        db.rawQuery("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", arrayOf(nome)).use { it.moveToFirst() }

    /** Grava uma linha só com as colunas que existem na tabela do espelho. */
    fun inserir(db: SQLiteDatabase, tabela: String, valores: Map<String, Any?>) {
        val existentes = colunasEm(db, tabela)
        val cv = ContentValues()
        for ((k, v) in valores) {
            if (k.uppercase() !in existentes) continue
            when (v) {
                null -> cv.putNull(k)
                is Int -> cv.put(k, v)
                is Long -> cv.put(k, v)
                is Double -> cv.put(k, v)
                is Boolean -> cv.put(k, if (v) "S" else "N")
                else -> cv.put(k, v.toString())
            }
        }
        if (cv.size() > 0) db.insertOrThrow("\"$tabela\"", null, cv)
    }

    private val cacheColunas = HashMap<String, Set<String>>()
    private fun colunasEm(db: SQLiteDatabase, tabela: String): Set<String> =
        cacheColunas.getOrPut(tabela) {
            db.rawQuery("PRAGMA table_info(\"$tabela\")", null).use { c ->
                buildSet { while (c.moveToNext()) add(c.getString(1).uppercase()) }
            }
        }

    fun limparCacheColunas() = cacheColunas.clear()

    /** Cria a tabela (se não existe) e acrescenta as colunas que faltarem ([{"nome","tipo"}]). */
    fun garantirColunas(db: SQLiteDatabase, nome: String, colunas: JSONArray) {
        if (!existeTabelaEm(db, nome)) { criarTabela(db, nome, colunas); cacheColunas.remove(nome); return }
        val tem = colunasEm(db, nome)
        for (i in 0 until colunas.length()) {
            val c = colunas.getJSONObject(i)
            if (c.getString("nome").uppercase() !in tem)
                db.execSQL("ALTER TABLE \"$nome\" ADD COLUMN \"${c.getString("nome")}\" ${c.optString("tipo", "TEXT")}")
        }
        cacheColunas.remove(nome)
    }

    // ---------- PARAMETRO (uma linha, como no GDB) ----------

    /** Colunas do PARAMETRO que são do POS: o /contexto do servidor nunca as sobrescreve. */
    val colunasDoPos = listOf("PROXNUMAUX", "PROXNUMCOO", "ULTIMAATUCLI", "ULTIMAATUPROD", "ULTIMAATUPRECO",
        "DATAHORAULTIMACARGA", "DATAHORA_PRIMEIRODOCUMENTO_ECF", "CODFUNC", "DTINICIO", "DTFIM")

    fun garantirParametro(db: SQLiteDatabase) {
        if (!existeTabelaEm(db, "PARAMETRO")) cacheColunas.remove("PARAMETRO")
        db.execSQL("CREATE TABLE IF NOT EXISTS PARAMETRO (PROXNUMAUX INTEGER, PROXNUMCOO INTEGER, ULTIMAATUCLI TEXT, " +
            "ULTIMAATUPROD TEXT, ULTIMAATUPRECO TEXT, DATAHORAULTIMACARGA TEXT, DATAHORA_PRIMEIRODOCUMENTO_ECF TEXT, " +
            "CODFUNC INTEGER, DTINICIO TEXT, DTFIM TEXT)")
        db.rawQuery("SELECT COUNT(*) FROM PARAMETRO", null).use { c ->
            if (c.moveToFirst() && c.getInt(0) == 0) db.execSQL("INSERT INTO PARAMETRO (PROXNUMAUX, PROXNUMCOO) VALUES (NULL, 1)")
        }
        if ("DATAHORA_PRIMEIRODOCUMENTO_ECF" !in colunasEm(db, "PARAMETRO")) {
            db.execSQL("ALTER TABLE PARAMETRO ADD COLUMN DATAHORA_PRIMEIRODOCUMENTO_ECF TEXT")
            cacheColunas.remove("PARAMETRO")
        }
    }

    fun parametro(coluna: String): String? {
        val db = writableDatabase
        garantirParametro(db)
        if (coluna.uppercase() !in colunasEm(db, "PARAMETRO")) return null
        return db.rawQuery("SELECT \"$coluna\" FROM PARAMETRO", null).use { if (it.moveToFirst() && !it.isNull(0)) it.getString(0) else null }
    }

    fun definirParametro(db: SQLiteDatabase, coluna: String, valor: Any?) {
        garantirParametro(db)
        if (coluna.uppercase() !in colunasEm(db, "PARAMETRO")) return
        val cv = ContentValues()
        when (valor) {
            null, JSONObject.NULL -> cv.putNull(coluna)
            is Int -> cv.put(coluna, valor)
            is Long -> cv.put(coluna, valor)
            is Double -> cv.put(coluna, valor)
            else -> cv.put(coluna, valor.toString())
        }
        db.update("PARAMETRO", cv, null, null)
    }

    /** As colunas do POS no PARAMETRO, para o servidor montar o PARAMETRO do caixa no banco de passagem. */
    fun valoresDoPos(): JSONObject {
        val o = JSONObject()
        for (c in colunasDoPos) o.put(c, parametro(c) ?: JSONObject.NULL)
        return o
    }

    /** Próximo número da NFC-e (PARAMETRO.PROXNUMAUX). A versão 1 guardava em _CONFIG. */
    fun proxNumNota(): Int {
        parametro("PROXNUMAUX")?.toIntOrNull()?.takeIf { it > 0 }?.let { return it }
        val antigo = config("proxNumNota")?.toIntOrNull() ?: 0
        if (antigo > 0) definirParametro(writableDatabase, "PROXNUMAUX", antigo)
        return antigo
    }

    // ---------- _EVENTOS ----------

    fun enfileirar(db: SQLiteDatabase, tipo: String, id: String, payload: JSONObject) {
        payload.put("tipo", tipo).put("id", id)
        db.insertOrThrow("_EVENTOS", null, ContentValues().apply {
            put("ID", id); put("TIPO", tipo)
            put("CRIADO", java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ss", java.util.Locale.US).format(java.util.Date()))
            put("PAYLOAD", payload.toString()); put("ESTADO", "PENDENTE"); put("MENSAGEM", "")
        })
    }

    data class Evento(val seq: Long, val id: String, val tipo: String, val payload: JSONObject, val estado: String, val mensagem: String)

    fun eventosPendentes(limite: Int = 50): List<Evento> =
        readableDatabase.rawQuery(
            "SELECT SEQ, ID, TIPO, PAYLOAD, ESTADO, MENSAGEM FROM _EVENTOS WHERE ESTADO <> 'OK' ORDER BY SEQ LIMIT $limite", null
        ).use { c ->
            buildList { while (c.moveToNext()) add(Evento(c.getLong(0), c.getString(1), c.getString(2), JSONObject(c.getString(3)), c.getString(4), c.getString(5) ?: "")) }
        }

    fun qtdePendentes(): Int =
        readableDatabase.rawQuery("SELECT COUNT(*) FROM _EVENTOS WHERE ESTADO <> 'OK'", null).use { if (it.moveToFirst()) it.getInt(0) else 0 }

    fun marcarEvento(seq: Long, estado: String, mensagem: String, resposta: JSONObject? = null) {
        writableDatabase.execSQL(
            "UPDATE _EVENTOS SET ESTADO = ?, MENSAGEM = ?, RESPOSTA = ?, TENTATIVAS = TENTATIVAS + 1 WHERE SEQ = ?",
            arrayOf(estado, mensagem, resposta?.toString(), seq)
        )
    }

    // ---------- leitura ----------

    fun <T> consultar(sql: String, args: Array<String> = emptyArray(), ler: (Cursor) -> T): List<T> =
        readableDatabase.rawQuery(sql, args).use { c -> buildList { while (c.moveToNext()) add(ler(c)) } }

    fun <T> primeiro(sql: String, args: Array<String> = emptyArray(), ler: (Cursor) -> T): T? =
        readableDatabase.rawQuery(sql, args).use { c -> if (c.moveToFirst()) ler(c) else null }
}

fun Cursor.str(col: String): String = getColumnIndex(col).let { if (it < 0 || isNull(it)) "" else getString(it).trim() }
fun Cursor.dbl(col: String): Double = getColumnIndex(col).let { if (it < 0 || isNull(it)) 0.0 else getDouble(it) }
fun Cursor.int(col: String): Int = getColumnIndex(col).let { if (it < 0 || isNull(it)) 0 else getInt(it) }
fun Cursor.long(col: String): Long = getColumnIndex(col).let { if (it < 0 || isNull(it)) 0L else getLong(it) }
