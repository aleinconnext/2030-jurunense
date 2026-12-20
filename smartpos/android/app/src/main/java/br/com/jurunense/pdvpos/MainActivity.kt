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

    private var scanProduto = false
    private var pedindoPermissao = false

    private val scannerQr = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { r ->
        val extra = r.data?.getStringExtra(LeitorQrActivity.EXTRA_SCAN)?.trim().orEmpty()
        val backup = ResultadoLeituraQr.consumir()?.trim().orEmpty()
        val texto = extra.ifBlank { backup }
        val produto = scanProduto
        scanProduto = false
        if (texto.isBlank() && r.resultCode != Activity.RESULT_OK) return@registerForActivityResult
        if (produto && texto.isBlank()) return@registerForActivityResult
        if (produto) vm().resultadoScanProduto(texto) else vm().resultadoScanQr(texto)
    }

    private val pedidoPermissoes = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        pedindoPermissao = false
        val esperandoCamera = scanProduto || vm().pedindoScanQr
        if (!esperandoCamera) return@registerForActivityResult
        if (cameraLiberada()) abrirScanner(scanProduto)
        else if (scanProduto) {
            scanProduto = false
            vm().scanProdutoNegado()
        } else vm().scanQrNegado()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pedirPermissoes()
        // Desenha atrás das barras do sistema (padrão no Android 15) e o AppPdv aplica os recuos.
        // Ícones claros na status bar, sobre a barra azul do app.
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.parseColor("#131D52")),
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
                pedirCamera(produto = false)
            }
            LaunchedEffect(vm.pedindoScanProduto) {
                if (!vm.pedindoScanProduto) return@LaunchedEffect
                vm.scanProdutoSolicitado()
                pedirCamera(produto = true)
            }
            TemaPdv { AppPdv(vm) }
        }
    }

    private fun vm(): PdvViewModel = ViewModelProvider(this, fabricaVm)[PdvViewModel::class.java]

    override fun onStart() {
        super.onStart()
        pedirPermissoes()
    }

    /** Pede de novo, a cada abertura, toda permissão perigosa que o app declara e ainda não tem. */
    private fun pedirPermissoes() {
        if (pedindoPermissao) return
        val faltando = permissoesPendentes()
        if (faltando.isEmpty()) return
        pedindoPermissao = true
        pedidoPermissoes.launch(faltando)
    }

    private fun pedirCamera(produto: Boolean) {
        scanProduto = produto
        if (cameraLiberada()) abrirScanner(produto)
        else pedirPermissoes()
    }

    private fun cameraLiberada(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED

    private fun permissoesPendentes(): Array<String> {
        val pedidas = packageManager.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS).requestedPermissions
            ?: return emptyArray()
        return pedidas.filter { permissao ->
            val info = runCatching { packageManager.getPermissionInfo(permissao, 0) }.getOrNull() ?: return@filter false
            val perigosa = nivelProtecao(info) == android.content.pm.PermissionInfo.PROTECTION_DANGEROUS
            perigosa && ContextCompat.checkSelfPermission(this, permissao) != PackageManager.PERMISSION_GRANTED
        }.toTypedArray()
    }

    private fun nivelProtecao(info: android.content.pm.PermissionInfo): Int =
        if (android.os.Build.VERSION.SDK_INT >= 28) info.protection
        else @Suppress("DEPRECATION") (info.protectionLevel and android.content.pm.PermissionInfo.PROTECTION_MASK_BASE)

    private fun abrirScanner(produto: Boolean) {
        ResultadoLeituraQr.texto = null
        scannerQr.launch(
            Intent(this, LeitorQrActivity::class.java)
                .putExtra(LeitorQrActivity.EXTRA_MODO, if (produto) LeitorQrActivity.MODO_PRODUTO else LeitorQrActivity.MODO_QR)
                .putExtra(
                    LeitorQrActivity.EXTRA_PROMPT,
                    if (produto) "Aponte a câmera para o código de barras" else "Aponte para o QR do caixa (página /setup)",
                ),
        )
    }
}
