package br.com.jurunense.pdvpos.pos

import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.os.RemoteException
import com.sunmi.peripheral.printer.InnerPrinterCallback
import com.sunmi.peripheral.printer.InnerPrinterManager
import com.sunmi.peripheral.printer.InnerResultCallback
import com.sunmi.peripheral.printer.SunmiPrinterService
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Impressora interna do Sunmi (P3H e outros) pelo serviço woyou.aidlservice.jiuiv5.
 * Papel de 58 mm: largura máxima 384 px. O cupom da NFC-e já sai em 378 px.
 */
class ImpressoraSunmi(private val context: Context) {
    @Volatile private var servico: SunmiPrinterService? = null

    fun disponivel(): Boolean = try {
        context.packageManager.getPackageInfo(PACOTE, 0)
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }

    fun preparar() {
        if (!disponivel() || servico != null) return
        ligar()
    }

    suspend fun imprimir(cupom: Bitmap) {
        if (!disponivel()) {
            throw IllegalStateException("Este aparelho não tem a impressora Sunmi.")
        }
        val printer = conectar()
        val estado = try {
            printer.updatePrinterState()
        } catch (_: RemoteException) {
            1
        }
        mensagemEstado(estado)?.let { throw IllegalStateException(it) }
        withTimeout(30_000) {
            withContext(Dispatchers.Main) {
                for (faixa in faixas(cupom)) {
                    imprimirFaixa(printer, faixa)
                }
                printer.lineWrap(4, null)
            }
        }
    }

    private fun ligar() {
        InnerPrinterManager.getInstance().bindService(context, object : InnerPrinterCallback() {
            override fun onConnected(service: SunmiPrinterService) {
                servico = service
            }

            override fun onDisconnected() {
                servico = null
            }
        })
    }

    private suspend fun conectar(): SunmiPrinterService {
        servico?.let { return it }
        return withTimeout(8_000) {
            withContext(Dispatchers.Main) {
                suspendCancellableCoroutine { cont ->
                    InnerPrinterManager.getInstance().bindService(context, object : InnerPrinterCallback() {
                        override fun onConnected(service: SunmiPrinterService) {
                            servico = service
                            if (cont.isActive) cont.resume(service)
                        }

                        override fun onDisconnected() {
                            servico = null
                        }
                    })
                }
            }
        }
    }

    private suspend fun imprimirFaixa(printer: SunmiPrinterService, faixa: Bitmap) {
        suspendCancellableCoroutine { cont ->
            try {
                printer.printBitmap(faixa, object : InnerResultCallback() {
                    override fun onRunResult(isSuccess: Boolean) {
                        if (!cont.isActive) return
                        if (isSuccess) cont.resume(Unit)
                        else cont.resumeWithException(IllegalStateException("A impressora Sunmi recusou o cupom."))
                    }

                    override fun onReturnString(result: String?) {}

                    override fun onRaiseException(code: Int, msg: String?) {
                        if (cont.isActive) {
                            cont.resumeWithException(IllegalStateException(msg ?: "Erro na impressora Sunmi ($code)"))
                        }
                    }

                    override fun onPrintResult(code: Int, msg: String?) {
                        if (!cont.isActive) return
                        if (code == 0) cont.resume(Unit)
                        else cont.resumeWithException(IllegalStateException(msg ?: "Erro na impressora Sunmi ($code)"))
                    }
                })
            } catch (e: Exception) {
                if (cont.isActive) {
                    cont.resumeWithException(IllegalStateException(e.message ?: "Erro na impressora Sunmi"))
                }
            }
        }
    }

    companion object {
        const val PACOTE = "woyou.aidlservice.jiuiv5"
        private const val LARGURA_MAX = 384
        private const val PIXELS_MAX = 1_500_000

        fun mensagemEstado(estado: Int): String? = when (estado) {
            1, 2 -> null
            3 -> "Impressora Sunmi sem comunicação."
            4 -> "Impressora Sunmi sem papel."
            5 -> "Impressora Sunmi superaquecida."
            6 -> "Tampa da impressora Sunmi aberta."
            7 -> "Cortador da impressora Sunmi com falha."
            505 -> "Impressora Sunmi não encontrada."
            else -> null
        }

        /** Fatia o cupom se passar do limite de pixels da Sunmi; a largura cabe em 384. */
        fun faixas(bmp: Bitmap): List<Bitmap> {
            val origem = if (bmp.width <= LARGURA_MAX) bmp
            else {
                val altura = (bmp.height * (LARGURA_MAX.toFloat() / bmp.width)).toInt().coerceAtLeast(1)
                Bitmap.createScaledBitmap(bmp, LARGURA_MAX, altura, true)
            }
            if (origem.width * origem.height <= PIXELS_MAX) return listOf(origem)
            val alturaFaixa = (PIXELS_MAX / origem.width).coerceAtLeast(1)
            val saida = mutableListOf<Bitmap>()
            var y = 0
            while (y < origem.height) {
                val h = minOf(alturaFaixa, origem.height - y)
                saida += Bitmap.createBitmap(origem, 0, y, origem.width, h)
                y += h
            }
            return saida
        }
    }
}
