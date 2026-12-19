package br.com.jurunense.pdvpos.pos

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import com.getnet.posdigital.PosDigital
import com.getnet.posdigital.camera.ICameraCallback
import com.getnet.posdigital.printer.AlignMode
import com.getnet.posdigital.printer.IPrinterCallback
import com.getnet.posdigital.printer.PrinterStatus
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/** Flavor "getnet": smart POS Getnet de verdade. Precisa da libposdigital-*.aar em app/libs. */
fun criarPos(context: Context): Pos = PosGetnet(context.applicationContext)

class PosGetnet(private val context: Context) : Pos {
    override val nome = "Getnet"
    override val simulado = false

    override fun intentPagamento(forma: FormaCartao, valor: Double, parcelas: Int, pedido: String): Intent =
        GetnetDeeplink.pagamento(forma, valor, parcelas, pedido)

    override fun intentInfo(): Intent = GetnetDeeplink.info()

    override fun serialAparelho(): String = "GETNET-PENDENTE"

    /** Liga o serviço PosDigital uma vez. */
    private suspend fun conectar() {
        if (PosDigital.getInstance().isInitiated) return
        suspendCancellableCoroutine { cont ->
            PosDigital.register(context, object : PosDigital.BindCallback {
                override fun onConnected() {
                    if (cont.isActive) cont.resume(Unit)
                }

                override fun onError(e: Exception) {
                    if (cont.isActive) cont.resumeWithException(IllegalStateException("PosDigital: ${e.message}"))
                }

                override fun onDisconnected() {}
            })
        }
    }

    override suspend fun imprimir(cupom: Bitmap) {
        conectar()
        withContext(Dispatchers.IO) {
            suspendCancellableCoroutine { cont ->
                val impressora = PosDigital.getInstance().printer
                impressora.init()
                impressora.addImageBitmap(AlignMode.CENTER, cupom)
                impressora.printAndRemovePaper(object : IPrinterCallback.Stub() {
                    override fun onSuccess() {
                        if (cont.isActive) cont.resume(Unit)
                    }

                    override fun onError(status: Int) {
                        val msg = when (status) {
                            PrinterStatus.ERROR_NO_PAPER, PrinterStatus.ERROR_PAPERENDING -> "Impressora sem papel"
                            PrinterStatus.ERROR_OVERHEAT -> "Impressora superaquecida"
                            PrinterStatus.ERROR_LOWVOL -> "Bateria baixa para imprimir"
                            PrinterStatus.ERROR_PAPERJAM -> "Papel enroscado na impressora"
                            PrinterStatus.ERROR_LIFTHEAD -> "Tampa da impressora aberta"
                            else -> "Erro na impressora ($status)"
                        }
                        if (cont.isActive) cont.resumeWithException(IllegalStateException(msg))
                    }
                })
            }
        }
    }

    override suspend fun lerCodigo(): String? {
        conectar()
        return withContext(Dispatchers.IO) {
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
}
