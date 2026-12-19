package br.com.jurunense.pdvpos.local

import br.com.jurunense.pdvpos.fiscal.ProdutoFiscal
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Consultas da venda no SQLite, com o mesmo SQL do TRepoCadastros do PDV Delphi. */
class RepoLocal(private val banco: BancoLocal) {

    data class Operador(val codFunc: Int, val nome: String, val senhaHash: String, val codVend: Int, val codSup: Int)
    data class Cobranca(val codCob: String, val descricao: String, val codCobSefaz: String)
    data class CarteiraDigital(val codCob: String, val descricao: String, val nome: String, val codCobSefaz: String)
    data class Cliente(val codCli: Int, val nome: String, val codPlPag: Int, val codCob: String, val codVend: Int, val numRegiao: Int)

    private val camposProduto =
        "SELECT PRODUTO.CODPROD, PRODUTO.DESCRICAO, EMBALAGEM.CODBARRA, EMBALAGEM.UNIDADE, EMBALAGEM.PVENDA, " +
            "EMBALAGEM.POFERTA, EMBALAGEM.DTOFERTAINI, EMBALAGEM.DTOFERTAFIM, PRODUTO.ACEITAVENDAFRACAO, " +
            "PRODUTO.PROIBIDAVENDA, TABPR.CODST, TRIBUTACAO.SITTRIBUT, TRIBUTACAO.ALIQICMS, TRIBUTACAO.ALIQICMS1, " +
            "TRIBUTACAO.PERBASERED, TRIBUTACAO.CODFISCALEST, TRIBUTACAO.CODICMTAB, TRIBUTACAO.PERCTRIBUTOS, " +
            "PRODUTO.NBM, PRODUTO.CODCEST, PRODUTO.PERPIS, PRODUTO.PERCOFINS " +
            "FROM PRODUTO, ESTOQUE, TRIBUTACAO, EMBALAGEM, TABPR " +
            "WHERE PRODUTO.CODPROD = ESTOQUE.CODPROD AND ESTOQUE.CODFILIAL = ? AND PRODUTO.DTEXCLUSAO IS NULL " +
            "AND PRODUTO.CODPROD = EMBALAGEM.CODPROD AND PRODUTO.CODPROD = TABPR.CODPROD AND TABPR.NUMREGIAO = ? " +
            "AND TABPR.CODST = TRIBUTACAO.CODTRIBUT AND COALESCE(EMBALAGEM.EXCLUIDO, 'N') <> 'S' "

    private fun hoje() = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    private fun ler(c: android.database.Cursor): ProdutoFiscal {
        // LerTributacao do PDV: SITTRIBUT com 2 dígitos; ICMS só em 00/20; base reduzida só em 20.
        var sit = c.str("SITTRIBUT")
        if (sit.length > 2) sit = sit.takeLast(2)
        var perIcm = 0.0
        if (sit == "00" || sit == "20" || sit == "") {
            perIcm = c.dbl("ALIQICMS"); if (perIcm <= 0) perIcm = c.dbl("ALIQICMS1")
        }
        val perBaseRed = if (sit == "20") c.dbl("PERBASERED") else 0.0
        var percTrib = c.dbl("PERCTRIBUTOS"); if (percTrib <= 0) percTrib = c.dbl("CODICMTAB")
        val pTabela = c.dbl("PVENDA")
        val pOferta = c.dbl("POFERTA")
        val h = hoje()
        val ini = c.str("DTOFERTAINI").take(10); val fim = c.str("DTOFERTAFIM").take(10)
        val oferta = pOferta > 0 && ini.isNotEmpty() && fim.isNotEmpty() && ini <= h && fim >= h
        val codBarra = c.getColumnIndex("CODBARRA").let { i -> if (c.isNull(i)) "" else String.format(Locale.US, "%.0f", c.getDouble(i)) }
        return ProdutoFiscal(
            codProd = c.long("CODPROD"), descricao = c.str("DESCRICAO"), codBarra = codBarra,
            unidade = c.str("UNIDADE"), pTabela = pTabela, pVenda = if (oferta) pOferta else pTabela, emOferta = oferta,
            aceitaFracao = c.str("ACEITAVENDAFRACAO").uppercase() == "S", proibidaVenda = c.str("PROIBIDAVENDA").uppercase() == "S",
            codSt = c.int("CODST"), sitTribut = sit, perIcm = perIcm, perBaseRed = perBaseRed,
            codFiscal = c.int("CODFISCALEST"), percTributos = percTrib, ncm = c.str("NBM"), codCest = c.str("CODCEST"),
            perPis = c.dbl("PERPIS"), perCofins = c.dbl("PERCOFINS"),
        )
    }

