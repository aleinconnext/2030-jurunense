package br.com.jurunense.pdvpos.offline

import android.content.Context
import br.com.jurunense.pdvpos.api.ApiErro
import br.com.jurunense.pdvpos.api.ApiPdv
import br.com.jurunense.pdvpos.fiscal.NfceEmitida
import br.com.jurunense.pdvpos.local.str
import br.com.jurunense.pdvpos.fiscal.CertificadoPos
import br.com.jurunense.pdvpos.fiscal.DanfeLocal
import br.com.jurunense.pdvpos.fiscal.Emitente
import br.com.jurunense.pdvpos.fiscal.ItemFiscal
import br.com.jurunense.pdvpos.fiscal.NfceXml
import br.com.jurunense.pdvpos.fiscal.PagamentoFiscal
import br.com.jurunense.pdvpos.fiscal.VendaFiscal
import br.com.jurunense.pdvpos.fiscal.arred
import br.com.jurunense.pdvpos.local.BancoLocal
import br.com.jurunense.pdvpos.local.Carga
import br.com.jurunense.pdvpos.local.RepoLocal
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * O caixa do POS. Toda a venda acontece aqui, no SQLite, com as regras do PDV Windows (supervisor para
 * desconto e cancelamento, fração, venda proibida, troco só no dinheiro), com ou sem rede.
 *
 * O servidor da loja ([servidor]) é só a ponte:
 *  - NFC-e: o POS monta e assina a nota normal (tpEmis 1) e o servidor transmite na hora. Sem resposta
 *    (rede, servidor ou SEFAZ fora), o POS emite em contingência (tpEmis 9) e imprime; a nota vai depois.
 *    Rejeição da SEFAZ não consome o número: a venda continua aberta para corrigir.
 *  - WinThor: cada venda, sangria, suprimento, abertura e fechamento entra na fila (_EVENTOS) e o
 *    [Sincronizador] manda na ordem.
 *  - PIX (Payment Hub) e venda assistida precisam do servidor no ar.
 */
class ApiLocal(private val ctx: Context, val banco: BancoLocal, private val servidor: () -> ApiPdv? = { null }) {
    private val repo = RepoLocal(banco)

    /** A última chamada ao servidor não teve resposta. O VM volta a false quando a fila passa. */
    @Volatile var semServidor = false

    private fun srv(): ApiPdv? = servidor()

    /** Chama o servidor; sem conexão marca [semServidor]. */
    private suspend fun noServidor(metodo: String, caminho: String, corpo: JSONObject? = null): Any {
        val s = srv() ?: throw ApiErro(422, "Configure o servidor da loja (tela Configurar) para usar esta função.")
        return try {
            (if (metodo == "GET") s.get(caminho) else s.obj(metodo, caminho, corpo)).also { semServidor = false }
        } catch (e: ApiErro) {
            if (e.status == 0) semServidor = true
            throw e
        }
    }

    private var operador: RepoLocal.Operador? = null
    private var vendaAberta = false
    private var venda = VendaFiscal()
    private var codCli = 0
    private var codVend = 0
    private var codSup = 0
    private var codPlPag = 0
    private var codCob = "D"
    private var ultimoDanfe: JSONObject? = null
    private var pixTransacao = ""
    private var pixCodCob = ""
    private var pixForma = "pix"

    /** Tem carga (tabelas + contexto) para vender sozinho. */
    val disponivel: Boolean get() = banco.contexto() != null && banco.existeTabela("PRODUTO")

    private fun ctxJson() = banco.contexto() ?: throw ApiErro(422, "O POS ainda não tem carga de dados. Faça a carga com o servidor da loja.")
    private fun caixa() = ctxJson().optJSONObject("caixa") ?: JSONObject()
    private fun filial() = caixa().optString("codfilial")
    private fun regiao() = caixa().optInt("numregiao")
    private fun serial() = caixa().optString("serial")
    private fun cobDaForma(f: String) = ctxJson().optJSONObject("cobrancas")?.optString(f).orEmpty()

