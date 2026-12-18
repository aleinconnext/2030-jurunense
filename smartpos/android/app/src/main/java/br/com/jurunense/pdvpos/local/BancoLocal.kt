package br.com.jurunense.pdvpos.local

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import org.json.JSONArray
import org.json.JSONObject

/**
 * SQLite do POS com as mesmas tabelas e colunas do Firebird do caixa (só as que o POS usa, ver
 * smartpos/api/src/uApi.Espelho.pas). As tabelas são criadas pela carga, a partir do schema que o
 * servidor lê do GDB, para os nomes nunca divergirem.
 *
 * Tabelas próprias do POS (prefixo _):
 *   _CONFIG  chave/valor (contexto do caixa, data da última carga, credenciais em hash);
 *   _FILA    vendas feitas off-line esperando o servidor (payload JSON + XML da NFC-e).
 */
class BancoLocal(context: Context, nome: String = "pdv2030.db") : SQLiteOpenHelper(context, nome, null, 1) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("CREATE TABLE IF NOT EXISTS _CONFIG (CHAVE TEXT PRIMARY KEY, VALOR TEXT)")
        db.execSQL(
            "CREATE TABLE IF NOT EXISTS _FILA (NUMNOTA INTEGER PRIMARY KEY, CRIADO TEXT, CHAVE TEXT, " +
                "PAYLOAD TEXT, ESTADO TEXT, MENSAGEM TEXT, TENTATIVAS INTEGER DEFAULT 0)"
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, old: Int, new: Int) {}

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

    private fun existeTabelaEm(db: SQLiteDatabase, nome: String): Boolean =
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

    // ---------- _FILA ----------

    fun pendentes(): List<JSONObject> =
        readableDatabase.rawQuery("SELECT NUMNOTA, PAYLOAD, ESTADO, MENSAGEM FROM _FILA WHERE ESTADO <> 'OK' ORDER BY NUMNOTA", null).use { c ->
            buildList { while (c.moveToNext()) add(JSONObject(c.getString(1)).put("_estado", c.getString(2)).put("_mensagem", c.getString(3) ?: "")) }
        }

    fun qtdePendentes(): Int =
        readableDatabase.rawQuery("SELECT COUNT(*) FROM _FILA WHERE ESTADO <> 'OK'", null).use { if (it.moveToFirst()) it.getInt(0) else 0 }

    fun marcarFila(numNota: Int, estado: String, mensagem: String) {
        writableDatabase.execSQL(
            "UPDATE _FILA SET ESTADO = ?, MENSAGEM = ?, TENTATIVAS = TENTATIVAS + 1 WHERE NUMNOTA = ?",
            arrayOf(estado, mensagem, numNota)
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