    /** BuscarProduto: primeiro pelo código de barras; com até 8 dígitos, também pelo CODPROD. */
    fun buscarProduto(codigo: String, filial: String, regiao: Int): ProdutoFiscal? {
        val cod = codigo.trim()
        val barra = cod.toLongOrNull() ?: return null
        banco.primeiro(camposProduto + "AND EMBALAGEM.CODBARRA = ? ORDER BY EMBALAGEM.QTUNIT",
            arrayOf(filial, regiao.toString(), barra.toString())) { ler(it) }?.let { return it }
        if (cod.length <= 8) {
            return banco.primeiro(camposProduto + "AND PRODUTO.CODPROD = ? ORDER BY EMBALAGEM.QTUNIT",
                arrayOf(filial, regiao.toString(), barra.toString())) { ler(it) }
        }
        return null
    }

    fun localizar(termo: String, filial: String, regiao: Int): List<ProdutoFiscal> {
        val t = termo.trim().uppercase()
        if (t.isEmpty()) return emptyList()
        return banco.consultar(camposProduto + "AND UPPER(PRODUTO.DESCRICAO) LIKE ? GROUP BY PRODUTO.CODPROD ORDER BY PRODUTO.DESCRICAO LIMIT 60",
            arrayOf(filial, regiao.toString(), "%$t%")) { ler(it) }
    }

    fun operador(codFunc: Int): Operador? = banco.primeiro(
        "SELECT CODFUNC, NOME, SENHA, CODVEND, CODSUP FROM EMPREGADO WHERE CODFUNC = ? AND COALESCE(SITUACAO, 'A') = 'A'",
        arrayOf(codFunc.toString())
    ) { Operador(it.int("CODFUNC"), it.str("NOME"), it.str("SENHA"), it.int("CODVEND"), it.int("CODSUP")) }

    fun supervisorDoVendedor(codVend: Int): Int =
        banco.primeiro("SELECT CODSUP FROM EMPREGADO WHERE CODVEND = ? AND CODVEND > 0", arrayOf(codVend.toString())) { it.int("CODSUP") } ?: 0

    fun cobranca(codCob: String): Cobranca? = banco.primeiro(
        "SELECT CODCOB, DESCRICAO, CODCOBSEFAZ FROM COBRANCA WHERE CODCOB = ?", arrayOf(codCob)
    ) { Cobranca(it.str("CODCOB"), it.str("DESCRICAO"), it.str("CODCOBSEFAZ")) }

    /** Cobranças CARTEIRADIGITAL=S: PIX, cartão Hub e as outras carteiras da 535. */
    fun carteirasDigitais(): List<CarteiraDigital> {
        if (!banco.existeTabela("COBRANCA") || "CARTEIRADIGITAL" !in banco.colunas("COBRANCA")) return emptyList()
        return banco.consultar(
            "SELECT CODCOB, DESCRICAO, NOMECARTEIRADIGITAL, CODCOBSEFAZ FROM COBRANCA " +
                "WHERE UPPER(COALESCE(CARTEIRADIGITAL, 'N')) = 'S' ORDER BY DESCRICAO",
        ) {
            CarteiraDigital(it.str("CODCOB"), it.str("DESCRICAO"), it.str("NOMECARTEIRADIGITAL"), it.str("CODCOBSEFAZ"))
        }
    }

    fun carteiraDigital(codCob: String): CarteiraDigital? =
        carteirasDigitais().firstOrNull { it.codCob.equals(codCob, ignoreCase = true) }

    fun cliente(codCli: Int): Cliente? = banco.primeiro(
        "SELECT CODCLI, CLIENTE, CODPLPAG, CODCOB, CODVEND, NUMREGIAO FROM CLIENTE WHERE CODCLI = ?", arrayOf(codCli.toString())
    ) { Cliente(it.int("CODCLI"), it.str("CLIENTE"), it.int("CODPLPAG"), it.str("CODCOB"), it.int("CODVEND"), it.int("NUMREGIAO")) }

    companion object {
        /** Mesmo hash do servidor (uApi.Espelho.HashSenhaOffline): SHA-256 de "SERIAL|matrícula|SENHA". */
        fun hashSenha(serial: String, codFunc: Int, senha: String): String {
            val txt = serial.trim().uppercase() + "|" + codFunc + "|" + senha.trim().uppercase()
            return MessageDigest.getInstance("SHA-256").digest(txt.toByteArray(Charsets.UTF_8))
                .joinToString("") { String.format("%02X", it.toInt() and 0xFF) }
        }
    }
}