    suspend fun chamar(metodo: String, caminho: String, corpo: JSONObject?): Any = withContext(Dispatchers.IO) {
        val b = corpo ?: JSONObject()
        val rota = caminho.substringBefore('?')
        val query = caminho.substringAfter('?', "")
        val seg = rota.trim('/').split('/')
        when {
            metodo == "POST" && rota == "/sessao/login" -> login(b)
            metodo == "GET" && rota == "/sessao" -> sessao()
            metodo == "POST" && rota == "/sessao/logout" -> logout()
            metodo == "POST" && rota == "/caixa/inicio-dia" -> inicioDia()
            metodo == "POST" && rota == "/caixa/sangria" -> movimento("Sangria", b)
            metodo == "POST" && rota == "/caixa/suprimento" -> movimento("Suprimento", b)
            metodo == "GET" && rota == "/va/pedidos" -> noServidor("GET", "/va/pedidos?codfunc=${operador?.codFunc ?: 0}")
            metodo == "GET" && seg.size == 3 && seg[0] == "va" -> noServidor("GET", "/va/pedidos/${seg[2]}")
            metodo == "POST" && seg.size == 4 && seg[0] == "va" && seg[3] == "faturar" -> faturarVA(seg[2])
            metodo == "GET" && rota == "/produtos" -> buscar(java.net.URLDecoder.decode(query.substringAfter("busca=", ""), "UTF-8"))
            metodo == "GET" && seg.size == 2 && seg[0] == "produtos" -> produto(seg[1])
            metodo == "POST" && rota == "/vendas" -> novaVenda()
            metodo == "GET" && rota == "/vendas/atual" -> vendaJson()
            metodo == "DELETE" && rota == "/vendas/atual" -> cancelarVenda(b)
            metodo == "POST" && rota == "/vendas/atual/itens" -> adicionar(b)
            metodo == "PUT" && seg.size == 4 && seg[2] == "itens" -> alterar(seg[3].toIntOrNull() ?: 0, b)
            metodo == "DELETE" && seg.size == 4 && seg[2] == "itens" -> cancelarItem(seg[3].toIntOrNull() ?: 0, b)
            metodo == "PUT" && rota == "/vendas/atual/consumidor" -> consumidor(b)
            metodo == "POST" && rota == "/vendas/atual/desconto" -> desconto(b)
            metodo == "POST" && rota == "/vendas/atual/pagamentos" -> pagamento(b)
            metodo == "POST" && rota == "/vendas/atual/pix" -> criarPix()
            metodo == "POST" && rota == "/vendas/atual/hub" -> criarHub(b)
            metodo == "GET" && rota == "/vendas/atual/pix" -> statusPix()
            metodo == "POST" && rota == "/vendas/atual/finalizar" -> finalizar()
            metodo == "GET" && rota == "/nfce/ultima" -> ultimoDanfe ?: throw ApiErro(404, "Nenhuma nota impressa neste caixa.")
            else -> throw ApiErro(422, "Função indisponível no POS.")
        }
    }

    // ---------- sessão ----------

