package br.com.jurunense.pdvpos.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Checkbox
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import br.com.jurunense.pdvpos.R
import br.com.jurunense.pdvpos.pos.FormaCartao
import kotlin.math.ceil

// ====================================================================================================
// Estrutura: barra azul com logo, operador e trilha; conteúdo; rodapé com os botões da etapa.
// ====================================================================================================

@Composable
fun AppPdv(vm: PdvViewModel) {
    // Edge-to-edge (Android 15): a barra azul passa por baixo da status bar, e o conteúdo e o rodapé
    // ficam acima da barra de navegação e do teclado.
    Box(Modifier.fillMaxSize().background(Juru.Fundo)) {
        Column(Modifier.fillMaxSize().background(Color.White).windowInsetsPadding(WindowInsets.navigationBars.union(WindowInsets.ime))
            .windowInsetsPadding(WindowInsets.displayCutout.only(WindowInsetsSides.Horizontal)).background(Juru.Fundo)) {
            BarraTopo(vm)
            when (vm.tela) {
                Tela.LOGIN -> TelaLogin(vm)
                Tela.CONFIG -> TelaConfig(vm)
                Tela.MENU -> TelaMenu(vm)
                Tela.ITENS -> TelaItens(vm)
                Tela.CLIENTE -> TelaCliente(vm)
                Tela.PAGAR -> TelaPagar(vm)
                Tela.NOTA -> TelaNota(vm)
                Tela.VENDA_ASSISTIDA -> TelaVendaAssistida(vm)
                Tela.MOVIMENTO -> TelaMovimento(vm)
                Tela.FIM_DIA -> TelaFimDia(vm)
            }
        }
        if (vm.carregando && vm.tela != Tela.NOTA && vm.dialogo !is Dialogo.Progresso) {
            Box(Modifier.fillMaxSize().background(Color(0x55131D52)), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = Color.White)
            }
        }
        vm.cupom?.let { Bobina(it, vm) }
        Dialogos(vm)
    }
}

@Composable
private fun BarraTopo(vm: PdvViewModel) {
    Column(Modifier.fillMaxWidth().background(Juru.Azul).statusBarsPadding().padding(horizontal = 14.dp, vertical = 10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Image(painterResource(R.drawable.logo_jurunense), "Jurunense", Modifier.height(24.dp))
            if (vm.offline) {
                Spacer(Modifier.width(8.dp))
                Text("SEM SERVIDOR", color = Color.White, fontSize = 10.sp, fontWeight = FontWeight.Bold,
                    modifier = Modifier.background(Juru.Vermelho, RoundedCornerShape(6.dp)).padding(horizontal = 6.dp, vertical = 2.dp))
            }
            Spacer(Modifier.weight(1f))
            val s = vm.sessao
            Text(
                if (s.numCx > 0) "${s.operador}\nCaixa ${s.numCx} · Filial ${s.filial}" else if (vm.semServidorConfigurado) "Não vinculado" else "",
                color = Color(0xFFDFE3F5), fontSize = 12.sp, textAlign = TextAlign.End, lineHeight = 15.sp,
            )
        }
        val passo = vm.tela.passo
        if (passo >= 0 && vm.tela != Tela.LOGIN) {
            Row(Modifier.padding(top = 12.dp), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                TRILHA.forEachIndexed { i, nome ->
                    val cor = when {
                        i < passo -> Color.White
                        i == passo -> Juru.Vermelho
                        else -> Color(0x40FFFFFF)
                    }
                    Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                        Box(Modifier.fillMaxWidth().height(6.dp).background(cor, RoundedCornerShape(3.dp)))
                        Text(nome, color = if (i <= passo) Color.White else Color(0xAAFFFFFF), fontSize = 11.sp,
                            fontWeight = FontWeight.SemiBold, modifier = Modifier.padding(top = 4.dp))
                    }
                }
            }
        }
    }
}

@Composable
private fun ColumnScope.Corpo(conteudo: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(14.dp), content = conteudo)
}

@Composable
private fun Rodape(conteudo: @Composable RowScope.() -> Unit) {
    Row(Modifier.fillMaxWidth().background(Color.White).padding(12.dp), horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.CenterVertically, content = conteudo)
}

@Composable
private fun RowScope.Botao(texto: String, principal: Boolean = true, habilitado: Boolean = true, peso: Float = 1f, acao: () -> Unit) {
    Button(
        onClick = acao, enabled = habilitado,
        modifier = Modifier.weight(peso).heightIn(min = 52.dp),
        shape = RoundedCornerShape(14.dp),
        colors = if (principal) ButtonDefaults.buttonColors(containerColor = Juru.Vermelho)
        else ButtonDefaults.buttonColors(containerColor = Juru.Suave, contentColor = Juru.Navy),
    ) { Text(texto, fontWeight = FontWeight.Bold, fontSize = 16.sp) }
}

