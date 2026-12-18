package br.com.jurunense.pdvpos.ui

import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Base64
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import br.com.jurunense.pdvpos.BuildConfig
import br.com.jurunense.pdvpos.api.ApiErro
import br.com.jurunense.pdvpos.api.ApiPdv
import br.com.jurunense.pdvpos.pos.Cupom
import br.com.jurunense.pdvpos.pos.FormaCartao
import br.com.jurunense.pdvpos.pos.GetnetDeeplink
import br.com.jurunense.pdvpos.pos.Pos
import br.com.jurunense.pdvpos.pos.ResultadoCartao
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.json.JSONObject

/**
 * Estado e regras de navegação do app. Toda regra de negócio fica na API Delphi (que usa os mesmos
 * repositórios e serviços do PDV Windows); aqui só a sequência das telas, como no simulador.
 */
class PdvViewModel(private val pos: Pos, private val prefs: SharedPreferences) : ViewModel() {

    val api = ApiPdv(prefs.getString("api", BuildConfig.API_PADRAO) ?: BuildConfig.API_PADRAO)

    var tela by mutableStateOf(Tela.LOGIN); private set
    var carregando by mutableStateOf(false); private set
    var dialogo by mutableStateOf<Dialogo?>(null)
    var sessao by mutableStateOf(Sessao()); private set
    var venda by mutableStateOf(Venda()); private set
    var nota by mutableStateOf(Nota()); private set
    var cupom by mutableStateOf<Bitmap?>(null); private set
    var serial by mutableStateOf(prefs.getString("serial", "SIMULADOR-01") ?: "SIMULADOR-01"); private set
    var pedidosVA by mutableStateOf<List<PedidoVA>>(emptyList()); private set
    var detalheVA by mutableStateOf<DetalhePedidoVA?>(null); private set
    var movimento by mutableStateOf("Sangria"); private set
    var resumoDia by mutableStateOf(""); private set
    var vendasDia by mutableStateOf(0); private set
    var totalDia by mutableStateOf(0.0); private set
    val posSimulado get() = pos.simulado
    val urlApi get() = api.baseUrl

    /** Intent que a Activity deve abrir (app de pagamento da Getnet). */
    var intentPendente by mutableStateOf<Intent?>(null); private set
    private var pedindoSerial = false
    private var cartaoPendente: Triple<FormaCartao, Double, Int>? = null
    private var diaIniciado = false
    private var pixJob: Job? = null

    init {
        pos.intentInfo()?.let { pedindoSerial = true; intentPendente = it }
    }

    // ---------- infraestrutura ----------

    private fun executar(bloco: suspend () -> Unit) {
        viewModelScope.launch {
            carregando = true
            try {
                bloco()
            } catch (e: ApiErro) {
                if (e.status == 401) {
                    tela = Tela.LOGIN
                }
                dialogo = Dialogo.Mensagem("Atenção", e.message ?: "Erro")
            } catch (e: Exception) {
                dialogo = Dialogo.Mensagem("Erro", e.message ?: e.toString())
            } finally {
                carregando = false
            }
        }
    }

    /** Chama a API; se ela pedir senha de supervisor, abre o diálogo e repete com {"supervisor":{...}}. */
    private fun comSupervisor(motivo: String, chamada: suspend (JSONObject?) -> Unit) {
        executar {
            try {
                chamada(null)
            } catch (e: ApiErro) {
                if (!e.precisaSupervisor) throw e
                dialogo = Dialogo.Supervisor(PedidoSupervisor(motivo) { sup ->
                    dialogo = null
                    executar { chamada(sup) }
                })
            }
        }
    }

    private fun corpo(vararg pares: Pair<String, Any?>, supervisor: JSONObject? = null) = JSONObject().apply {
        pares.forEach { (k, v) -> put(k, v) }
        if (supervisor != null) put("supervisor", supervisor)
    }

    fun intentAberto() {
        intentPendente = null
    }

    /** O app da Getnet não abriu: esquece o que estava esperando. */
    fun intentFalhou() {
        pedindoSerial = false
        cartaoPendente = null
    }

    fun irPara(t: Tela) {
        tela = t
    }

    fun salvarConfig(url: String, novoSerial: String) {
        api.baseUrl = url.trim()
        serial = novoSerial.trim()
        prefs.edit().putString("api", api.baseUrl).putString("serial", serial).apply()
        tela = Tela.LOGIN
    }

