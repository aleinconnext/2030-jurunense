package br.com.jurunense.pdvpos.ui

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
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
import br.com.jurunense.pdvpos.api.ConfigQr
import br.com.jurunense.pdvpos.api.RoteadorPdv
import br.com.jurunense.pdvpos.local.BancoLocal
import br.com.jurunense.pdvpos.local.Carga
import br.com.jurunense.pdvpos.offline.ApiLocal
import br.com.jurunense.pdvpos.offline.Demonstracao
import br.com.jurunense.pdvpos.offline.Sincronizador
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
 * Estado e regras de navegação do app. A venda acontece sempre no caixa do próprio POS ([ApiLocal], sobre
 * o SQLite com as tabelas do Firebird), com as regras do PDV Windows. O servidor da loja é só a ponte para
 * o WinThor, a SEFAZ e o Payment Hub: carga de dados, transmissão da NFC-e, PIX, venda assistida e a fila
 * de eventos ([Sincronizador]), que leva vendas, sangrias, suprimentos, abertura e fechamento ao WinThor.
 */
class PdvViewModel(private val pos: Pos, private val prefs: SharedPreferences, private val app: Context) : ViewModel() {

    private val bancoReal = BancoLocal(app)
    /** Cliente do servidor da loja; o token vem do registro do aparelho (tela Configurar). */
    private val servidor = ApiPdv(prefs.getString("api", BuildConfig.API_PADRAO) ?: BuildConfig.API_PADRAO)
        .also { it.token = prefs.getString("token", "") ?: "" }
    private val localReal = ApiLocal(app, bancoReal) { servidor.takeIf { registrado } }
    private val localDemo by lazy { ApiLocal(app, BancoLocal(app, "pdv2030-demo.db")).also { it.demonstracao = true } }
    private val sincronizador = Sincronizador(servidor, bancoReal)
    val api = RoteadorPdv(localReal)

    /** O aparelho tem servidor configurado e registrado ([Terminais] do PDV2030Api.ini). */
    private val registrado get() = prefs.getString("api", null) != null && servidor.token.isNotEmpty()

    /** Sem resposta do servidor da loja (ou sem servidor): o POS continua vendendo, com NFC-e em contingência. */
    var offline by mutableStateOf(false); private set
    var demonstracao by mutableStateOf(false); private set
    /** Eventos (vendas, sangrias, suprimentos, abertura e fechamento) esperando o servidor. */
    var pendentes by mutableStateOf(bancoReal.qtdePendentes()); private set
    var ultimaCarga by mutableStateOf(bancoReal.config("ultimaCarga") ?: ""); private set

    var tela by mutableStateOf(Tela.LOGIN); private set
    var carregando by mutableStateOf(false); private set
    var dialogo by mutableStateOf<Dialogo?>(null)
    var sessao by mutableStateOf(Sessao()); private set
    var venda by mutableStateOf(Venda()); private set
    var nota by mutableStateOf(Nota()); private set
    var cupom by mutableStateOf<Bitmap?>(null); private set
    var serial by mutableStateOf(serialInicial(prefs, pos)); private set
    var pedidosVA by mutableStateOf<List<PedidoVA>>(emptyList()); private set
    var detalheVA by mutableStateOf<DetalhePedidoVA?>(null); private set
    var movimento by mutableStateOf("Sangria"); private set
    var resumoDia by mutableStateOf(""); private set
    var vendasDia by mutableStateOf(0); private set
    var totalDia by mutableStateOf(0.0); private set
    val posSimulado get() = pos.simulado
    val urlApi get() = servidor.baseUrl
    val chaveRegistro get() = prefs.getString("chave", "") ?: ""
    /** Servidor ainda não configurado via QR / Salvar. */
    val semServidorConfigurado get() = prefs.getString("api", null) == null

    /** Intent que a Activity deve abrir (app de pagamento da Getnet). */
    var intentPendente by mutableStateOf<Intent?>(null); private set
    /** A Activity deve abrir o scanner de câmera (ZXing) para o QR do /setup. */
    var pedindoScanQr by mutableStateOf(false); private set
    private var pedindoSerial = false
    private var cartaoPendente: Triple<FormaCartao, Double, Int>? = null
    private var sincronizando: Job? = null
    private var pixJob: Job? = null
    private var ultimoQrBruto = ""

