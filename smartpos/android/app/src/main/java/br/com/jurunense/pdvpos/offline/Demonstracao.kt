package br.com.jurunense.pdvpos.offline

import br.com.jurunense.pdvpos.local.BancoLocal
import br.com.jurunense.pdvpos.local.RepoLocal
import org.json.JSONArray
import org.json.JSONObject

/**
 * Modo demonstração: um SQLite separado (pdv2030-demo.db) com as mesmas tabelas do espelho e alguns
 * produtos de exemplo, para testar o fluxo inteiro sem servidor. A NFC-e sai "SEM VALOR FISCAL",
 * assinada com uma chave de teste, e nunca vai para o servidor.
 * Operador 1 / senha 1. Supervisor 2 / senha 2.
 */
object Demonstracao {
    const val SERIAL = "DEMO"

    private fun cols(vararg c: Pair<String, String>) = JSONArray().apply { c.forEach { put(JSONObject().put("nome", it.first).put("tipo", it.second)) } }
    private const val I = "INTEGER"; private const val R = "REAL"; private const val T = "TEXT"

    private val produtos = listOf(
        // codprod, descrição, ean, unidade, preço, oferta, fração, codst
        listOf(1001, "CIMENTO CP II 50KG", "7896005800012", "SC", 39.90, 0.0, "N", 5),
        listOf(1002, "ARGAMASSA AC-I 20KG", "7898921370013", "SC", 18.50, 16.90, "N", 5),
        listOf(1003, "TINTA ACRILICA BRANCO 18L", "7891136090018", "LT", 289.90, 0.0, "N", 6),
        listOf(1004, "VERGALHAO CA-50 10MM 12M", "7899999910044", "BR", 54.90, 0.0, "N", 5),
        listOf(1005, "TUBO PVC SOLDAVEL 25MM 6M", "7891960702509", "BR", 22.40, 0.0, "N", 6),
        listOf(1006, "FIO FLEXIVEL 2,5MM 100M AZUL", "7898043420253", "RL", 199.00, 179.00, "N", 5),
        listOf(1007, "PISO CERAMICO 60X60 ACETINADO", "7891234560071", "M2", 49.90, 0.0, "S", 5),
        listOf(1008, "AREIA MEDIA ENSACADA 20KG", "7890000010082", "SC", 7.90, 0.0, "N", 5),
        listOf(1009, "TORNEIRA COZINHA METAL CROMADA", "7891060390097", "UN", 89.90, 0.0, "N", 6),
        listOf(1010, "LAMPADA LED 9W BIVOLT", "7896545510106", "UN", 9.99, 7.99, "N", 6),
    )