    /** Resultado do app da Getnet (pagamento ou getinfos). */
    fun resultadoActivity(data: Intent?) {
        if (pedindoSerial) {
            pedindoSerial = false
            GetnetDeeplink.serial(data).takeIf { it.isNotBlank() }?.let { serial = it }
            return
        }
        val (forma, _, parcelas) = cartaoPendente ?: return
        cartaoPendente = null
        registrarCartao(forma, GetnetDeeplink.resultado(data, parcelas))
    }

    // ---------- caixa ----------

    fun entrar(matricula: String, senha: String) = executar {
        val r = api.obj("POST", "/sessao/login", corpo("serial" to serial, "matricula" to matricula.toIntOrNull(), "senha" to senha))
        api.token = r.optString("token")
        sessao = Sessao.de(api.obj("GET", "/sessao"))
        diaIniciado = false
        tela = Tela.MENU
    }

    fun sair() = executar {
        api.post("/sessao/logout")
        api.token = ""
        tela = Tela.LOGIN
    }

    fun novaVenda() = executar {
        if (!diaIniciado) {
            // F10 do 2030: registra o primeiro documento do dia (não faz nada se já estiver feito).
            api.post("/caixa/inicio-dia")
            diaIniciado = true
        }
        venda = Venda.de(api.obj("POST", "/vendas"))
        cupom = null
        nota = Nota()
        tela = Tela.ITENS
    }

    fun abrirMovimento(tipo: String) {
        movimento = tipo
        tela = Tela.MOVIMENTO
    }

    fun confirmarMovimento(valor: Double, observacao: String) =
        comSupervisor(movimento) { sup ->
            val r = api.obj("POST", "/caixa/" + movimento.lowercase(),
                corpo("valor" to valor, "observacao" to observacao, supervisor = sup))
            imprimir(r.optJSONObject("impressao"))
            dialogo = Dialogo.Mensagem(movimento, "$movimento de ${brl(valor)} registrada.")
            tela = Tela.MENU
        }

    fun enviarNotas() = executar {
        val r = api.obj("POST", "/caixa/validar-notas")
        dialogo = Dialogo.Mensagem("Enviar notas",
            "Verificadas: ${r.optInt("verificadas")}\nEnviadas: ${r.optInt("enviadas")}\n" +
                "Já estavam no WinThor: ${r.optInt("jaExistiam")}\nErros: ${r.optInt("erros")}\n${r.optString("mensagens")}".trim())
    }

    fun abrirFimDia() = executar {
        val r = api.obj("POST", "/caixa/validar-notas")
        resumoDia = "Vendas nesta sessão: $vendasDia\nTotal: ${brl(totalDia)}\n" +
            "Notas enviadas agora: ${r.optInt("enviadas")}\nErros de envio: ${r.optInt("erros")}"
        tela = Tela.FIM_DIA
    }

    fun fecharCaixa() = executar {
        api.post("/sessao/logout")
        api.token = ""
        vendasDia = 0
        totalDia = 0.0
        tela = Tela.LOGIN
    }

    fun segundaVia() = executar {
        imprimir(api.obj("GET", "/nfce/ultima"))
    }

    // ---------- itens ----------

    fun adicionar(codigo: String, qtde: Double = 1.0) {
        if (codigo.isBlank()) return
        executar {
            venda = Venda.de(api.obj("POST", "/vendas/atual/itens", corpo("codigo" to codigo.trim(), "qtde" to qtde)))
        }
    }

    fun lerCamera() = executar {
        val cod = pos.lerCodigo()
        if (cod == null) {
            dialogo = Dialogo.Mensagem("Leitor", "Este aparelho não tem leitor pela câmera. Digite o código ou use o leitor.")
        } else {
            venda = Venda.de(api.obj("POST", "/vendas/atual/itens", corpo("codigo" to cod, "qtde" to 1)))
        }
    }

    fun buscar(termo: String) = executar {
        val lista = api.lista("/produtos?busca=" + java.net.URLEncoder.encode(termo, "UTF-8"))
        val res = (0 until lista.length()).map {
            val p = lista.getJSONObject(it)
            ProdutoBusca(p.optString("codbarra").ifBlank { p.optString("codprod") }, p.optString("descricao"), p.optDouble("preco"))
        }
        dialogo = Dialogo.Busca(termo, res)
    }

    fun mudarQtde(item: ItemVenda, nova: Double) {
        if (nova <= 0) {
            comSupervisor("Cancelar item") { sup ->
                venda = Venda.de(api.obj("DELETE", "/vendas/atual/itens/${item.seq}", corpo(supervisor = sup)))
            }
            return
        }
        comSupervisor("Cancelar item") { sup ->
            venda = Venda.de(api.obj("PUT", "/vendas/atual/itens/${item.seq}", corpo("qtde" to nova, supervisor = sup)))
        }
    }