    init {
        if (prefs.getString("serial", null).isNullOrBlank() || prefs.getString("serial", null) == "SIMULADOR-01") {
            prefs.edit().putString("serial", serial).apply()
        }
        pos.intentInfo()?.let { pedindoSerial = true; intentPendente = it }
        offline = !registrado
    }

    private fun textoClipboard(): String {
        val cm = app.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager ?: return ""
        val clip = cm.primaryClip ?: return ""
        if (clip.itemCount <= 0) return ""
        return ConfigQr.limpar(clip.getItemAt(0).coerceToText(app)?.toString())
    }

    private fun copiarClipboard(texto: String) {
        val cm = app.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager ?: return
        cm.setPrimaryClip(ClipData.newPlainText("PDV2030", texto))
    }

    // ---------- infraestrutura ----------

    private fun executar(bloco: suspend () -> Unit) {
        viewModelScope.launch {
            carregando = true
            try {
                bloco()
            } catch (e: ApiErro) {
                dialogo = Dialogo.Mensagem("Atenção", e.message ?: "Erro")
            } catch (e: Exception) {
                dialogo = Dialogo.Mensagem("Erro", e.message ?: e.toString())
            } finally {
                carregando = false
                if (!demonstracao) offline = !registrado || localReal.semServidor
            }
        }
    }

    /** Chama o caixa; se ele pedir senha de supervisor, abre o diálogo e repete com {"supervisor":{...}}. */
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

    /**
     * Salva o endereço do servidor e registra o aparelho (POST /dispositivo/registro).
     * Preferível: [lerQrConfig] / [aplicarTextoQr] (QR por caixa gerado em GET /setup).
     * Endereço em branco no modo simulado: volta à demonstração.
     */
    fun salvarConfig(url: String, novoSerial: String, chave: String) = executar {
        concluirRegistro(url.trim(), novoSerial.trim().uppercase(), chave.trim(), qr = null)
    }

    /**
     * Lê o QR do /setup: Getnet tenta PosDigital; senão (ou se falhar) a Activity abre o ZXing.
     * Leitura válida registra na API na hora. Se cancelar, abre o diálogo já com clipboard/último QR.
     */
    fun lerQrConfig() {
        executar {
            val lido = runCatching { pos.lerCodigo() }.getOrNull()
            if (!lido.isNullOrBlank()) {
                aplicarTextoQr(lido)
                return@executar
            }
            pedindoScanQr = true
        }
    }

    fun scanQrSolicitado() {
        pedindoScanQr = false
    }

    fun resultadoScanQr(texto: String?) {
        viewModelScope.launch {
            carregando = true
            dialogo = Dialogo.Progresso("Configurando", "Validando QR e registrando na API…")
            try {
                val bruto = ConfigQr.limpar(texto)
                if (bruto.isBlank()) {
                    dialogo = Dialogo.Mensagem("QR", "A câmera não devolveu o código. Aponte de novo para o QR do /setup.")
                    return@launch
                }
                ultimoQrBruto = bruto
                aplicarTextoQr(bruto)
            } catch (e: ApiErro) {
                dialogo = Dialogo.Mensagem("Configuração", e.message ?: "Falha ao registrar no servidor.")
            } catch (e: Exception) {
                dialogo = Dialogo.Mensagem("Configuração", e.message ?: e.toString())
            } finally {
                carregando = false
                if (!demonstracao) offline = !registrado || localReal.semServidor
            }
        }
    }

    fun scanQrNegado() {
        dialogo = Dialogo.ColarQr(texto = textoClipboard().ifBlank { ultimoQrBruto })
    }

    fun pedirColarQr() {
        dialogo = Dialogo.ColarQr(texto = textoClipboard().ifBlank { ultimoQrBruto })
    }

    fun confirmarColarQr(texto: String) = executar {
        dialogo = null
        aplicarTextoQr(texto)
    }

    private suspend fun aplicarTextoQr(texto: String) {
        val bruto = ConfigQr.limpar(texto)
        ultimoQrBruto = bruto
        val qr = ConfigQr.parse(bruto)
            ?: throw ApiErro(422, "QR inválido. Gere de novo em http://IP:9000/setup (connection string pdv2030://conectar?…).")
        concluirRegistro(qr.url, serial, qr.chave, qr)
    }

