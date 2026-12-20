package br.com.jurunense.pdvpos

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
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

class MainActivity : ComponentActivity() {

    private lateinit var fabricaVm: ViewModelProvider.Factory

    // Volta do app de pagamento da Getnet (deeplink) ou do getinfos.
    private val appGetnet = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { r ->
        vm().resultadoActivity(r.resultCode, r.data)
    }

    private val scannerQr = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { r ->
        val extra = r.data?.getStringExtra(LeitorQrActivity.EXTRA_SCAN)?.trim().orEmpty()
        val backup = ResultadoLeituraQr.consumir()?.trim().orEmpty()
        val texto = extra.ifBlank { backup }
        if (texto.isBlank() && r.resultCode != Activity.RESULT_OK) return@registerForActivityResult
        vm().resultadoScanQr(texto)
    }

    private val pedidoCamera = registerForActivityResult(ActivityResultContracts.RequestPermission()) { ok ->
        if (ok) abrirScanner()
        else vm().scanQrNegado()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Desenha atrás das barras do sistema (padrão no Android 15) e o AppPdv aplica os recuos.
        // Ícones claros na status bar, sobre a barra azul do app.
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.light(android.graphics.Color.WHITE, android.graphics.Color.BLACK),
        )
        fabricaVm = object : ViewModelProvider.Factory {
            @Suppress("UNCHECKED_CAST")
            override fun <T : ViewModel> create(modelClass: Class<T>): T =
                PdvViewModel(criarPos(applicationContext), getSharedPreferences("pdv", Context.MODE_PRIVATE), applicationContext) as T
        }
        setContent {
            val vm: PdvViewModel = viewModel(factory = fabricaVm)
            LaunchedEffect(vm.intentPendente) {
                vm.intentPendente?.let { intent ->
                    vm.intentAberto()
                    try {
                        if (intent.resolveActivity(packageManager) == null) {
                            throw ActivityNotFoundException()
                        }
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

    private fun vm(): PdvViewModel = ViewModelProvider(this, fabricaVm)[PdvViewModel::class.java]

    private fun abrirScanner() {
        ResultadoLeituraQr.texto = null
        scannerQr.launch(
            Intent(this, LeitorQrActivity::class.java)
                .putExtra(LeitorQrActivity.EXTRA_PROMPT, "Aponte para o QR do caixa (página /setup)"),
        )
    }
}