@Composable
private fun Cartao(modifier: Modifier = Modifier, conteudo: @Composable ColumnScope.() -> Unit) {
    Column(modifier.fillMaxWidth().padding(bottom = 12.dp).background(Color.White, RoundedCornerShape(14.dp)).padding(14.dp), content = conteudo)
}

@Composable
private fun Linha(esq: String, dir: String, forte: Boolean = false) {
    Row(Modifier.fillMaxWidth().padding(vertical = 5.dp)) {
        Text(esq, Modifier.weight(1f), fontSize = 14.sp, color = Juru.Navy)
        Text(dir, fontSize = if (forte) 22.sp else 14.sp, fontWeight = if (forte) FontWeight.ExtraBold else FontWeight.Normal, color = Juru.Navy)
    }
}

@Composable
private fun Campo(valor: String, mudou: (String) -> Unit, rotulo: String, numerico: Boolean = false, senha: Boolean = false, aoConfirmar: () -> Unit = {}) {
    OutlinedTextField(
        value = valor, onValueChange = mudou, label = { Text(rotulo) }, singleLine = true,
        modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
        visualTransformation = if (senha) PasswordVisualTransformation() else androidx.compose.ui.text.input.VisualTransformation.None,
        keyboardOptions = KeyboardOptions(
            capitalization = if (senha) KeyboardCapitalization.Characters else KeyboardCapitalization.None,
            autoCorrectEnabled = !senha,
            // Senha do 2030 (edSENHA) aceita letras e números; só a matrícula é numérica.
            keyboardType = when { senha -> KeyboardType.Password; numerico -> KeyboardType.Decimal; else -> KeyboardType.Text },
            imeAction = ImeAction.Done,
        ),
        keyboardActions = KeyboardActions(onDone = { aoConfirmar() }),
    )
}

private fun lerValor(t: String): Double = t.replace(".", "").replace(',', '.').toDoubleOrNull() ?: 0.0

// ====================================================================================================
// Telas
// ====================================================================================================

@Composable
private fun ColumnScope.TelaLogin(vm: PdvViewModel) {
    var mat by remember { mutableStateOf("") }
    var senha by remember { mutableStateOf("") }
    Corpo {
        Spacer(Modifier.height(12.dp))
        Image(
            painter = painterResource(R.drawable.ic_jota),
            contentDescription = "Jurunense",
            contentScale = ContentScale.Fit,
            modifier = Modifier
                .fillMaxWidth()
                .height(96.dp)
                .padding(bottom = 8.dp),
        )
        Text("Abrir o caixa", fontSize = 26.sp, fontWeight = FontWeight.ExtraBold, color = Juru.Navy,
            modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center)
        Text("Use a mesma matrícula e senha do 2030.", color = Juru.Texto2, fontSize = 14.sp,
            modifier = Modifier.fillMaxWidth().padding(bottom = 12.dp), textAlign = TextAlign.Center)
        Campo(mat, { mat = it.filter(Char::isDigit) }, "Matrícula", numerico = true)
        Campo(senha, { senha = it.uppercase() }, "Senha", senha = true) { vm.entrar(mat, senha) }
        Spacer(Modifier.height(12.dp))
        if (vm.semServidorConfigurado) {
            Cartao {
                Text("POS ainda não vinculado", fontWeight = FontWeight.Bold, color = Juru.Navy)
                Text("Toque em Configurar, leia o QR do caixa em http://IP:9000/setup e registre na API da loja. Depois entre com a matrícula e senha do 2030.",
                    color = Juru.Texto2, fontSize = 13.sp)
            }
        }
        Text("Terminal ${vm.serial} · servidor ${if (vm.semServidorConfigurado) "não configurado" else vm.urlApi}", color = Juru.Texto2, fontSize = 12.sp,
            modifier = Modifier.fillMaxWidth().clickable { vm.irPara(Tela.CONFIG) }.padding(8.dp), textAlign = TextAlign.Center)
        if (vm.ultimaCarga.isNotBlank() || vm.pendentes > 0) {
            Text("Última carga ${vm.ultimaCarga.ifBlank { "—" }} · ${vm.pendentes} evento(s) na fila do servidor", color = Juru.Texto2,
                fontSize = 12.sp, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center)
        }
    }
    Rodape {
        Botao("Configurar", principal = false, peso = 0.6f) { vm.irPara(Tela.CONFIG) }
        Botao("Entrar", habilitado = mat.isNotBlank()) { vm.entrar(mat, senha) }
    }
}

