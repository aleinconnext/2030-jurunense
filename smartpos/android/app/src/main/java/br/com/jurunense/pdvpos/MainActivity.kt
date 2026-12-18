package br.com.jurunense.pdvpos

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.LaunchedEffect
import androidx.core.content.ContextCompat
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewmodel.compose.viewModel
import br.com.jurunense.pdvpos.pos.criarPos
import br.com.jurunense.pdvpos.ui.AppPdv
import br.com.jurunense.pdvpos.ui.Dialogo
import br.com.jurunense.pdvpos.ui.PdvViewModel
import br.com.jurunense.pdvpos.ui.TemaPdv
import com.journeyapps.barcodescanner.ScanContract
import com.journeyapps.barcodescanner.ScanOptions

class MainActivity : ComponentActivity() {

    private var vmAtual: PdvViewModel? = null

    // Volta do app de pagamento da Getnet (deeplink) ou do getinfos.
    private val appGetnet = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { r ->
        vmAtual?.resultadoActivity(r.data)
    }

    private val scannerQr = registerForActivityResult(ScanContract()) { result ->
        vmAtual?.resultadoScanQr(result.contents)
    }

    private val pedidoCamera = registerForActivityResult(ActivityResultContracts.RequestPermission()) { ok ->
        if (ok) abrirScanner()
        else vmAtual?.scanQrNegado()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Desenha atrás das barras do sistema (padrão no Android 15) e o AppPdv aplica os recuos.
        // Ícones claros na status bar, sobre a barra azul do app.
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.light(android.graphics.Color.WHITE, android.graphics.Color.BLACK),
        )
        val fabrica = object : ViewModelProvider.Factory {
            @Suppress("UNCHECKED_CAST")
            override fun <T : ViewModel> create(modelClass: Class<T>): T =
                PdvViewModel(criarPos(applicationContext), getSharedPreferences("pdv", Context.MODE_PRIVATE), applicationContext) as T
        }
        setContent {
            val vm: PdvViewModel = viewModel(factory = fabrica)
            vmAtual = vm
            LaunchedEffect(vm.intentPendente) {
                vm.intentPendente?.let { intent ->
                    vm.intentAberto()
                    try {
                        appGetnet.launch(intent)
                    } catch (e: ActivityNotFoundException) {
                        vm.intentFalhou()
                        vm.dialogo = Dialogo.Mensagem("Getnet", "App de pagamento da Getnet não encontrado neste aparelho.")
                    }
                }
            }
            LaunchedEffect(vm.pedindoScanQr) {
                if (!vm.pedindoScanQr) return@LaunchedEffect
                vm.scanQrSolicitado()
                if (ContextCompat.checkSelfPermission(this@MainActivity, Manifest.permission.CAMERA) ==
                    PackageManager.PERMISSION_GRANTED
                ) {
                    abrirScanner()
                } else {
                    pedidoCamera.launch(Manifest.permission.CAMERA)
                }
            }
            TemaPdv { AppPdv(vm) }
        }
    }

    private fun abrirScanner() {
        val opcoes = ScanOptions().apply {
            setDesiredBarcodeFormats(ScanOptions.QR_CODE)
            setPrompt("Aponte para o QR do caixa (página /setup)")
            setBeepEnabled(true)
            setBarcodeImageEnabled(false)
            setOrientationLocked(false)
            setCameraId(0)
            setCaptureActivity(com.journeyapps.barcodescanner.CaptureActivity::class.java)
        }
        scannerQr.launch(opcoes)
    }
}
