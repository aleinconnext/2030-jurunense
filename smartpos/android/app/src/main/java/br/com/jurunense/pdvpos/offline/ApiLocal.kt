package br.com.jurunense.pdvpos.offline

import android.content.Context
import br.com.jurunense.pdvpos.api.ApiErro
import br.com.jurunense.pdvpos.fiscal.Assinador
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
 * O caixa do POS sem o servidor: responde as mesmas rotas da API Delphi (smartpos/api) com o SQLite,
 * para as telas não mudarem entre on-line e off-line. As regras são as do servidor (uApi.Rotas):
 * supervisor para desconto e cancelamento, fração, venda proibida, troco só no dinheiro.
 * A NFC-e sai em contingência (tpEmis 9), assinada no POS, e a venda entra na fila (_FILA) para o
 * servidor gravar no GDB, transmitir à SEFAZ e mandar ao WinThor quando a rede voltar.
 */
class ApiLocal(private val ctx: Context, val banco: BancoLocal) {
    private val repo = RepoLocal(banco)

    var demonstracao = false
    private var assinadorDemo: Assinador? = null

    private var operador: RepoLocal.Operador? = null
    private var vendaAberta = false
    private var venda = VendaFiscal()
    private var codCli = 0
    private var codVend = 0
    private var codSup = 0
    private var codPlPag = 0
    private var codCob = "D"
    private var ultimoDanfe: JSONObject? = null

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
            metodo == "POST" && rota == "/sessao/logout" -> {
                if (vendaAberta && venda.itens.isNotEmpty()) throw ApiErro(409, "Existe uma venda iniciada. Finalize ou cancele a venda antes de sair.")
                operador = null; JSONObject()
            }
            metodo == "POST" && rota == "/caixa/inicio-dia" -> JSONObject()
            demonstracao && metodo == "POST" && rota == "/caixa/sangria" -> movimentoDemo("Sangria", b)
            demonstracao && metodo == "POST" && rota == "/caixa/suprimento" -> movimentoDemo("Suprimento", b)
            demonstracao && rota == "/caixa/validar-notas" -> JSONObject().put("verificadas", notasDemo).put("enviadas", 0)
                .put("jaExistiam", 0).put("erros", 0).put("mensagens", "Modo demonstração: nada vai para o WinThor.")
            demonstracao && metodo == "GET" && rota == "/va/pedidos" -> pedidosDemo()
            demonstracao && metodo == "GET" && seg.size == 3 && seg[0] == "va" -> pedidoDemo(seg[2])
            demonstracao && metodo == "POST" && seg.size == 4 && seg[0] == "va" && seg[3] == "faturar" -> faturarDemo(seg[2])
            demonstracao && metodo == "POST" && rota == "/vendas/atual/pix" -> pixDemo()
            demonstracao && metodo == "GET" && rota == "/vendas/atual/pix" -> pixStatusDemo()
            rota.startsWith("/caixa/") -> throw ApiErro(422, "Sangria, suprimento e envio de notas precisam do servidor da loja (POS off-line).")
            rota.startsWith("/va/") -> throw ApiErro(422, "A venda assistida precisa do WinThor (POS off-line).")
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
            rota.startsWith("/vendas/atual/pix") -> throw ApiErro(422, "O PIX precisa da internet do servidor da loja. Use cartão ou dinheiro no modo off-line.")
            metodo == "POST" && rota == "/vendas/atual/finalizar" -> finalizar()
            metodo == "GET" && rota == "/nfce/ultima" -> ultimoDanfe ?: throw ApiErro(404, "Nenhuma nota impressa neste caixa.")
            else -> throw ApiErro(422, "Função indisponível com o POS off-line.")
        }
    }

    // ---------- sessão ----------

    private fun login(b: JSONObject): JSONObject {
        val mat = b.optInt("matricula")
        val op = repo.operador(mat) ?: throw ApiErro(422, "Operador não encontrado ou inativo.")
        if (!senhaConfere(op, b.optString("senha"))) throw ApiErro(422, "Senha inválida.")
        operador = op
        return JSONObject().put("token", "offline")
    }

    private fun senhaConfere(op: RepoLocal.Operador, senha: String): Boolean {
        if (caixa().optBoolean("senhaSemValidacao")) return true
        return op.senhaHash.isNotEmpty() && op.senhaHash.equals(RepoLocal.hashSenha(serial(), op.codFunc, senha), ignoreCase = true)
    }

    private fun sessao(): JSONObject {
        val op = operador ?: throw ApiErro(401, "Sessão inválida ou expirada. Faça o login de novo.")
        val c = ctxJson()
        return JSONObject()
            .put("operador", JSONObject().put("matricula", op.codFunc).put("nome", op.nome))
            .put("caixa", JSONObject().put("numcx", caixa().optInt("numcx")).put("filial", filial())
                .put("empresa", c.optJSONObject("emitente")?.optString("nome")).put("pixHabilitado", demonstracao))
            .put("winthorOnline", false).put("offline", true).put("vendaAberta", vendaAberta)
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
        if (!demonstracao && CertificadoPos.assinador(ctx) == null)
            throw ApiErro(422, "O POS não tem o certificado A1 da rotina 535. Faça a carga com o servidor para vender off-line.")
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
        if (forma == "pix" && !demonstracao) throw ApiErro(422, "O PIX precisa do servidor da loja.")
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
            .put("cpf", venda.cpf ?: JSONObject.NULL).put("offline", true)
    }

    // ---------- fechamento ----------

    private fun emitente(c: JSONObject): Emitente {
        val e = c.optJSONObject("emitente") ?: JSONObject()
        return Emitente(e.optString("cnpj"), e.optString("ie"), e.optString("nome"), e.optString("endereco"),
            e.optString("numero"), e.optString("bairro"), e.optString("cidade"), e.optInt("codIbge"), e.optString("uf"),
            e.optInt("cUF"), e.optString("cep"), e.optString("fone"), e.optString("crt", "3"))
    }

    private fun finalizar(): JSONObject {
        exigirVenda()
        if (venda.itens.isEmpty()) throw ApiErro(409, "A venda não tem itens.")
        if (venda.pago < venda.total) throw ApiErro(409, "Falta pagar ${String.format(Locale("pt", "BR"), "%,.2f", venda.total - venda.pago)}.")
        val rateada = venda.rateada()
        val (numero, nf, danfe) = emitirEGravar(rateada)
        vendaAberta = false
        venda = VendaFiscal()
        return JSONObject().put("numNota", numero).put("troco", rateada.troco).put("enviadaWinThor", false).put("numTransVenda", 0)
            .put("mensagem", if (demonstracao) "Modo demonstração: a nota fica só neste POS."
                else "Venda off-line: a nota fica no POS e vai ao servidor quando a rede voltar.")
            .put("nfce", JSONObject().put("tentouEmitir", true).put("autorizada", false).put("contingencia", true)
                .put("chave", nf.chave).put("protocolo", "").put("mensagem", "NFC-e emitida em contingência off-line."))
            .put("impressao", danfe)
    }

    /** Numera, emite a NFC-e em contingência, monta o DANFE e grava (NFSAID/SAIDAI/CRECEBER + fila). */
    private fun emitirEGravar(rateada: VendaFiscal): Triple<Int, br.com.jurunense.pdvpos.fiscal.NfceEmitida, JSONObject> {
        val c = ctxJson()
        val assinador = if (demonstracao) (assinadorDemo ?: CertificadoPos.assinadorDemonstracao().also { assinadorDemo = it })
        else CertificadoPos.assinador(ctx) ?: throw ApiErro(422, "O POS não tem o certificado A1 para emitir em contingência.")
        val numero = (banco.config("proxNumNota")?.toIntOrNull() ?: 0).takeIf { it > 0 }
            ?: throw ApiErro(422, "Não é possível obter o próximo número de cupom! Faça a carga com o servidor.")
        val quando = Date()
        val emit = emitente(c)
        val nf = NfceXml.emitir(emit, Carga.configNfce(c.optJSONObject("nfce") ?: JSONObject()), rateada, numero, quando, assinador)
        val danfe = DanfeLocal.montar(emit, rateada, nf, caixa().optInt("numcx"), operador?.codFunc ?: 0, demonstracao, quando)
        gravar(rateada, numero, nf, quando)
        ultimoDanfe = danfe
        if (demonstracao) notasDemo++
        return Triple(numero, nf, danfe)
    }

    // ---------- modo demonstração: o resto do caixa, como no simulador HTML ----------

    private var notasDemo = 0
    private var pixInicio = 0L
    private val faturadosDemo = mutableSetOf<String>()

    private class PedidoDemo(val numped: String, val cliente: String, val vendedor: String, val itens: List<Pair<String, Double>>, val codCob: String)

    private val pedidosVaDemo = listOf(
        PedidoDemo("1048213", "CONSTRUTORA EXEMPLO LTDA", "VENDEDOR 12", listOf("7896005800012" to 10.0, "7898921370013" to 6.0), "BL"),
        PedidoDemo("1048220", "CLIENTE EXEMPLO", "VENDEDOR 07", listOf("7891136090018" to 2.0, "7898043420253" to 1.0), "CAR"),
    )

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
        t("DEMONSTRAÇÃO", "centro")
        return JSONObject().put("colunas", DanfeLocal.COLUNAS).put("linhas", a)
    }

    private fun movimentoDemo(nome: String, b: JSONObject): JSONObject {
        val valor = arred(b.optDouble("valor"))
        if (valor <= 0) throw ApiErro(422, "Informe o valor.")
        autorizar(b, nome)
        val coo = (banco.config("cooDemo")?.toIntOrNull() ?: 0) + 1
        banco.salvarConfig("cooDemo", coo.toString())
        return JSONObject().put("coo", coo).put("valor", valor).put("impressao", comprovante(nome.uppercase(), listOf(
            "Valor R$ " + String.format(Locale("pt", "BR"), "%,.2f", valor), "COO $coo", b.optString("observacao"))))
    }

    private fun itensPedido(p: PedidoDemo) = p.itens.mapNotNull { (cod, qt) ->
        repo.buscarProduto(cod, filial(), regiao())?.let { ItemFiscal(it, qt, arred(it.pVenda * qt)) }
    }

    private fun pedidosDemo() = JSONArray().apply {
        pedidosVaDemo.filter { it.numped !in faturadosDemo }.forEach { p ->
            put(JSONObject().put("numped", p.numped.toLong()).put("cliente", p.cliente).put("vendedor", p.vendedor)
                .put("valor", arred(itensPedido(p).sumOf { it.total })).put("cobranca", repo.cobranca(p.codCob)?.descricao ?: p.codCob))
        }
    }

    private fun pedidoDemo(num: String): JSONObject {
        val p = pedidosVaDemo.firstOrNull { it.numped == num } ?: throw ApiErro(404, "Pedido $num não encontrado.")
        val itens = itensPedido(p)
        return JSONObject().put("numped", num.toLong())
            .put("itens", JSONArray().apply { itens.forEach { put(JSONObject().put("descricao", it.produto.descricao).put("qtde", it.qtde).put("preco", it.produto.pVenda)) } })
            .put("formaPagamento", JSONArray().put(JSONObject().put("cobranca", repo.cobranca(p.codCob)?.descricao ?: p.codCob)
                .put("valor", arred(itens.sumOf { it.total }))))
    }

    private fun faturarDemo(num: String): JSONObject {
        if (vendaAberta && venda.itens.isNotEmpty()) throw ApiErro(409, "Existe uma venda iniciada. Finalize ou cancele a venda antes.")
        val p = pedidosVaDemo.firstOrNull { it.numped == num } ?: throw ApiErro(404, "Pedido $num não encontrado.")
        if (num in faturadosDemo) throw ApiErro(409, "O pedido $num já foi faturado.")
        val itens = itensPedido(p)
        val cob = repo.cobranca(p.codCob) ?: throw ApiErro(422, "Cobrança não encontrada no caixa: ${p.codCob}")
        val total = arred(itens.sumOf { it.total })
        val v = VendaFiscal(itens = itens, pagamentos = listOf(PagamentoFiscal(if (p.codCob == "CAR") "credito" else "boleto",
            cob.codCob, cob.descricao, cob.codCobSefaz, total, total, 0.0)), horaInicio = System.currentTimeMillis()).rateada()
        val (numero, _, danfe) = emitirEGravar(v)
        faturadosDemo += num
        return JSONObject().put("numPedTV8", num.toLong() + 1).put("numTransVenda", 900000L + numero).put("numNota", numero).put("impressao", danfe)
    }

    private fun pixDemo(): JSONObject {
        exigirVenda()
        if (venda.itens.isEmpty()) throw ApiErro(409, "A venda não tem itens.")
        val falta = venda.falta
        if (falta <= 0) throw ApiErro(409, "A venda já está paga.")
        pixInicio = System.currentTimeMillis()
        val txt = "00020126360014BR.GOV.BCB.PIX0114DEMONSTRACAO52040000530398654" +
            String.format(Locale.US, "%02d%.2f", String.format(Locale.US, "%.2f", falta).length, falta) + "5802BR5912JURUNENSE6005BELEM6304ABCD"
        val m = com.google.zxing.qrcode.QRCodeWriter().encode(txt, com.google.zxing.BarcodeFormat.QR_CODE, 0, 0,
            mapOf(com.google.zxing.EncodeHintType.MARGIN to 2))
        val esc = 8
        val bmp = android.graphics.Bitmap.createBitmap(m.width * esc, m.height * esc, android.graphics.Bitmap.Config.ARGB_8888)
        for (y in 0 until m.height) for (x in 0 until m.width) {
            val cor = if (m[x, y]) android.graphics.Color.BLACK else android.graphics.Color.WHITE
            for (dy in 0 until esc) for (dx in 0 until esc) bmp.setPixel(x * esc + dx, y * esc + dy, cor)
        }
        val out = java.io.ByteArrayOutputStream()
        bmp.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, out)
        return JSONObject().put("valor", falta).put("transacao", "DEMO$pixInicio")
            .put("qrcodePngBase64", android.util.Base64.encodeToString(out.toByteArray(), android.util.Base64.NO_WRAP))
    }

    /** O "cliente" paga o PIX sozinho uns 6 segundos depois de o QR aparecer. */
    private fun pixStatusDemo(): JSONObject {
        exigirVenda()
        val st = when {
            pixInicio == 0L -> "cancelado"
            System.currentTimeMillis() - pixInicio < 6000 -> "aguardando"
            else -> {
                pixInicio = 0L
                pagamento(JSONObject().put("forma", "pix").put("valor", venda.falta))
                "aprovado"
            }
        }
        return JSONObject().put("status", st).put("mensagem", if (st == "aprovado") "PIX recebido (demonstração)." else "").put("venda", vendaJson())
    }

    /** NFSAID/SAIDAI/CRECEBER no SQLite (mesmas colunas do Firebird) + a fila para o servidor, numa transação. */
    private fun gravar(v: VendaFiscal, numero: Int, nf: br.com.jurunense.pdvpos.fiscal.NfceEmitida, quando: Date) {
        val iso = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US)
        val sql = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US)
        val op = operador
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
                v.pagamentos.forEach { put(JSONObject().put("forma", it.forma).put("codcob", it.codCob).put("valor", it.valor)
                    .put("valorEntregue", it.valorEntregue).put("troco", it.troco).put("tef", JSONObject(it.tef))) }
            })
            .put("nfce", JSONObject().put("chave", nf.chave).put("xml", nf.xml).put("qrCode", nf.qrCode))
            .put("demonstracao", demonstracao)

        val db = banco.writableDatabase
        db.beginTransaction()
        try {
            banco.inserir(db, "NFSAID", mapOf(
                "NUMNOTA" to numero, "DTSAIDA" to sql.format(quando).take(10), "HORAINICIO" to sql.format(Date(if (v.horaInicio > 0) v.horaInicio else quando.time)),
                "CODCLI" to codCli, "CODVEND" to codVend, "CODFUNC" to (op?.codFunc ?: 0), "CODCOB" to codCob, "CODPLPAG" to codPlPag,
                "VLTOTAL" to v.total, "VLDESCONTO" to v.desconto, "CHAVENFCE" to nf.chave, "QRCODENFCE" to nf.qrCode,
                "SITUACAONFCE" to "CONT", "TIPOEMISSAO" to "9",
            ))
            v.itens.forEachIndexed { i, it ->
                banco.inserir(db, "SAIDAI", mapOf(
                    "NUMNOTA" to numero, "NUMSEQ" to i + 1, "CODPROD" to it.produto.codProd, "CODBARRA" to it.produto.codBarra,
                    "QT" to it.qtde, "PVENDA" to it.produto.pVenda, "PTABELA" to it.produto.pTabela, "CODST" to it.produto.codSt,
                    "PERICM" to it.produto.perIcm,
                ))
            }
            v.pagamentos.forEach {
                banco.inserir(db, "CRECEBER", mapOf("NUMNOTA" to numero, "CODCOB" to it.codCob, "VALOR" to it.valor, "VLAUX" to it.valorEntregue))
            }
            db.execSQL("INSERT INTO _FILA (NUMNOTA, CRIADO, CHAVE, PAYLOAD, ESTADO, MENSAGEM) VALUES (?, ?, ?, ?, 'PENDENTE', '')",
                arrayOf(numero, iso.format(quando), nf.chave, payload.toString()))
            banco.salvarConfigEm(db, "proxNumNota", (numero + 1).toString())
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    /** Operador que já entrou on-line (a rede caiu depois): segue com ele sem pedir a senha de novo. */
    fun entrarComo(matricula: Int) {
        operador = repo.operador(matricula) ?: throw ApiErro(422, "Operador $matricula não está na carga deste POS.")
    }

    fun encerrar() { operador = null; vendaAberta = false; venda = VendaFiscal() }
}
