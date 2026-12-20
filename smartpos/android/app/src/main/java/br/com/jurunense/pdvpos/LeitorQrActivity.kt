package br.com.jurunense.pdvpos

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.os.Bundle
import com.google.zxing.BarcodeFormat
import com.journeyapps.barcodescanner.BarcodeCallback
import com.journeyapps.barcodescanner.BarcodeResult
import com.journeyapps.barcodescanner.DecoratedBarcodeView
import com.journeyapps.barcodescanner.DefaultDecoderFactory

/**
 * Leitor pela câmera traseira, em retrato. QR do caixa ou código de barras do produto.
 * Ignora leitura vazia e segue procurando.
 */
class LeitorQrActivity : Activity() {
    private lateinit var leitor: DecoratedBarcodeView
    private var entregue = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        if (android.os.Build.VERSION.SDK_INT >= 23 &&
            checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED
        ) {
            setResult(RESULT_CANCELED)
            finish()
            return
        }
        val produto = intent.getStringExtra(EXTRA_MODO) == MODO_PRODUTO
        leitor = DecoratedBarcodeView(this)
        leitor.setStatusText(
            intent.getStringExtra(EXTRA_PROMPT)
                ?: if (produto) "Aponte para o código de barras" else "Aponte para o QR do caixa",
        )
        leitor.barcodeView.decoderFactory = DefaultDecoderFactory(if (produto) FORMATOS_PRODUTO else listOf(BarcodeFormat.QR_CODE))
        leitor.barcodeView.cameraSettings.requestedCameraId = idCameraTraseira(this)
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
        if (::leitor.isInitialized) leitor.resume()
    }

    override fun onPause() {
        if (::leitor.isInitialized) leitor.pause()
        super.onPause()
    }

    companion object {
        const val EXTRA_SCAN = "SCAN_RESULT"
        const val EXTRA_PROMPT = "PROMPT"
        const val EXTRA_MODO = "MODO"
        const val MODO_QR = "qr"
        const val MODO_PRODUTO = "produto"

        val FORMATOS_PRODUTO = listOf(
            BarcodeFormat.EAN_13,
            BarcodeFormat.EAN_8,
            BarcodeFormat.UPC_A,
            BarcodeFormat.UPC_E,
            BarcodeFormat.CODE_128,
            BarcodeFormat.CODE_39,
            BarcodeFormat.CODE_93,
            BarcodeFormat.ITF,
            BarcodeFormat.CODABAR,
            BarcodeFormat.QR_CODE,
            BarcodeFormat.DATA_MATRIX,
        )

        /** Câmera de trás. Se o aparelho não informar, usa a primeira. */
        fun idCameraTraseira(ctx: Context): Int {
            val cameras = ctx.getSystemService(Context.CAMERA_SERVICE) as CameraManager
            for (id in cameras.cameraIdList) {
                val lado = cameras.getCameraCharacteristics(id).get(CameraCharacteristics.LENS_FACING)
                if (lado == CameraCharacteristics.LENS_FACING_BACK) return id.toIntOrNull() ?: 0
            }
            return 0
        }
    }
}

/** Cópia do último código lido, caso o Intent de retorno perca o extra no POS. */
object ResultadoLeituraQr {
    @Volatile var texto: String? = null

    fun consumir(): String? {
        val t = texto
        texto = null
        return t
    }
}
