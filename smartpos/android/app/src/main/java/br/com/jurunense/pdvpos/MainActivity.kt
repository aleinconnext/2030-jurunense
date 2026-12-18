package br.com.jurunense.pdvpos

import android.content.ActivityNotFoundException
import android.content.Context
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.LaunchedEffect
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewmodel.compose.viewModel
import br.com.jurunense.pdvpos.pos.criarPos
import br.com.jurunense.pdvpos.ui.AppPdv
import br.com.jurunense.pdvpos.ui.Dialogo
import br.com.jurunense.pdvpos.ui.PdvViewModel
import br.com.jurunense.pdvpos.ui.TemaPdv

class MainActivity : ComponentActivity() {

    private var vmAtual: PdvViewModel? = null

    // Volta do app de pagamento da Getnet (deeplink) ou do getinfos.
    private val appGetnet = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { r ->
        vmAtual?.resultadoActivity(r.data)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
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
            TemaPdv { AppPdv(vm) }
        }
    }
}