    private fun login(b: JSONObject): JSONObject {
        val mat = b.optInt("matricula")
        val op = repo.operador(mat) ?: throw ApiErro(422, "Operador não encontrado ou inativo.")
        if (!senhaConfere(op, b.optString("senha"))) throw ApiErro(422, "Senha inválida.")
        operador = op
        // Login do 2030: PARAMETRO.CODFUNC/DTINICIO no caixa e PCCAIXA.CODFUNCCX no WinThor (pela fila).
        val db = banco.writableDatabase
        db.beginTransaction()
        try {
            banco.definirParametro(db, "CODFUNC", op.codFunc)
            banco.definirParametro(db, "DTINICIO", SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(Date()))
            banco.enfileirar(db, "abertura", "abertura-" + java.util.UUID.randomUUID(), JSONObject().put("codFunc", op.codFunc))
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        inicioDia()
        return JSONObject().put("token", "local")
    }

    private fun logout(): JSONObject {
        if (vendaAberta && venda.itens.isNotEmpty()) throw ApiErro(409, "Existe uma venda iniciada. Finalize ou cancele a venda antes de sair.")
        val op = operador
        if (op != null) {
            val db = banco.writableDatabase
            db.beginTransaction()
            try {
                banco.definirParametro(db, "DTFIM", SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(Date()))
                banco.enfileirar(db, "fechamento", "fechamento-" + java.util.UUID.randomUUID(), JSONObject().put("codFunc", op.codFunc))
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
        }
        operador = null
        return JSONObject()
    }

    private fun senhaConfere(op: RepoLocal.Operador, senha: String): Boolean =
        op.senhaHash.isNotEmpty() && op.senhaHash.equals(RepoLocal.hashSenha(serial(), op.codFunc, senha), ignoreCase = true)

    private fun sessao(): JSONObject {
        val op = operador ?: throw ApiErro(401, "Sessão inválida ou expirada. Faça o login de novo.")
        val c = ctxJson()
        return JSONObject()
            .put("operador", JSONObject().put("matricula", op.codFunc).put("nome", op.nome))
            .put("caixa", JSONObject().put("numcx", caixa().optInt("numcx")).put("filial", filial())
                .put("empresa", c.optJSONObject("emitente")?.optString("nome"))
                .put("pixHabilitado", srv() != null && caixa().optBoolean("pixHabilitado"))
                .put("carteiras", carteirasJson()))
            .put("winthorOnline", srv() != null && !semServidor)
            .put("offline", srv() == null || semServidor).put("vendaAberta", vendaAberta)
    }

    /** Autorizar do servidor: confere a senha do supervisor no hash do EMPREGADO. */
    private fun autorizar(b: JSONObject, motivo: String): Int {
        val sup = b.optJSONObject("supervisor")
        val mat = sup?.optInt("matricula") ?: 0
        if (mat <= 0) throw ApiErro(403, "$motivo: precisa da senha do supervisor.")
        val op = repo.operador(mat)
        if (op == null || !senhaConfere(op, sup!!.optString("senha"))) throw ApiErro(403, "Usuário/Senha não Autorizado")
        return mat
    }

    // ---------- produtos ----------

    private fun produto(cod: String): JSONObject {
        val p = repo.buscarProduto(cod, filial(), regiao()) ?: throw ApiErro(404, "Produto $cod não encontrado.")
        return JSONObject().put("codprod", p.codProd).put("descricao", p.descricao).put("unidade", p.unidade)
            .put("preco", p.pVenda).put("emOferta", p.emOferta).put("aceitaFracao", p.aceitaFracao)
    }

    private fun buscar(termo: String): JSONArray {
        val a = JSONArray()
        repo.localizar(termo, filial(), regiao()).forEach {
            a.put(JSONObject().put("codprod", it.codProd).put("codbarra", it.codBarra).put("descricao", it.descricao)
                .put("unidade", it.unidade).put("preco", it.pVenda).put("marca", ""))
        }
        return a
    }

    // ---------- venda ----------

    private fun exigirVenda() { if (!vendaAberta) throw ApiErro(409, "Não há venda em andamento. Abra uma venda primeiro.") }

    private fun novaVenda(): JSONObject {
        if (operador == null) throw ApiErro(401, "Sessão inválida ou expirada. Faça o login de novo.")
        if (vendaAberta && venda.itens.isNotEmpty()) throw ApiErro(409, "Já existe uma venda em andamento neste caixa.")
        if (CertificadoPos.assinador(ctx) == null)
            throw ApiErro(422, "O POS não tem o certificado A1 da rotina 535. Faça a carga de dados com o servidor da loja.")
        venda = VendaFiscal()
        vendaAberta = true
        // Mesmos padrões do RotaNovaVenda: consumidor final e vendedor do caixa.
        codCli = caixa().optInt("consumidorFinal")
        codPlPag = 0; codCob = "D"
        repo.cliente(codCli)?.let { codPlPag = it.codPlPag; if (it.codCob.isNotEmpty()) codCob = it.codCob }
        codVend = caixa().optInt("codVendedor").takeIf { it > 0 } ?: (operador?.codVend ?: 0)
        codSup = repo.supervisorDoVendedor(codVend)
        return vendaJson()
    }

    private fun adicionar(b: JSONObject): JSONObject {
        exigirVenda()
        if (venda.pagamentos.isNotEmpty()) throw ApiErro(409, "A venda já tem pagamento. Não é possível incluir itens.")
        val cod = b.optString("codigo")
        val qt = b.optDouble("qtde", 1.0)
        if (qt <= 0) throw ApiErro(422, "Quantidade inválida.")
        val p = repo.buscarProduto(cod, filial(), regiao()) ?: throw ApiErro(404, "Produto $cod não encontrado.")
        if (p.proibidaVenda) throw ApiErro(422, "Venda proibida para este produto.")
        if (qt % 1.0 != 0.0 && !p.aceitaFracao) throw ApiErro(422, "Este produto não aceita venda fracionada.")
        venda = venda.copy(
            itens = venda.itens + ItemFiscal(p, qt, arred(p.pVenda * qt)),
            horaInicio = if (venda.itens.isEmpty()) System.currentTimeMillis() else venda.horaInicio,
        )
        return vendaJson()
    }

    private fun alterar(seq: Int, b: JSONObject): JSONObject {
        exigirVenda()
        val i = seq - 1
        if (i !in venda.itens.indices) throw ApiErro(404, "Item não encontrado.")
        val qt = b.optDouble("qtde")
        if (qt <= 0) throw ApiErro(422, "Quantidade inválida. Para tirar o item use o cancelamento.")
        val it = venda.itens[i]
        if (qt % 1.0 != 0.0 && !it.produto.aceitaFracao) throw ApiErro(422, "Este produto não aceita venda fracionada.")
        if (qt < it.qtde && caixa().optString("cancelarItem") != "S") autorizar(b, "Cancelar item")
        venda = venda.copy(itens = venda.itens.toMutableList().also { l -> l[i] = it.copy(qtde = qt, total = arred(it.produto.pVenda * qt)) })
        return vendaJson()
    }

    private fun cancelarItem(seq: Int, b: JSONObject): JSONObject {
        exigirVenda()
        if (venda.pagamentos.isNotEmpty()) throw ApiErro(409, "A venda já tem pagamento. Não é possível cancelar itens.")
        val i = seq - 1
        if (i !in venda.itens.indices) throw ApiErro(404, "Item não encontrado.")
        if (caixa().optString("cancelarItem") != "S") autorizar(b, "Cancelar item")
        venda = venda.copy(itens = venda.itens.toMutableList().also { it.removeAt(i) })
        return vendaJson()
    }

    private fun cancelarVenda(b: JSONObject): JSONObject {
        exigirVenda()
        if (venda.pagamentos.any { it.forma != "dinheiro" })
            throw ApiErro(409, "A venda tem pagamento eletrônico. Estorne o pagamento antes de cancelar.")
        if (venda.itens.isNotEmpty() && caixa().optString("cancelarVenda") != "S") autorizar(b, "Cancelar venda")
        vendaAberta = false
        venda = VendaFiscal()
        return vendaJson()
    }

    private fun consumidor(b: JSONObject): JSONObject {
        exigirVenda()
        venda = venda.copy(cpf = b.optString("cpf").filter { it.isDigit() }.ifEmpty { null })
        return vendaJson()
    }

    private fun desconto(b: JSONObject): JSONObject {
        exigirVenda()
        if (venda.pagamentos.isNotEmpty()) throw ApiErro(409, "A venda já tem pagamento. Não é possível dar desconto.")
        val v = arred(b.optDouble("valor"))
        if (v < 0 || v >= venda.subtotal) throw ApiErro(422, "Desconto Inválido")
        val lib = if (v > 0) autorizar(b, "Desconto") else 0
        venda = venda.copy(desconto = v, codFuncLibDesc = lib)
        return vendaJson()
    }

    private fun pagamento(b: JSONObject): JSONObject {
        exigirVenda()
        if (venda.itens.isEmpty()) throw ApiErro(409, "A venda não tem itens.")
        val forma = b.optString("forma").lowercase()
        val cod = b.optString("codcob").ifEmpty { cobDaForma(forma) }
        if (cod.isEmpty()) throw ApiErro(422, "Forma de pagamento não configurada: $forma")
        val cob = repo.cobranca(cod) ?: throw ApiErro(422, "Cobrança não encontrada no caixa: $cod")
        val falta = venda.falta
        if (falta <= 0) throw ApiErro(409, "A venda já está paga.")
        val valor = arred(b.optDouble("valor", falta))
        if (valor <= 0) throw ApiErro(422, "Informe o valor.")
        if (valor > falta && forma != "dinheiro") throw ApiErro(422, "O valor não pode ser maior que o saldo da venda.")
        val tef = b.optJSONObject("tef")?.let { t -> t.keys().asSequence().associateWith { k -> t.optString(k) } } ?: emptyMap()
        val pg = PagamentoFiscal(forma, cob.codCob, cob.descricao, cob.codCobSefaz,
            valor = minOf(valor, falta), valorEntregue = valor, troco = if (valor > falta) arred(valor - falta) else 0.0, tef = tef)
        venda = venda.copy(pagamentos = venda.pagamentos + pg)
        return vendaJson()
    }

    private fun vendaJson(): JSONObject {
        val itens = JSONArray()
        venda.itens.forEachIndexed { i, it ->
            itens.put(JSONObject().put("seq", i + 1).put("codprod", it.produto.codProd).put("codbarra", it.produto.codBarra)
                .put("descricao", it.produto.descricao).put("unidade", it.produto.unidade).put("qtde", it.qtde)
                .put("preco", it.produto.pVenda).put("total", it.total).put("emOferta", it.produto.emOferta))
        }
        val pags = JSONArray()
        venda.pagamentos.forEach {
            pags.put(JSONObject().put("codcob", it.codCob).put("descricao", it.descricao).put("valor", it.valor)
                .put("valorEntregue", it.valorEntregue).put("troco", it.troco))
        }
        return JSONObject().put("aberta", vendaAberta).put("itens", itens).put("pagamentos", pags)
            .put("subtotal", venda.subtotal).put("desconto", venda.desconto).put("total", venda.total)
            .put("pago", venda.pago).put("falta", venda.falta).put("troco", venda.troco)
            .put("cpf", venda.cpf ?: JSONObject.NULL).put("offline", semServidor || srv() == null)
    }

    // ---------- fechamento ----------

    private fun emitente(c: JSONObject): Emitente {
        val e = c.optJSONObject("emitente") ?: JSONObject()
        return Emitente(e.optString("cnpj"), e.optString("ie"), e.optString("nome"), e.optString("endereco"),
            e.optString("numero"), e.optString("bairro"), e.optString("cidade"), e.optInt("codIbge"), e.optString("uf"),
            e.optInt("cUF"), e.optString("cep"), e.optString("fone"), e.optString("crt", "3"))
    }

    private suspend fun finalizar(): JSONObject {
        exigirVenda()
        if (venda.itens.isEmpty()) throw ApiErro(409, "A venda não tem itens.")
        if (venda.pago < venda.total) throw ApiErro(409, "Falta pagar ${String.format(Locale("pt", "BR"), "%,.2f", venda.total - venda.pago)}.")
        val rateada = venda.rateada()
        val e = emitirEGravar(rateada)
        vendaAberta = false
        venda = VendaFiscal()
        return JSONObject().put("numNota", e.numero).put("troco", rateada.troco).put("enviadaWinThor", false).put("numTransVenda", 0)
            .put("mensagem", "Venda gravada no POS. Vai ao WinThor pela fila.")
            .put("nfce", JSONObject().put("tentouEmitir", true).put("autorizada", e.protocolo != null).put("contingencia", e.protocolo == null)
                .put("chave", e.nf.chave).put("protocolo", e.protocolo ?: "")
                .put("mensagem", e.aviso ?: if (e.protocolo != null) "Autorizada" else "NFC-e emitida em contingência off-line."))
            .put("impressao", e.danfe)
    }

    private class Emissao(val numero: Int, val nf: NfceEmitida, val protocolo: String?, val chaveNormal: String?,
        val danfe: JSONObject, val aviso: String?)

    /**
     * Numera (PARAMETRO.PROXNUMAUX), emite a NFC-e (normal pelo servidor ou em contingência), monta o DANFE
     * e grava NFSAID/SAIDAI/CRECEBER + o evento da venda, numa transação.
     */
    private suspend fun emitirEGravar(rateada: VendaFiscal): Emissao {
        val c = ctxJson()
        val assinador = CertificadoPos.assinador(ctx) ?: throw ApiErro(422, "O POS não tem o certificado A1 para emitir a NFC-e.")
        val numero = banco.proxNumNota().takeIf { it > 0 }
            ?: throw ApiErro(422, "Não é possível obter o próximo número de cupom! Faça a carga com o servidor.")
        val quando = Date()
        val emit = emitente(c)
        val cfg = Carga.configNfce(c.optJSONObject("nfce") ?: JSONObject())

        var protocolo: String? = null
        var chaveNormal: String? = null
        var aviso: String? = null
        var nf: NfceEmitida? = null
        val s = srv()
        if (s != null && !semServidor) {
            val normal = NfceXml.emitir(emit, cfg, rateada, numero, quando, assinador, contingencia = false)
            try {
                val r = s.obj("POST", "/nfce/autorizar", JSONObject().put("xml", normal.xml)
                    .put("parametro", banco.valoresDoPos()).put("codFunc", operador?.codFunc ?: 0))
                when {
                    r.optBoolean("autorizada") -> { protocolo = r.optString("protocolo"); nf = normal }
                    r.optBoolean("comunicou") ->
                        // Rejeição: a nota não existe para a SEFAZ e o número não foi usado. A venda continua aberta.
                        throw ApiErro(422, "NFC-e rejeitada pela SEFAZ (cStat ${r.optInt("cStat")}): ${r.optString("xMotivo")}")
                    else -> { chaveNormal = normal.chave; aviso = "SEFAZ sem resposta: NFC-e em contingência." }
                }
            } catch (e: ApiErro) {
                if (e.message?.startsWith("NFC-e rejeitada") == true) throw e
                if (e.status == 0) semServidor = true
                // Sem resposta (ou o servidor não conseguiu transmitir): se a nota normal chegou à SEFAZ, o servidor
                // consulta e cancela essa chave antes de mandar a contingência.
                chaveNormal = normal.chave
                aviso = "Sem resposta do servidor ou da SEFAZ: NFC-e em contingência."
            }
        }
        val emitida = nf ?: NfceXml.emitir(emit, cfg, rateada, numero, quando, assinador, contingencia = true)
        val danfe = DanfeLocal.montar(emit, rateada, emitida, caixa().optInt("numcx"), operador?.codFunc ?: 0, quando, protocolo)
        gravar(rateada, numero, emitida, quando, protocolo, chaveNormal)
        ultimoDanfe = danfe
        return Emissao(numero, emitida, protocolo, chaveNormal, danfe, aviso)
    }

    // ---------- sangria e suprimento (TRepoCaixa.RegistrarMovimento) ----------

    private fun movimento(nome: String, b: JSONObject): JSONObject {
        val valor = arred(b.optDouble("valor"))
        if (valor <= 0) throw ApiErro(422, "Informe o valor.")
        autorizar(b, nome)
        if (vendaAberta && venda.itens.isNotEmpty()) throw ApiErro(409, "Existe uma venda iniciada. Finalize ou cancele a venda antes.")
        val tipo = if (nome == "Sangria") "A" else "U"
        val db = banco.writableDatabase
        var coo = 0
        db.beginTransaction()
        try {
            coo = banco.parametro("PROXNUMCOO")?.toIntOrNull()?.takeIf { it > 0 } ?: 1
            banco.definirParametro(db, "PROXNUMCOO", coo + 1)
            val det = JSONObject().put("CODFILIAL", filial()).put("NUMCAIXA", caixa().optInt("numcx"))
                .put("NUMCAIXAFISCAL", caixa().optInt("numcxfiscal")).put("COO", coo).put("CCF", 0).put("GNF", 0)
                .put("CODCOB", "D").put("VALORPAGO", valor).put("VALORESTORNO", 0).put("INDICADORESTORNO", "N")
                .put("TIPO", tipo).put("DATA", SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date()))
                .put("CODBANCO", banco.parametro("CODBANCO")?.toIntOrNull() ?: 0).put("IMPORTADO", "N")
                .put("CODFUNC", operador?.codFunc ?: 0)
            if (banco.existeTabela("PCDETALHECUPOM"))
                banco.inserir(db, "PCDETALHECUPOM", det.keys().asSequence().associateWith { det.opt(it) })
            banco.enfileirar(db, "movimento", "movimento-${filial()}-${caixa().optInt("numcx")}-$coo-" + det.getString("DATA"),
                JSONObject().put("detalhe", det).put("parametro", banco.valoresDoPos()).put("codFunc", operador?.codFunc ?: 0)
                    .put("observacao", b.optString("observacao")))
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return JSONObject().put("coo", coo).put("valor", valor).put("impressao", comprovante(nome.uppercase(), listOf(
            "Valor R$ " + String.format(Locale("pt", "BR"), "%,.2f", valor), "COO $coo", b.optString("observacao"))))
    }

    // ---------- PIX (Payment Hub, pelo servidor) ----------

    private fun carteirasJson(): JSONArray {
        val a = JSONArray()
        repo.carteirasDigitais().forEach {
            a.put(JSONObject().put("codcob", it.codCob).put("descricao", it.descricao)
                .put("nome", it.nome).put("codCobSefaz", it.codCobSefaz))
        }
        return a
    }

    private suspend fun criarPix(): JSONObject = criarCobrancaHub(cobDaForma("pix"))

    private suspend fun criarHub(b: JSONObject): JSONObject {
        val cod = b.optString("codcob").ifBlank { cobDaForma(b.optString("forma").ifBlank { "pix" }) }
        return criarCobrancaHub(cod)
    }

    private suspend fun criarCobrancaHub(codCob: String): JSONObject {
        exigirVenda()
        if (venda.itens.isEmpty()) throw ApiErro(409, "A venda não tem itens.")
        val falta = venda.falta
        if (falta <= 0) throw ApiErro(409, "A venda já está paga.")
        val carteira = repo.carteiraDigital(codCob)
            ?: throw ApiErro(422, "Cobrança $codCob não é carteira digital do Payment Hub.")
        val nome = carteira.nome.ifBlank { if (carteira.codCob.equals("PIX", true)) "pix" else carteira.descricao }
        val r = noServidor("POST", "/pix/cobrancas", JSONObject().put("valor", falta).put("codFunc", operador?.codFunc ?: 0)
            .put("nomeCarteira", nome)) as JSONObject
        pixTransacao = r.optString("transacao")
        pixCodCob = carteira.codCob
        pixForma = if (carteira.codCob.equals(cobDaForma("pix"), true) || nome.equals("pix", true)) "pix" else nome
        return r.put("codcob", pixCodCob).put("forma", pixForma).put("descricao", carteira.descricao)
    }

    private suspend fun statusPix(): JSONObject {
        exigirVenda()
        if (pixTransacao.isEmpty()) throw ApiErro(409, "Não há pagamento do Hub aguardando confirmação.")
        val st = noServidor("GET", "/pix/cobrancas/$pixTransacao") as JSONObject
        return aplicarStatusHub(st)
    }

    /** Aplica o aviso do WebSocket (ou a consulta GET) na venda local. */
    fun aplicarStatusHub(st: JSONObject): JSONObject {
        exigirVenda()
        if (pixTransacao.isEmpty()) throw ApiErro(409, "Não há pagamento do Hub aguardando confirmação.")
        val aviso = st.optString("transacao")
        if (aviso.isNotBlank() && aviso != pixTransacao)
            throw ApiErro(409, "O aviso do Hub não é da cobrança desta venda.")
        val status = st.optString("status")
        if (status == "aprovado") {
            val tx = pixTransacao
            val cod = pixCodCob.ifBlank { cobDaForma("pix") }
            val forma = pixForma.ifBlank { "pix" }
            pixTransacao = ""
            pixCodCob = ""
            pagamento(JSONObject().put("forma", forma).put("codcob", cod).put("valor", venda.falta).put("tef", JSONObject()
                .put("pix.nsu", st.optString("nsu")).put("pix.transacao", tx).put("pix.processador", st.optString("processador"))))
        } else if (status == "cancelado" || status == "erro") {
            pixTransacao = ""
            pixCodCob = ""
        }
        return JSONObject().put("status", status).put("mensagem", st.optString("mensagem")).put("venda", vendaJson())
    }

    fun transacaoPix(): String = pixTransacao
    fun formaPix(): String = pixForma

    // ---------- venda assistida (só WinThor, pelo servidor) ----------

    private suspend fun faturarVA(num: String): JSONObject {
        if (vendaAberta && venda.itens.isNotEmpty()) throw ApiErro(409, "Existe uma venda iniciada. Finalize ou cancele a venda antes.")
        return noServidor("POST", "/va/pedidos/$num/faturar", JSONObject().put("codFunc", operador?.codFunc ?: 0)) as JSONObject
    }

    /**
     * F10 do 2030: se PARAMETRO.DATAHORA_PRIMEIRODOCUMENTO_ECF está nula ou de outro dia, grava agora
     * no SQLite. A atualização de PCFILIAL no WinThor fica com a fila/servidor quando houver rede.
     */
    private fun inicioDia(): JSONObject {
        if (operador == null) throw ApiErro(401, "Sessão inválida ou expirada. Faça o login de novo.")
        val agora = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(Date())
        val hoje = agora.take(10)
        val atual = banco.parametro("DATAHORA_PRIMEIRODOCUMENTO_ECF")
        val gravou = atual.isNullOrBlank() || !atual.startsWith(hoje)
        if (gravou) {
            val db = banco.writableDatabase
            banco.garantirParametro(db)
            banco.definirParametro(db, "DATAHORA_PRIMEIRODOCUMENTO_ECF", agora)
        }
        return JSONObject().put("gravou", gravou).put("dataHora", if (gravou) agora else atual)
    }

    private fun comprovante(titulo: String, linhas: List<String>): JSONObject {
        val a = JSONArray()
        fun t(x: String, al: String = "esquerda", tam: String = "normal") =
            a.put(JSONObject().put("tipo", "texto").put("texto", x).put("alinhamento", al).put("tamanho", tam))
        t(ctxJson().optJSONObject("emitente")?.optString("nome").orEmpty(), "centro")
        t("COMPROVANTE NÃO FISCAL", "centro")
        a.put(JSONObject().put("tipo", "linha"))
        t(titulo, "centro", "grande")
        linhas.filter { it.isNotBlank() }.forEach { t(it) }
        a.put(JSONObject().put("tipo", "linha"))
        t(SimpleDateFormat("dd/MM/yyyy HH:mm:ss", Locale.US).format(Date()), "centro")
        t("Caixa ${caixa().optInt("numcx")} - Operador ${operador?.codFunc ?: 0}", "centro")
        return JSONObject().put("colunas", DanfeLocal.COLUNAS).put("linhas", a)
    }

    /** Linhas de uma consulta como JSON (nomes das colunas como estão no SQLite, iguais ao GDB). */
    private fun linhas(sql: String, args: Array<String>): JSONArray {
        val a = JSONArray()
        try {
            banco.readableDatabase.rawQuery(sql, args).use { c ->
                while (c.moveToNext()) {
                    val o = JSONObject()
                    for (i in 0 until c.columnCount) o.put(c.getColumnName(i).uppercase(), when (c.getType(i)) {
                        android.database.Cursor.FIELD_TYPE_NULL -> JSONObject.NULL
                        android.database.Cursor.FIELD_TYPE_INTEGER -> c.getLong(i)
                        android.database.Cursor.FIELD_TYPE_FLOAT -> c.getDouble(i)
                        else -> c.getString(i)
                    })
                    a.put(o)
                }
            }
        } catch (_: android.database.sqlite.SQLiteException) {
            // tabela que esta carga não trouxe
        }
        return a
    }

    /** Cadastros dos itens, como estão no SQLite: o servidor monta o produto completo com eles (TRepoCadastros). */
    private fun cadastrosDaVenda(v: VendaFiscal): JSONObject {
        val prods = v.itens.map { it.produto.codProd.toString() }.distinct()
        val sts = v.itens.map { it.produto.codSt.toString() }.distinct()
        val cobs = v.pagamentos.map { it.codCob }.distinct()
        fun em(l: List<String>) = l.joinToString(",") { "?" }
        return JSONObject()
            .put("PRODUTO", linhas("SELECT * FROM PRODUTO WHERE CODPROD IN (${em(prods)})", prods.toTypedArray()))
            .put("EMBALAGEM", linhas("SELECT * FROM EMBALAGEM WHERE CODPROD IN (${em(prods)})", prods.toTypedArray()))
            .put("ESTOQUE", linhas("SELECT * FROM ESTOQUE WHERE CODFILIAL = ? AND CODPROD IN (${em(prods)})", arrayOf(filial()) + prods))
            .put("TABPR", linhas("SELECT * FROM TABPR WHERE NUMREGIAO = ? AND CODPROD IN (${em(prods)})", arrayOf(regiao().toString()) + prods))
            .put("TRIBUTACAO", linhas("SELECT * FROM TRIBUTACAO WHERE CODTRIBUT IN (${em(sts)})", sts.toTypedArray()))
            .put("COBRANCA", linhas("SELECT * FROM COBRANCA WHERE CODCOB IN (${em(cobs)})", cobs.toTypedArray()))
            .put("CLIENTE", linhas("SELECT * FROM CLIENTE WHERE CODCLI = ?", arrayOf(codCli.toString())))
            .put("PLANOPAGTO", linhas("SELECT * FROM PLANOPAGTO WHERE CODPLPAG = ?", arrayOf(codPlPag.toString())))
    }

    /** NFSAID/SAIDAI/CRECEBER no SQLite (mesmas colunas do Firebird) + o evento para o WinThor, numa transação. */
    private fun gravar(v: VendaFiscal, numero: Int, nf: NfceEmitida, quando: Date, protocolo: String?, chaveNormal: String?) {
        val iso = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US)
        val sql = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US)
        val op = operador
        val autorizada = protocolo != null
        val payload = JSONObject()
            .put("numNota", numero).put("dataHora", iso.format(quando))
            .put("horaInicio", iso.format(Date(if (v.horaInicio > 0) v.horaInicio else quando.time)))
            .put("codCli", codCli).put("codVend", codVend).put("codSup", codSup).put("codPlPag", codPlPag).put("codCob", codCob)
            .put("numRegiao", regiao()).put("desconto", v.desconto).put("codFuncLibDesc", v.codFuncLibDesc)
            .put("codFunc", op?.codFunc ?: 0)
            .put("consumidor", v.cpf?.let { JSONObject().put("cpf", it).put("nome", "CONSUMIDOR FINAL") } ?: JSONObject.NULL)
            .put("itens", JSONArray().apply {
                v.itens.forEach { put(JSONObject().put("codprod", it.produto.codProd).put("codbarra", it.produto.codBarra)
                    .put("qtde", it.qtde).put("preco", it.produto.pVenda).put("total", it.total)) }
            })
            .put("pagamentos", JSONArray().apply {
                v.pagamentos.forEach { pg ->
                    val o = JSONObject().put("forma", pg.forma).put("codcob", pg.codCob).put("valor", pg.valor)
                        .put("valorEntregue", pg.valorEntregue).put("troco", pg.troco)
                        .put("tef", JSONObject(pg.tef.filterKeys { !it.startsWith("pix.") }))
                    if (pg.tef.containsKey("pix.transacao"))
                        o.put("pix", JSONObject().put("nsu", pg.tef["pix.nsu"]).put("transacao", pg.tef["pix.transacao"])
                            .put("processador", pg.tef["pix.processador"]))
                    put(o)
                }
            })
            .put("nfce", JSONObject().put("chave", nf.chave).put("xml", nf.xml).put("qrCode", nf.qrCode)
                .put("tpEmis", if (autorizada) "1" else "9").put("autorizada", autorizada).put("protocolo", protocolo ?: "")
                .put("chaveNormal", chaveNormal ?: ""))

        val db = banco.writableDatabase
        db.beginTransaction()
        try {
            banco.inserir(db, "NFSAID", mapOf(
                "NUMNOTA" to numero, "SERIE" to caixa().optInt("numcxfiscal").toString(), "CODFILIAL" to filial(),
                "NUMCX" to caixa().optInt("numcx"), "DTSAIDA" to sql.format(quando).take(10),
                "HORAINICIO" to sql.format(Date(if (v.horaInicio > 0) v.horaInicio else quando.time)),
                "CODCLI" to codCli, "CODVEND" to codVend, "CODFUNC" to (op?.codFunc ?: 0), "CODCOB" to codCob, "CODPLPAG" to codPlPag,
                "VLTOTAL" to v.total, "VLDESCONTO" to v.desconto, "CHAVENFCE" to nf.chave, "QRCODENFCE" to nf.qrCode,
                "SITUACAONFCE" to (if (autorizada) "100" else "CONT"), "TIPOEMISSAO" to (if (autorizada) "1" else "9"),
                "PROTOCOLONFCE" to protocolo,
            ))
            v.itens.forEachIndexed { i, it ->
                banco.inserir(db, "SAIDAI", mapOf(
                    "NUMNOTA" to numero, "NUMSEQ" to i + 1, "CODPROD" to it.produto.codProd, "CODBARRA" to it.produto.codBarra,
                    "QT" to it.qtde, "PVENDA" to it.produto.pVenda, "PTABELA" to it.produto.pTabela, "CODST" to it.produto.codSt,
                    "PERICM" to it.produto.perIcm,
                ))
            }
            v.pagamentos.forEach {
                val tefCartao = it.tef["nsu"].orEmpty().isNotBlank() && it.tef["rede"].equals("GETNET", true)
                val parcelas = it.tef["parcelas"]?.toIntOrNull() ?: 1
                banco.inserir(db, "CRECEBER", mapOf(
                    "NUMNOTA" to numero, "CODCOB" to it.codCob, "VALOR" to it.valor, "VLAUX" to it.valorEntregue,
                    "TEF" to if (tefCartao) "S" else "N",
                    "POS" to if (tefCartao) "S" else "N",
                    "NSUTEF" to it.tef["nsu"],
                    "CODAUTORIZACAOTEF" to it.tef["autorizacao"],
                    "TIPOOPERACAOTEF" to it.tef["tipo"],
                    "CODBANDEIRATEF" to (it.tef["codigoBandeira"] ?: it.tef["bandeira"])?.take(5),
                    "QTPARCELAS" to parcelas,
                    "PARCELAMENTOTEF" to if (parcelas > 1) "S" else "N",
                    "NSUHOST" to it.tef["nsuHost"],
                    "SERIALPOS" to it.tef["serialPos"],
                    "NSUPAGDIGITAL" to it.tef["pix.nsu"],
                ))
            }
            banco.definirParametro(db, "PROXNUMAUX", numero + 1)
            banco.definirParametro(db, "NUMNOTAULT", numero)
            payload.put("cadastros", cadastrosDaVenda(v)).put("parametro", banco.valoresDoPos())
            banco.enfileirar(db, "venda", "venda-${filial()}-${caixa().optInt("numcxfiscal")}-$numero", payload)
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    fun encerrar() { operador = null; vendaAberta = false; venda = VendaFiscal() }
}