@Composable
private fun ColumnScope.TelaConfig(vm: PdvViewModel) {
    var url by remember { mutableStateOf(if (vm.semServidorConfigurado) "" else vm.urlApi) }
    var serial by remember { mutableStateOf(vm.serial) }
    var chave by remember { mutableStateOf(vm.chaveRegistro) }
    Corpo {
        Text("Configurações", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Juru.Navy)
        Text("No PC da loja: http://IP:9000/setup → liberar caixa → mostrar QR. Aqui: Ler QR (registra na API Delphi na hora).",
            color = Juru.Texto2, fontSize = 13.sp)
        Spacer(Modifier.height(8.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Botao("Ler QR") { vm.lerQrConfig() }
        }
        Spacer(Modifier.height(6.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Botao("Colar texto do QR", principal = false) { vm.pedirColarQr() }
        }
        Spacer(Modifier.height(16.dp))
        Text("Ajuste manual (se precisar)", fontWeight = FontWeight.SemiBold, color = Juru.Navy)
        Text("Serial deste aparelho já vem do hardware. Emulador: a LAN do QR vira 10.0.2.2 na conexão.",
            color = Juru.Texto2, fontSize = 13.sp)
        Campo(url, { url = it }, "Servidor (ex.: http://10.1.119.21:9000)")
        Campo(serial, { serial = it }, "Número de série do terminal")
        Campo(chave, { chave = it }, "Chave de registro (se o servidor pedir)")
        Text("Após o registro, use matrícula/senha do 2030, faça a carga e opere pela API (venda, PIX, sangria, VA).",
            color = Juru.Texto2, fontSize = 13.sp)
    }
    Rodape {
        Botao("Voltar", principal = false) { vm.irPara(Tela.LOGIN) }
        Botao("Salvar") { vm.salvarConfig(url, serial, chave) }
    }
}

@Composable
private fun ColumnScope.TelaMenu(vm: PdvViewModel) {
    Corpo {
        if (vm.offline) {
            Cartao {
                Text("Sem resposta do servidor", fontWeight = FontWeight.Bold)
                Text("O caixa vende com os dados da última carga, com NFC-e em contingência. ${vm.pendentes} evento(s) esperando o servidor.",
                    color = Juru.Texto2, fontSize = 13.sp)
            }
        }
        Bloco("Nova venda", "Balcão e autosserviço · NFC-e", destaque = true) { vm.novaVenda() }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Bloco("Venda assistida", "Pedidos TV7 do WinThor", Modifier.weight(1f)) { vm.abrirVendaAssistida() }
            Bloco("Reimprimir nota", "Última NFC-e", Modifier.weight(1f)) { vm.segundaVia() }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Bloco("Sangria", "Retirada do caixa", Modifier.weight(1f)) { vm.abrirMovimento("Sangria") }
            Bloco("Suprimento", "Entrada de troco", Modifier.weight(1f)) { vm.abrirMovimento("Suprimento") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Bloco("Fila do servidor", "${vm.pendentes} para o WinThor", Modifier.weight(1f)) { vm.enviarPendentes() }
            Bloco("Fim do dia", "${vm.vendasDia} venda(s) · ${brl(vm.totalDia)}", Modifier.weight(1f)) { vm.abrirFimDia() }
        }
        Bloco("Carga de dados", "F5 · ${vm.ultimaCarga.ifBlank { "nunca feita" }}") { vm.carga() }
    }
    Rodape { Botao("Sair", principal = false) { vm.sair() } }
}

@Composable
private fun Bloco(titulo: String, sub: String, modifier: Modifier = Modifier.fillMaxWidth(), destaque: Boolean = false, acao: () -> Unit) {
    Column(
        modifier.padding(bottom = 10.dp).heightIn(min = if (destaque) 110.dp else 84.dp)
            .background(if (destaque) Juru.Navy else Color.White, RoundedCornerShape(14.dp))
            .clickable(onClick = acao).padding(14.dp),
        verticalArrangement = Arrangement.SpaceBetween,
    ) {
        Text(titulo, fontWeight = FontWeight.Bold, fontSize = if (destaque) 22.sp else 15.sp, color = if (destaque) Color.White else Juru.Navy)
        Text(sub, fontSize = 12.sp, color = if (destaque) Color(0xFFCFD5FF) else Juru.Texto2)
    }
}

@Composable
private fun ColumnScope.TelaItens(vm: PdvViewModel) {
    var codigo by remember { mutableStateOf("") }
    Column(Modifier.padding(horizontal = 14.dp, vertical = 10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(Modifier.weight(1f)) {
                Campo(codigo, { codigo = it }, "Código de barras") { vm.adicionar(codigo); codigo = "" }
            }
            Button(onClick = { vm.adicionar(codigo); codigo = "" }, shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Juru.Navy), modifier = Modifier.height(56.dp)) { Text("Bipar") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextButton(onClick = { vm.lerCamera() }) { Text("Câmera") }
            TextButton(onClick = { if (codigo.isNotBlank()) vm.buscar(codigo) }) { Text("Buscar pelo nome") }
        }
    }
    LazyColumn(Modifier.weight(1f).fillMaxWidth().padding(horizontal = 14.dp)) {
        if (vm.venda.itens.isEmpty()) item { Text("Nenhum item. Bipe o primeiro produto.", color = Juru.Texto2) }
        items(vm.venda.itens, key = { it.seq }) { item ->
            Row(Modifier.fillMaxWidth().background(Color.White).padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(item.descricao, fontWeight = FontWeight.Bold, fontSize = 14.sp, color = Juru.Navy, lineHeight = 17.sp)
                    Text("${brl(item.preco)} / ${item.unidade}", fontSize = 12.sp, color = Juru.Texto2)
                }
                Qtde("−") { vm.mudarQtde(item, item.qtde - 1) }
                Text(if (item.qtde % 1.0 == 0.0) item.qtde.toInt().toString() else item.qtde.toString(),
                    Modifier.width(30.dp), textAlign = TextAlign.Center, fontWeight = FontWeight.Bold)
                Qtde("+") { vm.mudarQtde(item, item.qtde + 1) }
                Text(brl(item.total), Modifier.width(88.dp), textAlign = TextAlign.End, fontWeight = FontWeight.Bold, fontSize = 14.sp)
            }
            Spacer(Modifier.height(1.dp))
        }
    }
    Rodape {
        Botao("Cancelar", principal = false, peso = 0.6f) { vm.cancelarVenda() }
        Botao(if (vm.venda.itens.isEmpty()) "Avançar" else "Avançar · ${brl(vm.venda.subtotal)}", habilitado = vm.venda.itens.isNotEmpty()) {
            vm.irPara(Tela.CLIENTE)
        }
    }
}

@Composable
private fun Qtde(sinal: String, acao: () -> Unit) {
    Box(Modifier.size(34.dp).background(Juru.Suave, RoundedCornerShape(10.dp)).clickable(onClick = acao), contentAlignment = Alignment.Center) {
        Text(sinal, fontWeight = FontWeight.ExtraBold, color = Juru.Navy)
    }
}

@Composable
private fun ColumnScope.TelaCliente(vm: PdvViewModel) {
    var informar by remember { mutableStateOf(vm.venda.cpf != null) }
    var cpf by remember { mutableStateOf(vm.venda.cpf ?: "") }
    Corpo {
        Text("CPF na nota?", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Juru.Navy)
        Row(Modifier.padding(vertical = 10.dp).background(Juru.Suave, RoundedCornerShape(12.dp)).padding(4.dp)) {
            Opcao("Consumidor final", !informar, Modifier.weight(1f)) { informar = false }
            Opcao("Informar CPF", informar, Modifier.weight(1f)) { informar = true }
        }
        if (informar) Campo(cpf, { cpf = it.filter(Char::isDigit).take(14) }, "CPF ou CNPJ", numerico = true)
        Cartao(Modifier.padding(top = 12.dp)) { Linha("${vm.venda.itens.size} itens", brl(vm.venda.subtotal), forte = true) }
    }
    Rodape {
        Botao("Voltar", principal = false, peso = 0.6f) { vm.irPara(Tela.ITENS) }
        Botao("Ir para o pagamento") { vm.confirmarCliente(if (informar) cpf else null) }
    }
}

@Composable
private fun Opcao(texto: String, marcado: Boolean, modifier: Modifier, acao: () -> Unit) {
    Box(modifier.background(if (marcado) Color.White else Color.Transparent, RoundedCornerShape(9.dp)).clickable(onClick = acao).padding(12.dp),
        contentAlignment = Alignment.Center) { Text(texto, fontWeight = FontWeight.SemiBold, color = Juru.Navy) }
}

@Composable
private fun ColumnScope.TelaPagar(vm: PdvViewModel) {
    val v = vm.venda
    Corpo {
        Cartao {
            Linha("Subtotal", brl(v.subtotal))
            if (v.desconto > 0) Linha("Desconto (autorizado)", "− " + brl(v.desconto))
            v.pagamentos.forEach { Linha(it.descricao, brl(it.valor)) }
            Linha(if (v.falta > 0) "Falta pagar" else "Pago", brl(if (v.falta > 0) v.falta else v.total), forte = true)
            if (v.troco > 0) Linha("Troco", brl(v.troco), forte = true)
        }
        if (v.falta > 0) {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Forma("Crédito", "à vista ou parcelado", Modifier.weight(1f)) { vm.dialogo = Dialogo.Parcelas(v.falta) }
                Forma("Débito", "cartão Getnet", Modifier.weight(1f)) { vm.pagarCartao(FormaCartao.DEBITO) }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Forma("PIX", if (vm.sessao.pixHabilitado) "QR pelo Payment Hub" else "Hub desligado na 535", Modifier.weight(1f)) { vm.pagarPix() }
                Forma("Dinheiro", "com troco", Modifier.weight(1f)) { vm.dialogo = Dialogo.Dinheiro(v.falta) }
            }
            vm.sessao.carteiras.filter { !it.codCob.equals("PIX", true) && !it.nome.equals("pix", true) }
                .chunked(2).forEach { par ->
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        par.forEach { c ->
                            Forma(c.descricao.ifBlank { c.nome }, "QR pelo Payment Hub", Modifier.weight(1f)) { vm.pagarCarteira(c.codCob) }
                        }
                        if (par.size == 1) Spacer(Modifier.weight(1f))
                    }
                }
            if (v.pagamentos.isEmpty()) {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Botao("Desconto", principal = false) { vm.dialogo = Dialogo.Desconto(v.subtotal) }
                    Botao("Voltar", principal = false) { vm.irPara(Tela.CLIENTE) }
                }
            }
        } else {
            Text("Pagamento confirmado. Emitindo a NFC-e e imprimindo o cupom.", color = Juru.Texto2)
        }
    }
    Rodape { Botao("Emitir NFC-e", habilitado = v.falta <= 0.0 && v.itens.isNotEmpty()) { vm.finalizar() } }
}

