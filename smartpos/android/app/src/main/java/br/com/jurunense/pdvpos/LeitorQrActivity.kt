package br.com.jurunense.pdvpos

import android.app.Activity
import android.content.Intent
import android.content.pm.ActivityInfo
import android.os.Bundle
import com.google.zxing.BarcodeFormat
import com.journeyapps.barcodescanner.BarcodeCallback
import com.journeyapps.barcodescanner.BarcodeResult
import com.journeyapps.barcodescanner.DecoratedBarcodeView
import com.journeyapps.barcodescanner.DefaultDecoderFactory

/**
 * Leitor de QR em retrato. Ignora leitura vazia e segue procurando: o ZXing marca QR_CODE
 * mesmo quando o desenho não traz texto.
 */
class LeitorQrActivity : Activity() {
    private lateinit var leitor: DecoratedBarcodeView
    private var entregue = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        leitor = DecoratedBarcodeView(this)
        leitor.setStatusText(intent.getStringExtra(EXTRA_PROMPT) ?: "Aponte para o QR do caixa")
        leitor.barcodeView.decoderFactory = DefaultDecoderFactory(listOf(BarcodeFormat.QR_CODE))
        leitor.barcodeView.cameraSettings.requestedCameraId = 0
        setContentView(leitor)
        leitor.decodeContinuous(object : BarcodeCallback {
            override fun barcodeResult(result: BarcodeResult) {
                val txt = result.text?.trim().orEmpty()
                if (entregue || txt.isEmpty()) return
                entregue = true
                leitor.pause()
                ResultadoLeituraQr.texto = txt
                setResult(RESULT_OK, Intent().putExtra(EXTRA_SCAN, txt))
                finish()
            }
        })
    }

    override fun onResume() {
        super.onResume()
        leitor.resume()
    }

    override fun onPause() {
        leitor.pause()
        super.onPause()
    }

    companion object {
        const val EXTRA_SCAN = "SCAN_RESULT"
        const val EXTRA_PROMPT = "PROMPT"
    }
}

/** Cópia do último QR lido, caso o Intent de retorno perca o extra no POS. */
object ResultadoLeituraQr {
    @Volatile var texto: String? = null

    fun consumir(): String? {
        val t = texto
        texto = null
        return t
    }
}