    private suspend fun concluirRegistro(url: String, novoSerial: String, chave: String, qr: ConfigQr?) {
        serial = novoSerial.ifBlank { serial }.uppercase()
        val ed = prefs.edit().putString("serial", serial).putString("chave", chave)
        if (url.isBlank()) {
            servidor.baseUrl = BuildConfig.API_PADRAO
            servidor.token = ""
            ed.remove("api").remove("token").apply()
            offline = true
            tela = Tela.LOGIN
            return
        }
        // Emulador: conecta em 10.0.2.2; o corpo do registro mantém a URL do QR (assinatura).
        servidor.baseUrl = (qr?.urlConexao() ?: url.trimEnd('/'))
        ed.putString("api", servidor.baseUrl).apply()
        // Valida alcance da API antes do registro (mensagem clara se Wi-Fi/IP errado).
        try {
            servidor.get("/status")
        } catch (e: ApiErro) {
            throw ApiErro(
                e.status,
                "Não alcançou ${servidor.baseUrl}. Confira Wi-Fi do POS e se o PDV2030Api está no ar.\n${e.message}",
            )
        }
        registrar(qr)
        localReal.semServidor = false
        offline = false
        tela = Tela.LOGIN
        val caixaTxt = qr?.let { "caixa ${it.numCx} · série ${it.numCxFiscal} · filial ${it.codFilial}" }
            ?: "terminal $serial"
        dialogo = Dialogo.Mensagem(
            "POS configurado",
            "Vinculado ao $caixaTxt.\nServidor ${servidor.baseUrl}\n\n" +
                (if (localReal.disponivel) "Entre com a matrícula do 2030. Use Carga de dados no menu se precisar atualizar cadastros."
                else "Entre com a matrícula do 2030 e faça a primeira carga de dados."),
        )
    }

    private suspend fun registrar(qr: ConfigQr? = null) {
        servidor.token = ""
        val corpo = qr?.corpoRegistro(serial)
            ?: corpo("serial" to serial, "chave" to chaveRegistro)
        val r = servidor.obj("POST", "/dispositivo/registro", corpo)
        val tok = r.optString("token")
        if (tok.isBlank()) throw ApiErro(500, "API não devolveu token no registro.")
        servidor.token = tok
        prefs.edit().putString("token", servidor.token).putLong("tokenEm", System.currentTimeMillis()).apply()
    }

    /** O token vale 30 dias: renova em segundo plano quando passa de 7, para a NFC-e não cair em contingência à toa. */
    private fun renovarToken() {
        if (!registrado || System.currentTimeMillis() - prefs.getLong("tokenEm", 0) < 7L * 24 * 3600 * 1000) return
        viewModelScope.launch {
            try { registrar() } catch (e: ApiErro) {
                if (e.status == 403) { servidor.token = ""; prefs.edit().remove("token").apply() }
            } catch (_: Exception) { }
        }
    }