@Composable
private fun Forma(titulo: String, sub: String, modifier: Modifier, acao: () -> Unit) {
    Column(modifier.padding(bottom = 10.dp).heightIn(min = 68.dp).background(Color.White, RoundedCornerShape(14.dp))
        .clickable(onClick = acao).padding(12.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
        Text(titulo, fontWeight = FontWeight.Bold, color = Juru.Navy)
        Text(sub, fontSize = 12.sp, color = Juru.Texto2, textAlign = TextAlign.Center)
    }
}

@Composable
private fun ColumnScope.TelaNota(vm: PdvViewModel) {
    val n = vm.nota
    Corpo {
        if (n.concluida) {
            Column(Modifier.fillMaxWidth().padding(vertical = 8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.size(64.dp).background(Juru.Verde, CircleShape), contentAlignment = Alignment.Center) {
                    Text("✓", color = Color.White, fontSize = 30.sp, fontWeight = FontWeight.ExtraBold)
                }
                Text("Venda concluída", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Juru.Navy, modifier = Modifier.padding(top = 8.dp))
                Text("NFC-e ${n.numNota}" + if (n.contingencia) " · em contingência" else "", color = Juru.Texto2, fontSize = 13.sp)
            }
        } else {
            Text("Finalizando a venda", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Juru.Navy)
        }
        Cartao {
            n.passos.forEach { p ->
                Row(Modifier.padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    val (cor, sinal) = when (p.estado) {
                        EstadoPasso.OK -> Juru.Verde to "✓"
                        EstadoPasso.AVISO -> Juru.Ambar to "!"
                        EstadoPasso.ERRO -> Juru.Vermelho to "×"
                        EstadoPasso.RODANDO -> Juru.Azul to "…"
                        EstadoPasso.ESPERA -> Juru.Suave to ""
                    }
                    Box(Modifier.size(26.dp).background(cor, CircleShape), contentAlignment = Alignment.Center) { Text(sinal, color = Color.White, fontSize = 13.sp) }
                    Column(Modifier.padding(start = 10.dp)) {
                        Text(p.titulo, fontWeight = FontWeight.SemiBold, color = Juru.Navy)
                        if (p.detalhe.isNotBlank()) Text(p.detalhe, fontSize = 12.sp, color = Juru.Texto2)
                    }
                }
            }
        }
        if (n.concluida && n.chave.isNotBlank()) {
            Cartao {
                Text("Chave de acesso", fontSize = 12.sp, color = Juru.Texto2)
                Text(n.chave.chunked(4).joinToString(" "), fontFamily = FontFamily.Monospace, fontSize = 12.sp)
            }
        }
    }
    Rodape {
        if (n.concluida) {
            Botao("2ª via", principal = false, peso = 0.6f) { vm.segundaVia() }
            Botao("Nova venda") { vm.novaVenda() }
        } else Botao("Aguarde…", habilitado = false) {}
    }
}

@Composable
private fun ColumnScope.TelaVendaAssistida(vm: PdvViewModel) {
    val d = vm.detalheVA
    Corpo {
        Text("Venda assistida", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Juru.Navy)
        if (d == null) {
            Text("Pedidos liberados para o caixa:", color = Juru.Texto2, modifier = Modifier.padding(bottom = 8.dp))
            if (vm.pedidosVA.isEmpty()) Text("Nenhum pedido pendente.", color = Juru.Texto2)
            vm.pedidosVA.forEach { p ->
                Bloco("Pedido ${p.numped}", "${p.cliente} · ${brl(p.valor)}") { vm.abrirPedido(p) }
            }
        } else {
            Cartao {
                Text("Pedido ${d.pedido.numped}", fontWeight = FontWeight.Bold)
                Text("${d.pedido.cliente} · ${d.pedido.vendedor}", fontSize = 13.sp, color = Juru.Texto2)
                d.itens.forEach { (desc, qt, pr) -> Linha("${qt.toInt()} × $desc", brl(qt * pr)) }
                d.formas.forEach { Linha("Forma de pagamento", it) }
                Linha("Total", brl(d.pedido.valor), forte = true)
            }
            if (d.faturado) Cartao {
                Text("Pedido faturado (TV8)", fontWeight = FontWeight.Bold, color = Juru.Verde)
                Text("${d.mensagem}\nA NF-e sai pela rotina 1452 do WinThor.", fontSize = 13.sp, color = Juru.Texto2)
            }
        }
    }
    Rodape {
        if (d == null) Botao("Voltar", principal = false) { vm.irPara(Tela.MENU) }
        else if (!d.faturado) {
            Botao("Voltar", principal = false, peso = 0.6f) { vm.voltarPedidos() }
            Botao("Faturar pedido") { vm.faturarPedido() }
        } else Botao("Concluir") { vm.irPara(Tela.MENU) }
    }
}

@Composable
private fun ColumnScope.TelaMovimento(vm: PdvViewModel) {
    var valor by remember { mutableStateOf("") }
    var obs by remember { mutableStateOf("") }
    Corpo {
        Text(vm.movimento, fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Juru.Navy)
        Campo(valor, { valor = it }, "Valor", numerico = true)
        Campo(obs, { obs = it }, "Observação")
        Text("Pode pedir a senha do supervisor, como no 2030 (J e O).", color = Juru.Texto2, fontSize = 13.sp)
    }
    Rodape {
        Botao("Voltar", principal = false, peso = 0.6f) { vm.irPara(Tela.MENU) }
        Botao("Confirmar", habilitado = lerValor(valor) > 0) { vm.confirmarMovimento(lerValor(valor), obs) }
    }
}

@Composable
private fun ColumnScope.TelaFimDia(vm: PdvViewModel) {
    Corpo {
        Text("Fim do dia", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Juru.Navy)
        Cartao { Text(vm.resumoDia, color = Juru.Navy) }
    }
    Rodape {
        Botao("Voltar", principal = false, peso = 0.6f) { vm.irPara(Tela.MENU) }
        Botao("Fechar o caixa") { vm.fecharCaixa() }
    }
}

// ====================================================================================================
// Bobina (prévia do cupom impresso) e diálogos
// ====================================================================================================

@Composable
private fun Bobina(cupom: android.graphics.Bitmap, vm: PdvViewModel) {
    Box(Modifier.fillMaxSize().background(Color(0xCC131D52)).clickable { vm.fecharCupom() }.windowInsetsPadding(WindowInsets.safeDrawing),
        contentAlignment = Alignment.TopCenter) {
        Column(Modifier.padding(top = 24.dp).verticalScroll(rememberScrollState()), horizontalAlignment = Alignment.CenterHorizontally) {
            Image(cupom.asImageBitmap(), "Cupom impresso", Modifier.width(300.dp).background(Color.White))
            Text(if (vm.posSimulado) "Este aparelho não tem impressora térmica. A prévia abaixo é só conferência. Toque para fechar."
                else "Cupom enviado à impressora. Toque para fechar.",
                color = Color.White, fontSize = 13.sp, modifier = Modifier.padding(12.dp))
        }
    }
}

@Composable
private fun Dialogos(vm: PdvViewModel) {
    when (val d = vm.dialogo) {
        null -> {}
        is Dialogo.Mensagem -> AlertDialog(
            onDismissRequest = { vm.dialogo = null },
            title = { Text(d.titulo) },
            text = { Column(Modifier.heightIn(max = 420.dp).verticalScroll(rememberScrollState())) { Text(d.texto) } },
            confirmButton = { TextButton(onClick = { vm.dialogo = null }) { Text("Entendi") } },
        )
        is Dialogo.Confirmar -> AlertDialog(
            onDismissRequest = { vm.dialogo = null },
            title = { Text(d.titulo) }, text = { Text(d.texto) },
            confirmButton = { TextButton(onClick = { vm.dialogo = null; d.acao() }) { Text(d.botao) } },
            dismissButton = { TextButton(onClick = { vm.dialogo = null }) { Text("Agora não") } },
        )
        Dialogo.EscolherCarga -> EscolherCarga(vm)
        is Dialogo.Progresso -> AlertDialog(
            onDismissRequest = {},
            title = { Text(d.titulo) },
            text = {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    CircularProgressIndicator(Modifier.size(22.dp), color = Juru.Azul, strokeWidth = 3.dp)
                    Spacer(Modifier.width(12.dp))
                    Text(d.texto)
                }
            },
            confirmButton = {},
        )
        is Dialogo.Supervisor -> {
            var mat by remember { mutableStateOf("") }
            var senha by remember { mutableStateOf("") }
            Folha("Senha do supervisor", d.pedido.motivo) {
                Campo(mat, { mat = it.filter(Char::isDigit) }, "Matrícula", numerico = true)
                Campo(senha, { senha = it.uppercase() }, "Senha", senha = true)
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Botao("Cancelar", principal = false) { vm.dialogo = null }
                    Botao("Autorizar", habilitado = mat.isNotBlank()) {
                        d.pedido.continuar(org.json.JSONObject().put("matricula", mat.toInt()).put("senha", senha))
                    }
                }
            }
        }
        is Dialogo.Dinheiro -> {
            val sugestoes = listOf(d.falta, ceil(d.falta / 10) * 10, ceil(d.falta / 50) * 50, ceil(d.falta / 100) * 100).distinct()
            var valor by remember { mutableStateOf(String.format("%.2f", sugestoes.last()).replace('.', ',')) }
            Folha("Dinheiro", "Falta ${brl(d.falta)}") {
                Campo(valor, { valor = it }, "Valor recebido", numerico = true)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.padding(vertical = 6.dp)) {
                    sugestoes.forEach { s ->
                        Box(Modifier.background(Juru.Suave, RoundedCornerShape(50)).clickable { valor = String.format("%.2f", s).replace('.', ',') }
                            .padding(horizontal = 10.dp, vertical = 8.dp)) { Text(brl(s), fontSize = 12.sp, fontWeight = FontWeight.SemiBold) }
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Botao("Cancelar", principal = false) { vm.dialogo = null }
                    Botao("Confirmar", habilitado = lerValor(valor) > 0) { vm.pagarDinheiro(lerValor(valor)) }
                }
            }
        }
        is Dialogo.Parcelas -> Folha("Crédito · ${brl(d.falta)}", "Parcelas") {
            listOf(1, 2, 3, 4, 6, 10).chunked(2).forEach { par ->
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    par.forEach { n ->
                        Forma(if (n == 1) "À vista" else "${n}x", brl(d.falta / n), Modifier.weight(1f)) { vm.pagarCartao(FormaCartao.CREDITO, n) }
                    }
                }
            }
            Row { Botao("Cancelar", principal = false) { vm.dialogo = null } }
        }
        is Dialogo.Desconto -> {
            var valor by remember { mutableStateOf("") }
            Folha("Desconto", "Subtotal ${brl(d.subtotal)}") {
                Campo(valor, { valor = it }, "Valor do desconto", numerico = true)
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Botao("Cancelar", principal = false) { vm.dialogo = null }
                    Botao("Aplicar", habilitado = lerValor(valor) > 0) { vm.aplicarDesconto(lerValor(valor)) }
                }
            }
        }
        is Dialogo.Pix -> Folha("${d.titulo} · ${brl(d.valor)}", "Peça ao cliente para ler o QR Code.") {
            d.qr?.let { Image(it.asImageBitmap(), "QR Code ${d.titulo}", Modifier.size(220.dp).align(Alignment.CenterHorizontally)) }
            Text(d.status, color = Juru.Texto2, modifier = Modifier.fillMaxWidth().padding(8.dp), textAlign = TextAlign.Center)
            Row { Botao("Fechar", principal = false) { vm.fecharPix() } }
        }
        is Dialogo.ColarQr -> {
            var texto by remember(d.texto) { mutableStateOf(d.texto) }
            Folha(
                "QR de configuração",
                d.aviso.ifBlank { "Texto do /setup. Com o campo preenchido, toque em Registrar para vincular à API." },
            ) {
                if (d.aviso.isNotBlank()) {
                    Text(d.aviso, color = Juru.Vermelho, fontSize = 13.sp, modifier = Modifier.padding(bottom = 8.dp))
                }
                Campo(texto, { texto = it }, "pdv2030://conectar?url=…&sig=…")
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Botao("Cancelar", principal = false) { vm.dialogo = null }
                    Botao("Registrar", habilitado = texto.isNotBlank()) { vm.confirmarColarQr(texto) }
                }
            }
        }
        is Dialogo.Busca -> Folha("Buscar \"${d.termo}\"", "${d.resultados.size} produto(s)") {
            d.resultados.take(30).forEach { p ->
                Row(Modifier.fillMaxWidth().clickable { vm.dialogo = null; vm.adicionar(p.codigo) }.padding(vertical = 10.dp)) {
                    Text(p.descricao, Modifier.weight(1f), fontSize = 14.sp)
                    Text(brl(p.preco), fontWeight = FontWeight.Bold, fontSize = 14.sp)
                }
            }
            Row { Botao("Fechar", principal = false) { vm.dialogo = null } }
        }
    }
}