    fun cancelarVenda() {
        if (venda.itens.isEmpty()) {
            executar { api.delete("/vendas/atual"); tela = Tela.MENU }
            return
        }
        comSupervisor("Cancelar venda") { sup ->
            api.delete("/vendas/atual", corpo(supervisor = sup))
            venda = Venda()
            tela = Tela.MENU
        }
    }

    // ---------- cliente ----------

    fun confirmarCliente(cpf: String?) = executar {
        venda = Venda.de(api.obj("PUT", "/vendas/atual/consumidor", corpo("cpf" to (cpf?.filter { it.isDigit() } ?: ""))))
        tela = Tela.PAGAR
    }

    // ---------- pagamento ----------

    fun aplicarDesconto(valor: Double) = comSupervisor("Desconto de ${brl(valor)}") { sup ->
        dialogo = null
        venda = Venda.de(api.obj("POST", "/vendas/atual/desconto", corpo("valor" to valor, supervisor = sup)))
    }

    fun pagarDinheiro(recebido: Double) = executar {
        dialogo = null
        venda = Venda.de(api.obj("POST", "/vendas/atual/pagamentos", corpo("forma" to "dinheiro", "valor" to recebido)))
    }

    fun pagarCartao(forma: FormaCartao, parcelas: Int = 1) {
        dialogo = null
        val valor = venda.falta
        cartaoPendente = Triple(forma, valor, parcelas)
        val intent = pos.intentPagamento(forma, valor, parcelas, "PDV${sessao.numCx}")
        if (intent != null) {
            intentPendente = intent
        } else {
            dialogo = Dialogo.CartaoSimulado(forma.nome, valor, parcelas)
        }
    }

    /** Resposta do diálogo do cartão simulado. */
    fun cartaoSimulado(aprovar: Boolean) {
        val (forma, _, parcelas) = cartaoPendente ?: return
        cartaoPendente = null
        dialogo = null
        val r = if (aprovar) ResultadoCartao(true, "Aprovada", nsu = (100000000..999999999).random().toString(),
            autorizacao = (100000..999999).random().toString(), bandeira = "VISA", finalCartao = "1234", parcelas = parcelas)
        else ResultadoCartao(false, "Negada")
        registrarCartao(forma, r)
    }

    private fun registrarCartao(forma: FormaCartao, r: ResultadoCartao) {
        if (!r.aprovado) {
            dialogo = Dialogo.Mensagem("Cartão", r.mensagem)
            return
        }
        executar {
            val tef = JSONObject().put("nsu", r.nsu).put("autorizacao", r.autorizacao).put("bandeira", r.bandeira)
                .put("final", r.finalCartao).put("parcelas", r.parcelas).put("rede", "GETNET")
            venda = Venda.de(api.obj("POST", "/vendas/atual/pagamentos",
                corpo("forma" to forma.api, "valor" to venda.falta, "tef" to tef)))
        }
    }

    fun pagarPix() = executar {
        val r = api.obj("POST", "/vendas/atual/pix")
        val qr = r.optString("qrcodePngBase64").takeIf { it.isNotBlank() }?.let {
            val b = Base64.decode(it.substringAfter("base64,"), Base64.DEFAULT)
            BitmapFactory.decodeByteArray(b, 0, b.size)
        }
        dialogo = Dialogo.Pix(r.optDouble("valor"), qr, "Aguardando confirmação do pagamento…")
        pixJob?.cancel()
        pixJob = viewModelScope.launch {
            while (dialogo is Dialogo.Pix) {
                delay(3000)
                try {
                    val st = api.obj("GET", "/vendas/atual/pix")
                    venda = Venda.de(st.optJSONObject("venda") ?: JSONObject())
                    when (st.optString("status")) {
                        "aprovado" -> { dialogo = null; return@launch }
                        "cancelado", "erro" -> {
                            dialogo = Dialogo.Mensagem("PIX", "PIX não concluído. ${st.optString("mensagem")}")
                            return@launch
                        }
                    }
                } catch (_: Exception) {
                    // tenta de novo no próximo ciclo
                }
            }
        }
    }

    fun fecharPix() {
        pixJob?.cancel()
        dialogo = null
    }

    // ---------- finalizar e imprimir ----------