    /** Chama o servidor; se o token venceu (401), registra de novo com o serial e a chave salvos e repete. */
    private suspend fun <T> comRegistro(bloco: suspend () -> T): T = try {
        bloco()
    } catch (e: ApiErro) {
        if (e.status != 401) throw e
        registrar()
        bloco()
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

    // ---------- fila de eventos ----------

    /** Manda a fila ao servidor sem travar a tela. Chamado depois de cada venda e movimento e ao abrir o menu. */
    private fun sincronizarEmSegundoPlano() {
        if (demonstracao || !registrado || sincronizando?.isActive == true) return
        if (bancoReal.qtdePendentes() == 0) { pendentes = 0; return }
        sincronizando = viewModelScope.launch {
            try {
                val r = comRegistro { sincronizador.enviar() }
                pendentes = r.pendentes
                localReal.semServidor = r.semServidor
            } catch (_: Exception) {
                pendentes = bancoReal.qtdePendentes()
            } finally {
                if (!demonstracao) offline = !registrado || localReal.semServidor
            }
        }
    }

    /** Fila do servidor: manda agora e mostra o resultado. */
    fun enviarPendentes() = executar {
        if (demonstracao) throw ApiErro(422, "No modo demonstração as vendas ficam só neste POS e não vão ao servidor.")
        if (!registrado) throw ApiErro(422, "Configure e registre o servidor da loja (tela Configurar, no login).")
        sincronizando?.join()
        val r = comRegistro { sincronizador.enviar() }
        pendentes = r.pendentes
        localReal.semServidor = r.semServidor
        dialogo = Dialogo.Mensagem("Fila do servidor",
            "Enviados ao WinThor: ${r.enviados}\nAinda na fila: ${r.pendentes}" +
                (if (r.mensagens.isEmpty()) "" else "\n\n" + r.mensagens.joinToString("\n")))
    }

    // ---------- caixa ----------

    /** Compatível com telas antigas: sem API configurada. */
    val simuladoSemServidor get() = semServidorConfigurado

    fun entrar(matricula: String, senha: String) {
        if (!registrado) {
            dialogo = Dialogo.Mensagem(
                "Configurar o POS",
                "Leia o QR do caixa em http://IP:9000/setup (Configurar → Ler QR) antes de abrir o caixa com a matrícula do 2030.",
            )
            return
        }
        entrarCaixa(matricula, senha)
    }

    /** Login no SQLite da carga (mesmas regras do 2030); sincroniza com a API Delphi quando on-line. */
    private fun entrarCaixa(matricula: String, senha: String) {
        if (!localReal.disponivel) {
            dialogo = if (!registrado) Dialogo.Mensagem("Primeira carga",
                "Este POS ainda não tem os dados do WinThor. Toque em Configurar e leia o QR do /setup.")
            else Dialogo.Confirmar("Primeira carga",
                "Este POS ainda não tem os dados do WinThor (produtos, preços, operadores). Fazer a carga agora? Pode levar alguns minutos.",
                "Fazer a carga") { dialogo = null; carga(completa = true) }
            return
        }
        executar {
            if (demonstracao) sairDemonstracao()
            api.obj("POST", "/sessao/login", corpo("matricula" to matricula.toIntOrNull(), "senha" to senha))
            sessao = Sessao.de(api.obj("GET", "/sessao"))
            tela = Tela.MENU
            renovarToken()
            sincronizarEmSegundoPlano()
        }
    }

    /** Modo demonstração: SQLite de exemplo, sem servidor. Operador 1 / senha 1, supervisor 2 / senha 2. */
    fun entrarDemonstracao(matricula: String = "1", senha: String = "1") = executar {
        Demonstracao.preparar(localDemo.banco)
        api.local = localDemo
        offline = true
        demonstracao = true
        try {
            api.obj("POST", "/sessao/login", corpo("matricula" to matricula.toIntOrNull(), "senha" to senha))
        } catch (e: ApiErro) {
            sairDemonstracao()
            throw ApiErro(e.status, "${e.message}\n\nNo modo demonstração use o operador 1, senha 1 (ou o supervisor 2, senha 2).")
        }
        sessao = Sessao.de(api.obj("GET", "/sessao"))
        tela = Tela.MENU
        dialogo = Dialogo.Mensagem("Modo demonstração",
            "Produtos de exemplo, sem servidor. Venda, cartão, PIX, desconto, sangria, suprimento e venda assistida funcionam como no simulador. " +
                "A nota sai em contingência, SEM VALOR FISCAL.\n\n" +
                "Códigos para bipar: 7896005800012 (cimento), 7898921370013 (argamassa), 7896545510106 (lâmpada) ou toque em Buscar.\n\n" +
                "Senha do supervisor (desconto e cancelamento): matrícula 2, senha 2.")
    }

    private fun sairDemonstracao() {
        localDemo.encerrar()
        api.local = localReal
        demonstracao = false
        offline = !registrado || localReal.semServidor
    }

    /**
     * Carga de dados (F5 do POS): o servidor roda no WinThor os mesmos SELECTs do F5 e o POS grava no SQLite.
     * Normal: só o que mudou desde a última carga. Completa: recopia tudo.
     */
    fun carga(completa: Boolean = false) {
        if (demonstracao) { dialogo = Dialogo.Mensagem("Carga de dados", "No modo demonstração os produtos já vêm de exemplo. A carga de verdade precisa do servidor da loja (Configurar, no login)."); return }
        if (!registrado) { dialogo = Dialogo.Mensagem("Carga de dados", "Configure e registre o servidor da loja (tela Configurar, no login)."); return }
        viewModelScope.launch {
            carregando = true
            try {
                val r = comRegistro { Carga(app, servidor, bancoReal).executar(completa) { txt -> dialogo = Dialogo.Progresso("Carga de dados", txt) } }
                ultimaCarga = bancoReal.config("ultimaCarga") ?: ""
                localReal.semServidor = false
                val texto = r.linhas.entries.joinToString("\n") { "${it.key}: ${it.value}" } +
                    (if (r.avisos.isEmpty()) "" else "\n\n" + r.avisos.joinToString("\n"))
                dialogo = if (completa) Dialogo.Mensagem("Carga de dados concluída", texto)
                else Dialogo.Confirmar("Carga de dados concluída", "$texto\n\nSe faltar algum produto, faça a carga completa (recopia tudo do WinThor).",
                    "Carga completa") { dialogo = null; carga(completa = true) }
            } catch (e: ApiErro) {
                if (e.status == 0) localReal.semServidor = true
                dialogo = Dialogo.Mensagem("Carga de dados", e.message ?: e.toString())
            } catch (e: Exception) {
                dialogo = Dialogo.Mensagem("Carga de dados", e.message ?: e.toString())
            } finally {
                carregando = false
                offline = !registrado || localReal.semServidor
            }
        }
    }

    fun sair() = executar {
        api.post("/sessao/logout")
        if (demonstracao) sairDemonstracao()
        sessao = Sessao()
        tela = Tela.LOGIN
        sincronizarEmSegundoPlano()
    }

    fun novaVenda() = executar {
        venda = Venda.de(api.obj("POST", "/vendas"))
        cupom = null
        nota = Nota()
        tela = Tela.ITENS
        sincronizarEmSegundoPlano()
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
            pendentes = bancoReal.qtdePendentes()
            sincronizarEmSegundoPlano()
        }

    fun abrirFimDia() = executar {
        var envio = ""
        if (!demonstracao && registrado) {
            sincronizando?.join()
            val r = try { comRegistro { sincronizador.enviar() } } catch (e: Exception) { null }
            pendentes = r?.pendentes ?: bancoReal.qtdePendentes()
            localReal.semServidor = r?.semServidor ?: true
            envio = "\nEnviados ao WinThor agora: ${r?.enviados ?: 0}\nAinda na fila: $pendentes" +
                (r?.mensagens?.takeIf { it.isNotEmpty() }?.joinToString("\n", "\n") ?: "")
        }
        resumoDia = "Vendas nesta sessão: $vendasDia\nTotal: ${brl(totalDia)}$envio"
        tela = Tela.FIM_DIA
    }

    fun fecharCaixa() = executar {
        api.post("/sessao/logout")
        if (demonstracao) sairDemonstracao()
        sessao = Sessao()
        vendasDia = 0
        totalDia = 0.0
        tela = Tela.LOGIN
        sincronizarEmSegundoPlano()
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
        } else if (pos.simulado) {
            dialogo = Dialogo.CartaoSimulado(forma.nome, valor, parcelas)
        } else {
            cartaoPendente = null
            dialogo = Dialogo.Mensagem(
                "Cartão",
                "Pagamento com cartão Getnet exige o build getnet (lib PosDigital). Neste aparelho use dinheiro ou PIX (Payment Hub via API).",
            )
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
            Passo(if (offline) "Emitindo a NFC-e em contingência no POS" else "Emitindo a NFC-e na SEFAZ-PA", EstadoPasso.RODANDO),
            Passo("Colocando na fila do WinThor", EstadoPasso.RODANDO),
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
                passos[2] = passos[2].copy(estado = EstadoPasso.OK, detalhe = r.optString("mensagem"))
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
                pendentes = bancoReal.qtdePendentes()
                nota = nota.copy(passos = passos, concluida = true)
                sincronizarEmSegundoPlano()
            } catch (e: Exception) {
                // A venda não foi finalizada: volta para o pagamento com a mensagem da API.
                tela = Tela.PAGAR
                dialogo = Dialogo.Mensagem("Não foi possível finalizar", e.message ?: e.toString())
            } finally {
                carregando = false
                if (!demonstracao) offline = !registrado || localReal.semServidor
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

    companion object {
        private fun serialInicial(prefs: SharedPreferences, pos: Pos): String {
            val salvo = prefs.getString("serial", null)?.trim().orEmpty()
            if (salvo.isNotBlank() && !salvo.equals("SIMULADOR-01", ignoreCase = true)) return salvo.uppercase()
            return pos.serialAparelho().uppercase()
        }
    }
}
