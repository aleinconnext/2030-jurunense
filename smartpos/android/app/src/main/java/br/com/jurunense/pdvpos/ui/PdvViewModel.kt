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
import br.com.jurunense.pdvpos.api.CanalHub
import br.com.jurunense.pdvpos.api.ConfigQr
import br.com.jurunense.pdvpos.api.RoteadorPdv
import br.com.jurunense.pdvpos.local.BancoLocal
import br.com.jurunense.pdvpos.local.Carga
import br.com.jurunense.pdvpos.offline.ApiLocal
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

    private val banco = BancoLocal(app)
    /** Cliente do servidor da loja; o token vem do registro do aparelho (tela Configurar). */
    private val servidor = ApiPdv(prefs.getString("api", BuildConfig.API_PADRAO) ?: BuildConfig.API_PADRAO)
        .also { it.token = prefs.getString("token", "") ?: "" }
    private val canalHub = CanalHub(servidor)
    private val local = ApiLocal(app, banco) { servidor.takeIf { registrado } }
    private val sincronizador = Sincronizador(servidor, banco)
    val api = RoteadorPdv(local)

    /** O aparelho tem servidor configurado e registrado ([Terminais] do PDV2030Api.ini). */
    private val registrado get() = prefs.getString("api", null) != null && servidor.token.isNotEmpty()

    /** Sem resposta do servidor da loja (ou sem servidor): o POS continua vendendo, com NFC-e em contingência. */
    var offline by mutableStateOf(false); private set
    /** Eventos (vendas, sangrias, suprimentos, abertura e fechamento) esperando o servidor. */
    var pendentes by mutableStateOf(banco.qtdePendentes()); private set
    var ultimaCarga by mutableStateOf(banco.config("ultimaCarga") ?: ""); private set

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
    /** A Activity deve abrir a câmera para o código de barras do produto. */
    var pedindoScanProduto by mutableStateOf(false); private set
    private var pedindoSerial = false
    private var cartaoPendente: Triple<FormaCartao, Double, Int>? = null
    private var sincronizando: Job? = null
    private var pixJob: Job? = null
    private var ultimoQrBruto = ""
    private var finalizando = false

    init {
        pos.preparar()
        if (prefs.getString("serial", null).isNullOrBlank() || prefs.getString("serial", null) == "SIMULADOR-01") {
            prefs.edit().putString("serial", serial).apply()
        }
        pos.intentInfo()?.let { pedindoSerial = true; intentPendente = it }
        offline = !registrado
        if (registrado) canalHub.ligar()
    }

    override fun onCleared() {
        canalHub.desligar()
        super.onCleared()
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
                offline = !registrado || local.semServidor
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
                    dialogo = Dialogo.ColarQr(
                        texto = textoClipboard().ifBlank { ultimoQrBruto },
                        aviso = "A câmera não leu o QR. Aponte de novo ou cole o texto do /setup.",
                    )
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
                offline = !registrado || local.semServidor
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
        if (url.isBlank()) throw ApiErro(422, "Informe o endereço do servidor da loja ou leia o QR do /setup.")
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
        local.semServidor = false
        offline = false
        tela = Tela.LOGIN
        val caixaTxt = qr?.let { "caixa ${it.numCx} · série ${it.numCxFiscal} · filial ${it.codFilial}" }
            ?: "terminal $serial"
        dialogo = Dialogo.Mensagem(
            "POS configurado",
            "Vinculado ao $caixaTxt.\nServidor ${servidor.baseUrl}\n\n" +
                (if (local.disponivel) "Entre com a matrícula do 2030. Use Carga de dados no menu se precisar atualizar cadastros."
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
        canalHub.ligar()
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
    fun resultadoActivity(resultCode: Int, data: Intent?) {
        if (pedindoSerial) {
            pedindoSerial = false
            GetnetDeeplink.serial(resultCode, data).takeIf { it.isNotBlank() }?.let {
                serial = it.uppercase()
                prefs.edit().putString("serial", serial).apply()
            }
            return
        }
        val (forma, _, parcelas) = cartaoPendente ?: return
        cartaoPendente = null
        registrarCartao(forma, GetnetDeeplink.resultado(resultCode, data, parcelas))
    }

    // ---------- fila de eventos ----------

    /** Manda a fila ao servidor sem travar a tela. Chamado depois de cada venda e movimento e ao abrir o menu. */
    private fun sincronizarEmSegundoPlano() {
        if (!registrado || sincronizando?.isActive == true) return
        if (banco.qtdePendentes() == 0) { pendentes = 0; return }
        sincronizando = viewModelScope.launch {
            try {
                val r = comRegistro { sincronizador.enviar() }
                pendentes = r.pendentes
                local.semServidor = r.semServidor
            } catch (_: Exception) {
                pendentes = banco.qtdePendentes()
            } finally {
                offline = !registrado || local.semServidor
            }
        }
    }

    /** Fila do servidor: manda agora e mostra o resultado. */
    fun enviarPendentes() = executar {
        if (!registrado) throw ApiErro(422, "Configure e registre o servidor da loja (tela Configurar, no login).")
        sincronizando?.join()
        val r = comRegistro { sincronizador.enviar() }
        pendentes = r.pendentes
        local.semServidor = r.semServidor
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
        if (!local.disponivel) {
            dialogo = if (!registrado) Dialogo.Mensagem("Primeira carga",
                "Este POS ainda não tem os dados do WinThor. Toque em Configurar e leia o QR do /setup.")
            else Dialogo.Confirmar("Primeira carga",
                "Este POS ainda não tem os dados do WinThor (produtos, preços, operadores). Fazer a carga agora? Pode levar alguns minutos.",
                "Fazer a carga") { dialogo = null; carga() }
            return
        }
        executar {
            api.obj("POST", "/sessao/login", corpo("matricula" to matricula.toIntOrNull(), "senha" to senha))
            sessao = Sessao.de(api.obj("GET", "/sessao"))
            tela = Tela.MENU
            renovarToken()
            sincronizarEmSegundoPlano()
        }
    }

    /**
     * Carga de dados (F5 do POS): o servidor roda no WinThor os mesmos SELECTs do F5 e o POS grava no SQLite.
     * Sem flags: igual ao F5 (carga do dia se DATAHORAULTIMACARGA < hoje, senão só o que o PCCAIXA já marcou).
     * Com flags: o operador escolheu os grupos. Completa: recopia tudo.
     */
    fun carga(completa: Boolean = false, flags: List<String> = emptyList()) {
        if (!registrado) { dialogo = Dialogo.Mensagem("Carga de dados", "Configure e registre o servidor da loja (tela Configurar, no login)."); return }
        viewModelScope.launch {
            carregando = true
            try {
                val r = comRegistro {
                    Carga(app, servidor, banco).executar(completa, flags) { txt ->
                        dialogo = Dialogo.Progresso("Carga de dados", txt)
                    }
                }
                ultimaCarga = banco.config("ultimaCarga") ?: ""
                local.semServidor = false
                if (!completa && flags.isEmpty() && !r.pendente) {
                    dialogo = Dialogo.Confirmar(
                        "Carga de dados",
                        "Não há carga pendente no WinThor. Deseja escolher o que atualizar?",
                        "Escolher") { dialogo = Dialogo.EscolherCarga }
                    return@launch
                }
                val texto = (if (r.linhas.isEmpty()) "Nenhuma tabela pendente."
                    else r.linhas.entries.joinToString("\n") { "${it.key}: ${it.value}" }) +
                    (if (r.avisos.isEmpty()) "" else "\n\n" + r.avisos.joinToString("\n"))
                dialogo = Dialogo.Confirmar("Carga de dados concluída",
                    "$texto\n\nPara atualizar só alguns cadastros, escolha os grupos.",
                    "Escolher grupos") { dialogo = Dialogo.EscolherCarga }
            } catch (e: ApiErro) {
                if (e.status == 0) local.semServidor = true
                dialogo = Dialogo.Mensagem("Carga de dados", e.message ?: e.toString())
            } catch (e: Exception) {
                dialogo = Dialogo.Mensagem("Carga de dados", e.message ?: e.toString())
            } finally {
                carregando = false
                offline = !registrado || local.semServidor
            }
        }
    }

    fun cargaDosGrupos(completa: Boolean, flags: List<String>) {
        dialogo = null
        carga(completa, flags)
    }

    fun sair() = executar {
        api.post("/sessao/logout")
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
            pendentes = banco.qtdePendentes()
            sincronizarEmSegundoPlano()
        }

    fun abrirFimDia() = executar {
        var envio = ""
        if (registrado) {
            sincronizando?.join()
            val r = try { comRegistro { sincronizador.enviar() } } catch (e: Exception) { null }
            pendentes = r?.pendentes ?: banco.qtdePendentes()
            local.semServidor = r?.semServidor ?: true
            envio = "\nEnviados ao WinThor agora: ${r?.enviados ?: 0}\nAinda na fila: $pendentes" +
                (r?.mensagens?.takeIf { it.isNotEmpty() }?.joinToString("\n", "\n") ?: "")
        }
        resumoDia = "Vendas nesta sessão: $vendasDia\nTotal: ${brl(totalDia)}$envio"
        tela = Tela.FIM_DIA
    }

    fun fecharCaixa() = executar {
        api.post("/sessao/logout")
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

    /**
     * Lê o produto pela câmera. No Getnet tenta a PosDigital; se não houver código,
     * a Activity abre a câmera traseira (ZXing) para código de barras e QR.
     */
    fun lerCamera() = executar {
        val cod = runCatching { pos.lerCodigo() }.getOrNull()?.trim().orEmpty()
        if (cod.isNotBlank()) {
            venda = Venda.de(api.obj("POST", "/vendas/atual/itens", corpo("codigo" to cod, "qtde" to 1)))
        } else {
            pedindoScanProduto = true
        }
    }

    fun scanProdutoSolicitado() {
        pedindoScanProduto = false
    }

    fun resultadoScanProduto(texto: String?) {
        val cod = texto?.trim().orEmpty()
        if (cod.isBlank()) {
            dialogo = Dialogo.Mensagem("Câmera", "A câmera não leu o código. Aponte de novo ou digite o código de barras.")
            return
        }
        adicionar(cod)
    }

    fun scanProdutoNegado() {
        dialogo = Dialogo.Mensagem("Câmera", "Sem a permissão da câmera o POS não lê o código de barras. Autorize a câmera e toque em Câmera de novo.")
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
        emitirSePago()
    }

    fun pagarCartao(forma: FormaCartao, parcelas: Int = 1) {
        dialogo = null
        val valor = venda.falta
        cartaoPendente = Triple(forma, valor, parcelas)
        val intent = pos.intentPagamento(forma, valor, parcelas, "PDV${sessao.numCx}")
        if (intent != null) {
            intentPendente = intent
        } else {
            cartaoPendente = null
            val cob = sessao.carteiras.firstOrNull {
                it.codCob.equals(forma.api, true) || it.nome.equals(forma.api, true) ||
                    it.descricao.contains(forma.nome, ignoreCase = true)
            }
            if (cob != null && sessao.pixHabilitado) pagarCarteira(cob.codCob)
            else dialogo = Dialogo.Mensagem(
                "Cartão",
                "Pagamento com cartão Getnet exige o APK getnet no POS. Neste aparelho use dinheiro ou PIX (Payment Hub via API).",
            )
        }
    }

    private fun registrarCartao(forma: FormaCartao, r: ResultadoCartao) {
        if (!r.aprovado) {
            dialogo = Dialogo.Mensagem("Cartão", r.mensagem)
            return
        }
        executar {
            val tef = JSONObject().put("nsu", r.nsu.take(15)).put("autorizacao", r.autorizacao.take(15))
                .put("bandeira", r.bandeira)
                .put("codigoBandeira", GetnetDeeplink.codigoBandeira(r.bandeira))
                .put("final", r.finalCartao).put("parcelas", r.parcelas).put("rede", "GETNET")
                .put("tipo", GetnetDeeplink.tipoOperacaoWinThor(r.tipo, forma))
                .put("callerId", r.callerId).put("nsuHost", r.nsuHost.take(15))
                .put("serialPos", serial.take(20))
            venda = Venda.de(api.obj("POST", "/vendas/atual/pagamentos",
                corpo("forma" to forma.api, "valor" to venda.falta, "tef" to tef)))
            emitirSePago()
        }
    }

    fun pagarPix() = pagarCarteira("")

    fun pagarCarteira(codCob: String) = executar {
        val r = if (codCob.isBlank()) api.obj("POST", "/vendas/atual/pix")
        else api.obj("POST", "/vendas/atual/hub", corpo("codcob" to codCob))
        val qr = r.optString("qrcodePngBase64").takeIf { it.isNotBlank() }?.let {
            val b = Base64.decode(it.substringAfter("base64,"), Base64.DEFAULT)
            BitmapFactory.decodeByteArray(b, 0, b.size)
        }
        val titulo = r.optString("descricao").ifBlank { "PIX" }
        dialogo = Dialogo.Pix(r.optDouble("valor"), qr, "Aguardando confirmação do Payment Hub…", titulo)
        val transacao = local.transacaoPix()
        val forma = local.formaPix()
        canalHub.acompanhar(transacao, forma)
        pixJob?.cancel()
        pixJob = viewModelScope.launch {
            while (dialogo is Dialogo.Pix) {
                try {
                    canalHub.acompanhar(transacao, forma)
                    val aviso = canalHub.esperar(transacao, if (canalHub.ligado) 15000 else 2500)
                    val st = if (aviso != null) local.aplicarStatusHub(aviso)
                    else api.obj("GET", "/vendas/atual/pix")
                    venda = Venda.de(st.optJSONObject("venda") ?: JSONObject())
                    when (st.optString("status")) {
                        "aprovado" -> {
                            canalHub.pararAcompanhar()
                            dialogo = null
                            emitirSePago()
                            return@launch
                        }
                        "cancelado", "erro" -> {
                            canalHub.pararAcompanhar()
                            dialogo = Dialogo.Mensagem(titulo, "$titulo não concluído. ${st.optString("mensagem")}")
                            return@launch
                        }
                    }
                } catch (_: Exception) {
                    delay(1500)
                }
            }
        }
    }

    fun fecharPix() {
        pixJob?.cancel()
        canalHub.pararAcompanhar()
        dialogo = null
    }

    // ---------- finalizar e imprimir ----------

    /** Pagamento fechou o saldo: emite a NFC-e e imprime o cupom na bobina do POS. */
    private fun emitirSePago() {
        if (venda.falta <= 0.0 && venda.itens.isNotEmpty()) finalizar()
    }

    fun finalizar() {
        if (finalizando) return
        finalizando = true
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
                pendentes = banco.qtdePendentes()
                nota = nota.copy(passos = passos, concluida = true)
                sincronizarEmSegundoPlano()
            } catch (e: Exception) {
                // A venda não foi finalizada: volta para o pagamento com a mensagem da API.
                tela = Tela.PAGAR
                dialogo = Dialogo.Mensagem("Não foi possível finalizar", e.message ?: e.toString())
            } finally {
                finalizando = false
                carregando = false
                offline = !registrado || local.semServidor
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