@Composable
private fun EscolherCarga(vm: PdvViewModel) {
    var cliente by remember { mutableStateOf(true) }
    var produto by remember { mutableStateOf(false) }
    var preco by remember { mutableStateOf(false) }
    var empregado by remember { mutableStateOf(false) }
    var planoForma by remember { mutableStateOf(false) }
    var fiscal by remember { mutableStateOf(false) }
    var completa by remember { mutableStateOf(false) }
    fun marcarCompleta(v: Boolean) {
        completa = v
        if (v) {
            cliente = true; produto = true; preco = true
            empregado = true; planoForma = true; fiscal = true
        }
    }
    Folha("Carga de dados", "Escolha os grupos, como no F5 do PDV Windows. Cliente entra incremental desde a última carga; produto e preço recarregam o cadastro marcado.") {
        LinhaCarga("Clientes", cliente) { cliente = it; if (!it) completa = false }
        LinhaCarga("Produtos", produto) { produto = it; if (!it) completa = false }
        LinhaCarga("Preços e estoque", preco) { preco = it; if (!it) completa = false }
        LinhaCarga("Empregados", empregado) { empregado = it; if (!it) completa = false }
        LinhaCarga("Planos e formas de pagamento", planoForma) { planoForma = it; if (!it) completa = false }
        LinhaCarga("Fiscal (tributação, setor, CFO)", fiscal) { fiscal = it; if (!it) completa = false }
        LinhaCarga("Carga completa", completa) { marcarCompleta(it) }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.padding(top = 8.dp)) {
            Botao("Cancelar", principal = false) { vm.dialogo = null }
            Botao("Atualizar") {
                val flags = buildList {
                    if (completa) return@buildList
                    if (cliente) add("ATUALIZACLIENTE")
                    if (produto) add("ATUALIZAPRODUTO")
                    if (preco) {
                        add("ATUALIZAPRECOREGIAO"); add("ATUALIZAPRECOEMBALAGEM"); add("ATUALIZACESTABASICA")
                    }
                    if (empregado) add("ATUALIZAEMPREGADO")
                    if (planoForma) {
                        add("ATUALIZAPLANO"); add("ATUALIZAFORMAPG")
                        add("ATUALIZAPCCOMISSAOPLPAG"); add("ATUALIZAPCCOMISSAOUSUR")
                    }
                    if (fiscal) {
                        add("ATUALIZALAYOUT"); add("ATUALIZASETOR"); add("ATUALIZATRIBUTACAO"); add("ATUALIZACFO")
                    }
                }
                if (!completa && flags.isEmpty()) return@Botao
                vm.cargaDosGrupos(completa, flags)
            }
        }
    }
}

@Composable
private fun LinhaCarga(texto: String, marcado: Boolean, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth().clickable { onChange(!marcado) }, verticalAlignment = Alignment.CenterVertically) {
        Checkbox(checked = marcado, onCheckedChange = onChange)
        Text(texto, color = Juru.Navy)
    }
}

@Composable
private fun Folha(titulo: String, sub: String, conteudo: @Composable ColumnScope.() -> Unit) {
    Dialog(onDismissRequest = {}) {
        Column(Modifier.fillMaxWidth().background(Color.White, RoundedCornerShape(20.dp)).padding(18.dp).verticalScroll(rememberScrollState())) {
            Text(titulo, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Juru.Navy)
            Text(sub, fontSize = 13.sp, color = Juru.Texto2, modifier = Modifier.padding(bottom = 8.dp))
            conteudo()
        }
    }
}
