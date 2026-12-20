package br.com.jurunense.pdvpos.pos

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import com.getnet.posdigital.PosDigital
import com.getnet.posdigital.camera.ICameraCallback
import com.getnet.posdigital.printer.AlignMode
import com.getnet.posdigital.printer.IPrinterCallback
import com.getnet.posdigital.printer.IPrinterService
import com.getnet.posdigital.printer.PrinterStatus
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/** Flavor "getnet": smart POS Getnet de verdade. Precisa da posdigital-*.aar em app/libs. */
fun criarPos(context: Context): Pos = PosGetnet(context.applicationContext)

class PosGetnet(private val context: Context) : Pos {
    override val nome = "Getnet"
    override val simulado = false

    private val mutex = Mutex()
    private val main = Handler(Looper.getMainLooper())
    private var tentativasBind = 0
    private val sunmi = ImpressoraSunmi(context)

    override fun preparar() {
        main.post { conectarSemEspera() }
        sunmi.preparar()
    }

    override fun intentPagamento(forma: FormaCartao, valor: Double, parcelas: Int, pedido: String): Intent =
        GetnetDeeplink.pagamento(forma, valor, parcelas, pedido)

    override fun intentInfo(): Intent = GetnetDeeplink.info()

    override fun serialAparelho(): String = "GETNET-PENDENTE"

    private fun iniciado(): Boolean = try {
        PosDigital.getInstance().isInitiated
    } catch (_: Throwable) {
        false
    }

    /** PosDigital.register só no thread principal (documentação do SDK). */
    private fun conectarSemEspera() {
        if (iniciado()) return
        tentativasBind = 0
        registrar()
    }

    private fun registrar(aoLigar: (() -> Unit)? = null, aoFalhar: ((Exception) -> Unit)? = null) {
        tentativasBind++
        PosDigital.register(context, object : PosDigital.BindCallback {
            override fun onConnected() {
                tentativasBind = 0
                aoLigar?.invoke()
            }

            override fun onError(e: Exception) {
                try {
                    if (iniciado()) PosDigital.unregister(context)
                } catch (_: Throwable) {
                }
                if (tentativasBind < 3) {
                    registrar(aoLigar, aoFalhar)
                } else {
                    aoFalhar?.invoke(e)
                }
            }

            override fun onDisconnected() {}
        })
    }

    private suspend fun conectar() {
        if (iniciado()) return
        mutex.withLock {
            if (iniciado()) return
            withTimeout(12_000) {
                withContext(Dispatchers.Main) {
                    suspendCancellableCoroutine { cont ->
                        tentativasBind = 0
                        registrar(
                            aoLigar = { if (cont.isActive) cont.resume(Unit) },
                            aoFalhar = { e ->
                                if (cont.isActive) {
                                    cont.resumeWithException(
                                        IllegalStateException(
                                            "Serviço PosDigital da Getnet indisponível: ${e.message ?: "falha no bind"}",
                                        ),
                                    )
                                }
                            },
                        )
                    }
                }
            }
        }
    }

    override suspend fun imprimir(cupom: Bitmap) {
        try {
            conectar()
        } catch (e: Exception) {
            if (sunmi.disponivel()) {
                sunmi.imprimir(cupom)
                return
            }
            throw e
        }
        withContext(Dispatchers.Main) {
            suspendCancellableCoroutine { cont ->
                try {
                    val impressora = PosDigital.getInstance().printer
                    val bmp = ajustarLargura(cupom)
                    impressora.init()
                    impressora.setGray(5)
                    impressora.addImageBitmap(AlignMode.CENTER, bmp)
                    val callback = object : IPrinterCallback.Stub() {
                        override fun onSuccess() {
                            if (cont.isActive) cont.resume(Unit)
                        }

                        override fun onError(status: Int) {
                            if (cont.isActive) cont.resumeWithException(IllegalStateException(mensagemImpressora(status)))
                        }
                    }
                    dispararImpressao(impressora, callback)
                } catch (e: Exception) {
                    if (cont.isActive) {
                        cont.resumeWithException(IllegalStateException(e.message ?: "Erro na impressora Getnet"))
                    }
                }
            }
        }
    }

    /**
     * AAR 1.2.3 só tem print(); o SDK atual do portal também tem printAndRemovePaper()
     * (avança o papel para o corte). Usa o que existir no aparelho.
     */
    private fun dispararImpressao(impressora: IPrinterService, callback: IPrinterCallback) {
        val corte = impressora.javaClass.methods.firstOrNull {
            it.name == "printAndRemovePaper" && it.parameterTypes.size == 1
        }
        if (corte != null) {
            corte.invoke(impressora, callback)
        } else {
            impressora.print(callback)
        }
    }

    override suspend fun lerCodigo(): String? {
        conectar()
        return withContext(Dispatchers.Main) {
            suspendCancellableCoroutine { cont ->
                PosDigital.getInstance().camera.readBack(30, object : ICameraCallback.Stub() {
                    override fun onSuccess(codigo: String) {
                        if (cont.isActive) cont.resume(codigo)
                    }

                    override fun onTimeout() {
                        if (cont.isActive) cont.resume(null)
                    }

                    override fun onCancel() {
                        if (cont.isActive) cont.resume(null)
                    }

                    override fun onError(erro: String) {
                        if (cont.isActive) cont.resumeWithException(IllegalStateException(erro))
                    }
                })
            }
        }
    }

    companion object {
        /** Getnet alinha bitmap com no máximo 378 px de largura. */
        const val LARGURA_MAX = 378

        fun ajustarLargura(bmp: Bitmap): Bitmap {
            if (bmp.width <= LARGURA_MAX) return bmp
            val altura = (bmp.height * (LARGURA_MAX.toFloat() / bmp.width)).toInt().coerceAtLeast(1)
            return Bitmap.createScaledBitmap(bmp, LARGURA_MAX, altura, true)
        }

        fun mensagemImpressora(status: Int): String = when (status) {
            PrinterStatus.ERROR_NOT_INIT -> "Impressora não iniciada"
            PrinterStatus.ERROR_OVERHEAT -> "Impressora superaquecida"
            PrinterStatus.ERROR_BUFOVERFLOW -> "Fila de impressão muito grande"
            PrinterStatus.ERROR_PARAM -> "Parâmetros incorretos na impressora"
            PrinterStatus.ERROR_LIFTHEAD -> "Tampa da impressora aberta"
            PrinterStatus.ERROR_LOWTEMP -> "Temperatura baixa demais para impressão"
            PrinterStatus.ERROR_LOWVOL -> "Bateria baixa para imprimir"
            PrinterStatus.ERROR_MOTORERR -> "Motor da impressora com problemas"
            PrinterStatus.ERROR_NO_PAPER, PrinterStatus.ERROR_PAPERENDING -> "Impressora sem papel"
            PrinterStatus.ERROR_PAPERJAM -> "Papel enroscado na impressora"
            else -> "Erro na impressora ($status)"
        }
    }
}