    fun preparar(banco: BancoLocal) {
        val db = banco.writableDatabase
        db.beginTransaction()
        try {
            listOf("PRODUTO", "EMBALAGEM", "ESTOQUE", "TABPR", "TRIBUTACAO", "CLIENTE", "COBRANCA", "PLANOPAGTO", "EMPREGADO")
                .forEach { db.execSQL("DROP TABLE IF EXISTS \"$it\"") }
            banco.criarTabela(db, "PRODUTO", cols("CODPROD" to I, "DESCRICAO" to T, "ACEITAVENDAFRACAO" to T, "PROIBIDAVENDA" to T,
                "DTEXCLUSAO" to T, "PESO" to R, "VOLUME" to R, "NBM" to T, "CODCEST" to T, "PERPIS" to R, "PERCOFINS" to R,
                "CODSITTRIBPISCOFINS" to I, "PCOMREP1" to R))
            banco.criarTabela(db, "EMBALAGEM", cols("CODPROD" to I, "CODBARRA" to R, "EMBALAGEM" to T, "UNIDADE" to T, "QTUNIT" to R,
                "PVENDA" to R, "POFERTA" to R, "DTOFERTAINI" to T, "DTOFERTAFIM" to T, "EXCLUIDO" to T))
            banco.criarTabela(db, "ESTOQUE", cols("CODPROD" to I, "CODFILIAL" to T, "CUSTOCONT" to R, "CUSTOREAL" to R, "CUSTOFIN" to R,
                "CUSTOREP" to R, "CUSTOULTENT" to R))
            banco.criarTabela(db, "TABPR", cols("CODPROD" to I, "NUMREGIAO" to I, "CODST" to I))
            banco.criarTabela(db, "TRIBUTACAO", cols("CODTRIBUT" to I, "SITTRIBUT" to T, "ALIQICMS" to R, "ALIQICMS1" to R, "ALIQICMS2" to R,
                "PERBASERED" to R, "CODFISCALEST" to I, "CODICMTAB" to R, "PERCTRIBUTOS" to R, "CODECFREDUZIDO" to T, "IVA" to R,
                "PAUTA" to R, "PERCBASEREDST" to R, "PERDESCCUSTO" to R))
            banco.criarTabela(db, "CLIENTE", cols("CODCLI" to I, "CLIENTE" to T, "CPFCNPJ" to T, "VLDISP" to R, "CODPLPAG" to I,
                "CODCOB" to T, "CODVEND" to I, "NUMREGIAO" to I, "CODPRACA" to I, "BLOQ" to T))
            banco.criarTabela(db, "COBRANCA", cols("CODCOB" to T, "DESCRICAO" to T, "CODCOBSEFAZ" to T, "CARTAO" to T,
                "CARTEIRADIGITAL" to T, "NOMECARTEIRADIGITAL" to T))
            banco.criarTabela(db, "PLANOPAGTO", cols("CODPLPAG" to I, "DESCRICAO" to T, "NUMDIAS" to I, "TIPOPRAZO" to T))
            banco.criarTabela(db, "EMPREGADO", cols("CODFUNC" to I, "NOME" to T, "USUARIO" to T, "SENHA" to T, "CODVEND" to I,
                "CODSUP" to I, "CODSETOR" to I, "DTEXPIRASENHA" to T, "SITUACAO" to T, "SITUACAO_RCA" to T))
            banco.criarTabela(db, "NFSAID", cols("NUMNOTA" to I, "DTSAIDA" to T, "HORAINICIO" to T, "CODCLI" to I, "CODVEND" to I,
                "CODFUNC" to I, "CODCOB" to T, "CODPLPAG" to I, "VLTOTAL" to R, "VLDESCONTO" to R, "CHAVENFCE" to T,
                "PROTOCOLONFCE" to T, "QRCODENFCE" to T, "SITUACAONFCE" to T, "TIPOEMISSAO" to T))
            banco.criarTabela(db, "SAIDAI", cols("NUMNOTA" to I, "NUMSEQ" to I, "CODPROD" to I, "CODBARRA" to T, "QT" to R,
                "PVENDA" to R, "PTABELA" to R, "CODST" to I, "PERICM" to R))
            banco.criarTabela(db, "CRECEBER", cols("NUMNOTA" to I, "CODCOB" to T, "VALOR" to R, "VLAUX" to R))
            banco.limparCacheColunas()

            for (p in produtos) {
                val cod = p[0] as Int
                banco.inserir(db, "PRODUTO", mapOf("CODPROD" to cod, "DESCRICAO" to p[1], "ACEITAVENDAFRACAO" to p[6],
                    "PROIBIDAVENDA" to "N", "NBM" to "25232910", "PERPIS" to 1.65, "PERCOFINS" to 7.6))
                banco.inserir(db, "EMBALAGEM", mapOf("CODPROD" to cod, "CODBARRA" to (p[2] as String).toDouble(), "EMBALAGEM" to p[3],
                    "UNIDADE" to p[3], "QTUNIT" to 1.0, "PVENDA" to p[4],
                    "POFERTA" to p[5], "DTOFERTAINI" to "2020-01-01", "DTOFERTAFIM" to "2099-12-31", "EXCLUIDO" to "N"))
                banco.inserir(db, "ESTOQUE", mapOf("CODPROD" to cod, "CODFILIAL" to "1"))
                banco.inserir(db, "TABPR", mapOf("CODPROD" to cod, "NUMREGIAO" to 1, "CODST" to p[7]))
            }
            banco.inserir(db, "TRIBUTACAO", mapOf("CODTRIBUT" to 5, "SITTRIBUT" to "00", "ALIQICMS" to 19.0, "CODFISCALEST" to 5102, "PERCTRIBUTOS" to 31.45))
            banco.inserir(db, "TRIBUTACAO", mapOf("CODTRIBUT" to 6, "SITTRIBUT" to "60", "ALIQICMS" to 0.0, "CODFISCALEST" to 5405, "PERCTRIBUTOS" to 31.45))
            banco.inserir(db, "CLIENTE", mapOf("CODCLI" to 1, "CLIENTE" to "CONSUMIDOR FINAL", "CODPLPAG" to 1, "CODCOB" to "D", "NUMREGIAO" to 1))
            for ((cob, desc, sefaz) in listOf(Triple("D", "DINHEIRO", "01"), Triple("CAR", "CARTAO", ""), Triple("TK", "VALE ALIMENTACAO", "10"),
                Triple("PIX", "PIX", "17"), Triple("BL", "BOLETO 28 DIAS", "15"))) {
                banco.inserir(db, "COBRANCA", mapOf("CODCOB" to cob, "DESCRICAO" to desc, "CODCOBSEFAZ" to sefaz))
            }
            banco.inserir(db, "EMPREGADO", mapOf("CODFUNC" to 1, "NOME" to "OPERADOR DEMONSTRACAO", "SENHA" to RepoLocal.hashSenha(SERIAL, 1, "1"),
                "CODVEND" to 1, "CODSUP" to 2, "SITUACAO" to "A"))
            banco.inserir(db, "EMPREGADO", mapOf("CODFUNC" to 2, "NOME" to "SUPERVISOR DEMONSTRACAO", "SENHA" to RepoLocal.hashSenha(SERIAL, 2, "2"),
                "CODVEND" to 2, "CODSUP" to 2, "SITUACAO" to "A"))
            banco.criarIndices(db)

            val contexto = JSONObject()
                .put("emitente", JSONObject().put("cnpj", "11222333000181").put("ie", "150000000").put("nome", "JURUNENSE HOME CENTER (DEMONSTRACAO)")
                    .put("endereco", "AV. PEDRO MIRANDA").put("numero", "1000").put("bairro", "PEDREIRA").put("cidade", "BELEM")
                    .put("codIbge", 1501402).put("uf", "PA").put("cUF", 15).put("cep", "66080000").put("fone", "9130000000").put("crt", "3"))
                .put("nfce", JSONObject().put("tpAmb", "2").put("serie", 901).put("verProc", "PDV2030-POS-DEMO").put("idCSC", "1").put("csc", "DEMONSTRACAO")
                    .put("urlQrCode", "https://appnfc.sefa.pa.gov.br/portal-homologacao/view/consultas/nfce/nfceForm.seam")
                    .put("urlChave", "www.sefa.pa.gov.br/nfce/consulta"))
                .put("caixa", JSONObject().put("serial", SERIAL).put("codfilial", "1").put("numcx", 901).put("numcxfiscal", 901)
                    .put("numregiao", 1).put("consumidorFinal", 1).put("codVendedor", 1).put("cancelarItem", "N").put("cancelarVenda", "N")
                    .put("senhaSemValidacao", false).put("proxNumNota", 1))
                .put("cobrancas", JSONObject().put("dinheiro", "D").put("credito", "CAR").put("debito", "CAR").put("voucher", "TK").put("pix", "PIX"))
            banco.salvarConfigEm(db, "contexto", contexto.toString())
            if (banco.config("proxNumNota") == null) banco.salvarConfigEm(db, "proxNumNota", "1")
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }
}