    fun finalizar() {
        nota = Nota(passos = listOf(
            Passo("Gravando a venda no caixa", EstadoPasso.RODANDO),
            Passo("Emitindo a NFC-e na SEFAZ-PA", EstadoPasso.RODANDO),
            Passo("Enviando ao WinThor", EstadoPasso.RODANDO),
            Passo("Imprimindo a nota"),
        ))
        tela = Tela.NOTA
        viewModelScope.launch {
            carregando = true
            try {
                val r = api.obj("POST", "/vendas/atual/finalizar")
                val nfce = r.optJSONObject("nfce") ?: JSONObject()
                val autorizada = nfce.optBoolean("autorizada")
                val cont = nfce.optBoolean("contingencia")
                val passos = nota.passos.toMutableList()
                passos[0] = passos[0].copy(estado = EstadoPasso.OK, detalhe = "Nota ${r.optInt("numNota")}")
                passos[1] = when {
                    autorizada -> passos[1].copy(estado = EstadoPasso.OK, detalhe = "Autorizada · protocolo ${nfce.optString("protocolo")}")
                    cont -> passos[1].copy(estado = EstadoPasso.AVISO, detalhe = "Emitida em contingência off-line")
                    else -> passos[1].copy(estado = EstadoPasso.ERRO, detalhe = nfce.optString("mensagem"))
                }
                passos[2] = if (r.optBoolean("enviadaWinThor")) passos[2].copy(estado = EstadoPasso.OK)
                else passos[2].copy(estado = EstadoPasso.AVISO, detalhe = r.optString("mensagem").ifBlank { "Fica pendente para o Enviar notas" })
                passos[3] = passos[3].copy(estado = EstadoPasso.RODANDO)
                nota = nota.copy(numNota = r.optInt("numNota"), chave = nfce.optString("chave"), contingencia = cont, passos = passos)

                val imp = r.optJSONObject("impressao")
                val p3 = try {
                    if (imp != null) {
                        imprimir(imp, mostrarErro = false)
                        passos[3].copy(estado = EstadoPasso.OK)
                    } else passos[3].copy(estado = EstadoPasso.AVISO, detalhe = "NFC-e sem autorização: nada para imprimir")
                } catch (e: Exception) {
                    passos[3].copy(estado = EstadoPasso.ERRO, detalhe = e.message ?: "Erro na impressora")
                }
                passos[3] = p3
                vendasDia += 1
                totalDia += venda.total
                nota = nota.copy(passos = passos, concluida = true)
            } catch (e: Exception) {
                // A venda não foi finalizada: volta para o pagamento com a mensagem da API.
                tela = Tela.PAGAR
                dialogo = Dialogo.Mensagem("Não foi possível finalizar", e.message ?: e.toString())
            } finally {
                carregando = false
            }
        }
    }

    private suspend fun imprimir(impressao: JSONObject?, mostrarErro: Boolean = true) {
        if (impressao == null) return
        val bmp = Cupom.desenhar(impressao)
        cupom = bmp
        try {
            pos.imprimir(bmp)
        } catch (e: Exception) {
            if (mostrarErro) dialogo = Dialogo.Mensagem("Impressora", e.message ?: "Erro na impressora") else throw e
        }
    }

    fun fecharCupom() {
        cupom = null
    }

    // ---------- venda assistida ----------

    fun abrirVendaAssistida() = executar {
        val l = api.lista("/va/pedidos")
        pedidosVA = (0 until l.length()).map {
            val p = l.getJSONObject(it)
            PedidoVA(p.optLong("numped"), p.optString("cliente"), p.optString("vendedor"), p.optDouble("valor"), p.optString("cobranca"))
        }
        detalheVA = null
        tela = Tela.VENDA_ASSISTIDA
    }

    fun abrirPedido(p: PedidoVA) = executar {
        val d = api.obj("GET", "/va/pedidos/${p.numped}")
        val itens = d.optJSONArray("itens")
        val formas = d.optJSONArray("formaPagamento")
        detalheVA = DetalhePedidoVA(
            p,
            (0 until (itens?.length() ?: 0)).map { val x = itens!!.getJSONObject(it); Triple(x.optString("descricao"), x.optDouble("qtde"), x.optDouble("preco")) },
            (0 until (formas?.length() ?: 0)).map { val x = formas!!.getJSONObject(it); "${x.optString("cobranca")} · ${brl(x.optDouble("valor"))}" },
        )
    }

    fun voltarPedidos() {
        detalheVA = null
    }

    fun faturarPedido() {
        val d = detalheVA ?: return
        executar {
            val r = api.obj("POST", "/va/pedidos/${d.pedido.numped}/faturar")
            detalheVA = d.copy(faturado = true, mensagem = "TV8 ${r.optLong("numPedTV8")} · transação ${r.optLong("numTransVenda")}")
            imprimir(r.optJSONObject("impressao"))
        }
    }
}
