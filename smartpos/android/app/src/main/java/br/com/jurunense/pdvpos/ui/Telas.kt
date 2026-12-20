package br.com.jurunense.pdvpos.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.layout.offset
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
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import br.com.jurunense.pdvpos.R
import br.com.jurunense.pdvpos.pos.FormaCartao
import kotlin.math.ceil

private val Raio = RoundedCornerShape(16.dp)
private val RaioCartao = RoundedCornerShape(24.dp)

// ====================================================================================================
// Mesmo desenho do autosserviço Electron: fundo navy, faixas azul e vermelha, Montserrat,
// botão branco, cartão branco e etapas em pílula.
// ====================================================================================================

@Composable
fun AppPdv(vm: PdvViewModel) {
    Box(Modifier.fillMaxSize().background(Juru.Navy)) {
        Faixas()
        Column(
            Modifier.fillMaxSize()
                .windowInsetsPadding(WindowInsets.navigationBars.union(WindowInsets.ime))
                .windowInsetsPadding(WindowInsets.displayCutout.only(WindowInsetsSides.Horizontal)),
        ) {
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
            Box(Modifier.fillMaxSize().background(Color(0xD9131D52)), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = Color.White)
            }
        }
        vm.cupom?.let { Bobina(it, vm) }
        Dialogos(vm)
    }
}

@Composable
private fun Faixas() {
    Box(Modifier.fillMaxSize()) {
        Box(
            Modifier.align(Alignment.TopEnd).offset(x = 78.dp, y = (-72).dp)
                .size(width = 64.dp, height = 260.dp).rotate(35f).background(Juru.FaixaAzul),
        )
        Box(
            Modifier.align(Alignment.TopEnd).offset(x = 18.dp, y = 28.dp)
                .size(width = 28.dp, height = 260.dp).rotate(35f).background(Juru.FaixaVermelha),
        )
    }
}

@Composable
private fun BarraTopo(vm: PdvViewModel) {
    Column(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 16.dp, vertical = 12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Image(
                painterResource(R.drawable.logo_jurunense),
                "Jurunense",
                Modifier.height(32.dp),
                contentScale = ContentScale.Fit,
            )
            if (vm.offline) {
                Spacer(Modifier.width(8.dp))
                Text(
                    "SEM SERVIDOR", color = Color.White, fontSize = 10.sp, fontWeight = FontWeight.Bold,
                    modifier = Modifier.background(Juru.Vermelho, RoundedCornerShape(999.dp)).padding(horizontal = 8.dp, vertical = 3.dp),
                )
            }
            Spacer(Modifier.weight(1f))
            val s = vm.sessao
            Text(
                if (s.numCx > 0) "${s.operador}\nCaixa ${s.numCx} · Filial ${s.filial}"
                else if (vm.semServidorConfigurado) "Não vinculado" else "",
                color = Color.White.copy(alpha = 0.9f), fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                textAlign = TextAlign.End, lineHeight = 15.sp,
            )
        }
        val passo = vm.tela.passo
        if (passo >= 0 && vm.tela != Tela.LOGIN) {
            Row(Modifier.padding(top = 12.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                TRILHA.forEachIndexed { i, nome ->
                    val feita = i < passo
                    val atual = i == passo
                    Row(
                        Modifier.weight(1f).clip(RoundedCornerShape(999.dp))
                            .background(if (feita || atual) Color.White else Juru.Vidro)
                            .padding(vertical = 6.dp, horizontal = 4.dp),
                        horizontalArrangement = Arrangement.Center,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Box(
                            Modifier.size(18.dp).background(if (feita || atual) Juru.Navy else Color.Transparent, CircleShape),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(
                                if (feita) "✓" else "${i + 1}",
                                color = if (feita || atual) Color.White else Color.White.copy(alpha = 0.6f),
                                fontSize = 10.sp, fontWeight = FontWeight.Bold,
                            )
                        }
                        Spacer(Modifier.width(3.dp))
                        Text(
                            nome,
                            color = if (feita || atual) Juru.Navy else Color.White.copy(alpha = 0.6f),
                            fontSize = 10.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ColumnScope.Corpo(conteudo: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 8.dp),
        content = conteudo,
    )
}

@Composable
private fun Rodape(conteudo: @Composable RowScope.() -> Unit) {
    Row(
        Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.CenterVertically,
        content = conteudo,
    )
}

private enum class EstiloBotao { Branco, Azul, Linha, LinhaClara }

@Composable
private fun RowScope.Botao(
    texto: String,
    principal: Boolean = true,
    habilitado: Boolean = true,
    peso: Float = 1f,
    estilo: EstiloBotao = if (principal) EstiloBotao.Branco else EstiloBotao.Linha,
    acao: () -> Unit,
) {
    val fundo = when (estilo) {
        EstiloBotao.Branco -> Color.White
        EstiloBotao.Azul -> Juru.Azul
        EstiloBotao.Linha, EstiloBotao.LinhaClara -> Color.Transparent
    }
    val cor = when (estilo) {
        EstiloBotao.Branco -> Juru.Navy
        EstiloBotao.Azul -> Color.White
        EstiloBotao.Linha -> Color.White
        EstiloBotao.LinhaClara -> Juru.Navy
    }
    val borda = when (estilo) {
        EstiloBotao.Linha -> Color.White.copy(alpha = 0.35f)
        EstiloBotao.LinhaClara -> Juru.Borda
        else -> Color.Transparent
    }
    Box(
        Modifier.weight(peso).heightIn(min = 56.dp).clip(Raio).background(if (habilitado) fundo else fundo.copy(alpha = 0.45f))
            .border(2.dp, borda, Raio).clickable(enabled = habilitado, onClick = acao).padding(horizontal = 12.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(texto, color = if (habilitado) cor else cor.copy(alpha = 0.6f), fontWeight = FontWeight.ExtraBold, fontSize = 16.sp, textAlign = TextAlign.Center)
    }
}

@Composable
private fun BotaoLargo(texto: String, estilo: EstiloBotao = EstiloBotao.Branco, habilitado: Boolean = true, acao: () -> Unit) {
    Row(Modifier.fillMaxWidth()) {
        Botao(texto, habilitado = habilitado, estilo = estilo, acao = acao)
    }
}

@Composable
private fun Cartao(modifier: Modifier = Modifier, conteudo: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier.fillMaxWidth().padding(bottom = 12.dp).background(Color.White, RaioCartao).padding(16.dp),
        content = conteudo,
    )
}

@Composable
private fun Linha(esq: String, dir: String, forte: Boolean = false) {
    Row(Modifier.fillMaxWidth().padding(vertical = 5.dp)) {
        Text(esq, Modifier.weight(1f), fontSize = 15.sp, color = Juru.Navy)
        Text(dir, fontSize = if (forte) 24.sp else 15.sp, fontWeight = if (forte) FontWeight.ExtraBold else FontWeight.SemiBold, color = Juru.Navy)
    }
}

@Composable
private fun Titulo(texto: String) {
    Text(texto, fontSize = 28.sp, fontWeight = FontWeight.ExtraBold, color = Color.White, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center)
}

@Composable
private fun Subtitulo(texto: String) {
    Text(
        texto, color = Color.White.copy(alpha = 0.88f), fontSize = 15.sp,
        modifier = Modifier.fillMaxWidth().padding(bottom = 12.dp), textAlign = TextAlign.Center,
    )
}

@Composable
private fun Campo(
    valor: String,
    mudou: (String) -> Unit,
    rotulo: String,
    numerico: Boolean = false,
    senha: Boolean = false,
    noNavy: Boolean = true,
    aoConfirmar: () -> Unit = {},
) {
    Column(Modifier.fillMaxWidth().padding(vertical = 6.dp)) {
        Text(rotulo, color = if (noNavy) Color.White else Juru.Navy, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
        Spacer(Modifier.height(6.dp))
        BasicTextField(
            value = valor,
            onValueChange = mudou,
            singleLine = true,
            textStyle = TextStyle(color = Juru.Navy, fontSize = 22.sp, fontWeight = FontWeight.SemiBold, fontFamily = Montserrat),
            cursorBrush = SolidColor(Juru.Azul),
            visualTransformation = if (senha) PasswordVisualTransformation() else VisualTransformation.None,
            keyboardOptions = KeyboardOptions(
                capitalization = if (senha) KeyboardCapitalization.Characters else KeyboardCapitalization.None,
                autoCorrectEnabled = !senha,
                keyboardType = when { senha -> KeyboardType.Password; numerico -> KeyboardType.Decimal; else -> KeyboardType.Text },
                imeAction = ImeAction.Done,
            ),
            keyboardActions = KeyboardActions(onDone = { aoConfirmar() }),
            modifier = Modifier.fillMaxWidth().height(56.dp)
                .background(Color.White, Raio)
                .then(if (noNavy) Modifier else Modifier.border(2.dp, Juru.Borda, Raio))
                .padding(horizontal = 16.dp),
            decorationBox = { inner ->
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.CenterStart) { inner() }
            },
        )
    }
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
        Spacer(Modifier.height(8.dp))
        Titulo("Abertura do caixa")
        Subtitulo("Informe a matrícula e a senha do operador.")
        Campo(mat, { mat = it.filter(Char::isDigit) }, "Matrícula", numerico = true)
        Campo(senha, { senha = it.uppercase() }, "Senha", senha = true) { vm.entrar(mat, senha) }
        Spacer(Modifier.height(8.dp))
        BotaoLargo("Entrar", habilitado = mat.isNotBlank()) { vm.entrar(mat, senha) }
        Spacer(Modifier.height(10.dp))
        BotaoLargo("Configurar", estilo = EstiloBotao.Linha) { vm.irPara(Tela.CONFIG) }
        if (vm.semServidorConfigurado) {
            Spacer(Modifier.height(14.dp))
            Box(Modifier.fillMaxWidth().background(Juru.AvisoFundo, Raio).padding(14.dp)) {
                Text(
                    "POS ainda não vinculado. Toque em Configurar, leia o QR do caixa em http://IP:9000/setup e registre na API da loja.",
                    color = Juru.AvisoTexto, fontSize = 14.sp, fontWeight = FontWeight.Bold,
                )
            }
        }
        Text(
            "Terminal ${vm.serial} · servidor ${if (vm.semServidorConfigurado) "não configurado" else vm.urlApi}",
            color = Color.White.copy(alpha = 0.75f), fontSize = 12.sp,
            modifier = Modifier.fillMaxWidth().clickable { vm.irPara(Tela.CONFIG) }.padding(8.dp), textAlign = TextAlign.Center,
        )
        if (vm.ultimaCarga.isNotBlank() || vm.pendentes > 0) {
            Text(
                "Última carga ${vm.ultimaCarga.ifBlank { "—" }} · ${vm.pendentes} evento(s) na fila do servidor",
                color = Color.White.copy(alpha = 0.75f), fontSize = 12.sp, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center,
            )
        }
    }
}

@Composable
private fun ColumnScope.TelaConfig(vm: PdvViewModel) {
    var url by remember { mutableStateOf(if (vm.semServidorConfigurado) "" else vm.urlApi) }
    var serial by remember { mutableStateOf(vm.serial) }
    var chave by remember { mutableStateOf(vm.chaveRegistro) }
    Corpo {
        Titulo("Configurar o caixa")
        Subtitulo("1. Abra o painel da loja em /setup.\n2. Libere o caixa e mostre o QR.\n3. Leia o QR ou cole o texto.")
        BotaoLargo("Ler QR") { vm.lerQrConfig() }
        Spacer(Modifier.height(10.dp))
        BotaoLargo("Colar texto do QR", estilo = EstiloBotao.Linha) { vm.pedirColarQr() }
        Spacer(Modifier.height(16.dp))
        Text("Ajuste manual", fontWeight = FontWeight.Bold, color = Color.White, fontSize = 16.sp)
        Text(
            "O serial deste aparelho já vem do hardware. Emulador: a LAN do QR vira 10.0.2.2 na conexão.",
            color = Color.White.copy(alpha = 0.8f), fontSize = 13.sp, modifier = Modifier.padding(top = 4.dp, bottom = 4.dp),
        )
        Campo(url, { url = it }, "Servidor (ex.: http://10.1.119.21:9000)")
        Campo(serial, { serial = it }, "Número de série do terminal")
        Campo(chave, { chave = it }, "Chave de registro (se o servidor pedir)")
    }
    Rodape {
        Botao("Voltar", principal = false) { vm.irPara(Tela.LOGIN) }
        Botao("Salvar") { vm.salvarConfig(url, serial, chave) }
    }
}

@Composable
private fun ColumnScope.TelaMenu(vm: PdvViewModel) {
    Corpo {
        Titulo("Caixa")
        Subtitulo("Escolha a operação do dia.")
        if (vm.offline) {
            Box(Modifier.fillMaxWidth().padding(bottom = 12.dp).background(Juru.AvisoFundo, Raio).padding(14.dp)) {
                Text(
                    "Sem resposta do servidor. O caixa vende com os dados da última carga, com NFC-e em contingência. ${vm.pendentes} evento(s) esperando o servidor.",
                    color = Juru.AvisoTexto, fontSize = 14.sp, fontWeight = FontWeight.Bold,
                )
            }
        }
        BotaoLargo("Nova venda") { vm.novaVenda() }
        Spacer(Modifier.height(12.dp))
        Bloco("Venda assistida", "Pedidos TV7 do WinThor") { vm.abrirVendaAssistida() }
        Bloco("Reimprimir nota", "Última NFC-e") { vm.segundaVia() }
        Bloco("Sangria", "Retirada do caixa") { vm.abrirMovimento("Sangria") }
        Bloco("Suprimento", "Entrada de troco") { vm.abrirMovimento("Suprimento") }
        Bloco("Fila do servidor", "${vm.pendentes} para o WinThor") { vm.enviarPendentes() }
        Bloco("Fim do dia", "${vm.vendasDia} venda(s) · ${brl(vm.totalDia)}") { vm.abrirFimDia() }
        Bloco("Carga de dados", "F5 · ${vm.ultimaCarga.ifBlank { "nunca feita" }}") { vm.carga() }
    }
    Rodape { Botao("Sair", principal = false) { vm.sair() } }
}

@Composable
private fun Bloco(titulo: String, sub: String, acao: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().padding(bottom = 10.dp).clip(Raio).background(Juru.Vidro).clickable(onClick = acao)
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(titulo, fontWeight = FontWeight.Bold, fontSize = 18.sp, color = Color.White)
            Text(sub, fontSize = 13.sp, color = Color.White.copy(alpha = 0.75f))
        }
    }
}

@Composable
private fun ColumnScope.TelaItens(vm: PdvViewModel) {
    var codigo by remember { mutableStateOf("") }
    Column(Modifier.weight(1f).fillMaxWidth().padding(horizontal = 16.dp)) {
        Campo(codigo, { codigo = it }, "Código de barras") { vm.adicionar(codigo); codigo = "" }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.padding(bottom = 10.dp)) {
            Botao("Bipar", estilo = EstiloBotao.Branco) { vm.adicionar(codigo); codigo = "" }
            Botao("Câmera", principal = false) { vm.lerCamera() }
        }
        Text(
            "Buscar pelo nome",
            color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp,
            modifier = Modifier.clickable { if (codigo.isNotBlank()) vm.buscar(codigo) }.padding(bottom = 10.dp),
        )
        Column(Modifier.weight(1f).fillMaxWidth().background(Color.White, RaioCartao).padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Carrinho", fontWeight = FontWeight.ExtraBold, fontSize = 22.sp, color = Juru.Navy)
                Spacer(Modifier.weight(1f))
                Text(
                    "${vm.venda.itens.size}",
                    color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp,
                    modifier = Modifier.background(Juru.Navy, RoundedCornerShape(999.dp)).padding(horizontal = 10.dp, vertical = 3.dp),
                )
            }
            LazyColumn(Modifier.weight(1f).fillMaxWidth().padding(vertical = 8.dp)) {
                if (vm.venda.itens.isEmpty()) {
                    item {
                        Text(
                            "Carrinho vazio.\nBipe o primeiro produto.",
                            color = Juru.Texto2, fontSize = 16.sp, textAlign = TextAlign.Center,
                            modifier = Modifier.fillMaxWidth().padding(vertical = 28.dp),
                        )
                    }
                }
                items(vm.venda.itens, key = { it.seq }) { item ->
                    Column(Modifier.fillMaxWidth().padding(vertical = 8.dp)) {
                        Text(item.descricao, fontWeight = FontWeight.Bold, fontSize = 15.sp, color = Juru.Navy)
                        Text("${brl(item.preco)} / ${item.unidade}", fontSize = 12.sp, color = Juru.Texto2)
                        Row(Modifier.fillMaxWidth().padding(top = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                            Qtde("−") { vm.mudarQtde(item, item.qtde - 1) }
                            Text(
                                if (item.qtde % 1.0 == 0.0) item.qtde.toInt().toString() else item.qtde.toString(),
                                Modifier.width(36.dp), textAlign = TextAlign.Center, fontWeight = FontWeight.ExtraBold, fontSize = 18.sp, color = Juru.Navy,
                            )
                            Qtde("+") { vm.mudarQtde(item, item.qtde + 1) }
                            Spacer(Modifier.weight(1f))
                            Text(brl(item.total), fontWeight = FontWeight.ExtraBold, fontSize = 16.sp, color = Juru.Navy)
                        }
                    }
                }
            }
            Row(Modifier.fillMaxWidth().padding(top = 8.dp), verticalAlignment = Alignment.Bottom) {
                Text("Total", color = Juru.Navy, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.weight(1f))
                Text(brl(vm.venda.subtotal), color = Juru.Navy, fontSize = 28.sp, fontWeight = FontWeight.ExtraBold)
            }
        }
    }
    Rodape {
        Botao("Cancelar", principal = false, peso = 0.7f) { vm.cancelarVenda() }
        Botao("Avançar", habilitado = vm.venda.itens.isNotEmpty()) { vm.irPara(Tela.CLIENTE) }
    }
}

@Composable
private fun Qtde(sinal: String, acao: () -> Unit) {
    Box(
        Modifier.size(44.dp).clip(Raio).background(Juru.Suave).clickable(onClick = acao),
        contentAlignment = Alignment.Center,
    ) {
        Text(sinal, fontWeight = FontWeight.ExtraBold, fontSize = 22.sp, color = Juru.Navy)
    }
}

@Composable
private fun ColumnScope.TelaCliente(vm: PdvViewModel) {
    var informar by remember { mutableStateOf(vm.venda.cpf != null) }
    var cpf by remember { mutableStateOf(vm.venda.cpf ?: "") }
    Corpo {
        Titulo("CPF na nota?")
        Subtitulo("Opcional. Consumidor final segue sem documento.")
        Row(Modifier.padding(vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Opcao("Consumidor final", !informar, Modifier.weight(1f)) { informar = false }
            Opcao("Informar CPF", informar, Modifier.weight(1f)) { informar = true }
        }
        if (informar) Campo(cpf, { cpf = it.filter(Char::isDigit).take(14) }, "CPF ou CNPJ", numerico = true)
        Cartao(Modifier.padding(top = 12.dp)) { Linha("${vm.venda.itens.size} itens", brl(vm.venda.subtotal), forte = true) }
    }
    Rodape {
        Botao("Voltar", principal = false, peso = 0.7f) { vm.irPara(Tela.ITENS) }
        Botao("Ir para o pagamento") { vm.confirmarCliente(if (informar) cpf else null) }
    }
}

@Composable
private fun Opcao(texto: String, marcado: Boolean, modifier: Modifier, acao: () -> Unit) {
    Box(
        modifier.heightIn(min = 52.dp).clip(Raio)
            .background(if (marcado) Color.White else Color.Transparent)
            .border(2.dp, if (marcado) Color.White else Color.White.copy(alpha = 0.35f), Raio)
            .clickable(onClick = acao).padding(12.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(texto, fontWeight = FontWeight.Bold, color = if (marcado) Juru.Navy else Color.White, textAlign = TextAlign.Center)
    }
}

@Composable
private fun ColumnScope.TelaPagar(vm: PdvViewModel) {
    val v = vm.venda
    Corpo {
        Titulo("Como quer pagar?")
        Subtitulo("Total ${brl(if (v.falta > 0) v.falta else v.total)}")
        Cartao {
            Linha("Subtotal", brl(v.subtotal))
            if (v.desconto > 0) Linha("Desconto (autorizado)", "− " + brl(v.desconto))
            v.pagamentos.forEach { Linha(it.descricao, brl(it.valor)) }
            Linha(if (v.falta > 0) "Falta pagar" else "Pago", brl(if (v.falta > 0) v.falta else v.total), forte = true)
            if (v.troco > 0) Linha("Troco", brl(v.troco), forte = true)
        }
        if (v.falta > 0) {
            Forma("Crédito", "à vista ou parcelado") { vm.dialogo = Dialogo.Parcelas(v.falta) }
            Forma("Débito", "cartão Getnet") { vm.pagarCartao(FormaCartao.DEBITO) }
            Forma("PIX", if (vm.sessao.pixHabilitado) "QR pelo Payment Hub" else "Hub desligado na 535") { vm.pagarPix() }
            Forma("Dinheiro", "com troco") { vm.dialogo = Dialogo.Dinheiro(v.falta) }
            vm.sessao.carteiras.filter { !it.codCob.equals("PIX", true) && !it.nome.equals("pix", true) }
                .forEach { c ->
                    Forma(c.descricao.ifBlank { c.nome }, "QR pelo Payment Hub") { vm.pagarCarteira(c.codCob) }
                }
            if (v.pagamentos.isEmpty()) {
                Spacer(Modifier.height(4.dp))
                BotaoLargo("Desconto", estilo = EstiloBotao.Linha) { vm.dialogo = Dialogo.Desconto(v.subtotal) }
                Spacer(Modifier.height(10.dp))
                BotaoLargo("Voltar", estilo = EstiloBotao.Linha) { vm.irPara(Tela.CLIENTE) }
            }
        } else {
            Text("Pagamento confirmado. Emitindo a NFC-e e imprimindo o cupom.", color = Color.White.copy(alpha = 0.88f), fontSize = 15.sp)
        }
    }
    Rodape { Botao("Emitir NFC-e", habilitado = v.falta <= 0.0 && v.itens.isNotEmpty()) { vm.finalizar() } }
}

@Composable
private fun Forma(titulo: String, sub: String, acao: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().padding(bottom = 10.dp).heightIn(min = 72.dp).clip(Raio).background(Color.White)
            .clickable(onClick = acao).padding(horizontal = 18.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(titulo, fontWeight = FontWeight.ExtraBold, fontSize = 22.sp, color = Juru.Navy)
            Text(sub, fontSize = 13.sp, color = Juru.Texto2)
        }
    }
}

@Composable
private fun ColumnScope.TelaNota(vm: PdvViewModel) {
    val n = vm.nota
    Corpo {
        if (n.concluida) {
            Column(Modifier.fillMaxWidth().padding(vertical = 8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.size(64.dp).background(Color.White, CircleShape), contentAlignment = Alignment.Center) {
                    Text("✓", color = Juru.Navy, fontSize = 30.sp, fontWeight = FontWeight.ExtraBold)
                }
                Text("Venda concluída", fontSize = 26.sp, fontWeight = FontWeight.ExtraBold, color = Color.White, modifier = Modifier.padding(top = 10.dp))
                Text(
                    "NFC-e ${n.numNota}" + if (n.contingencia) " · em contingência" else "",
                    color = Color.White.copy(alpha = 0.85f), fontSize = 14.sp,
                )
            }
        } else {
            Titulo("Finalizando a venda")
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
                    Box(Modifier.size(26.dp).background(cor, CircleShape), contentAlignment = Alignment.Center) {
                        Text(sinal, color = if (p.estado == EstadoPasso.ESPERA) Juru.Navy else Color.White, fontSize = 13.sp)
                    }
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
                Text(n.chave.chunked(4).joinToString(" "), fontFamily = FontFamily.Monospace, fontSize = 12.sp, color = Juru.Navy)
            }
        }
    }
    Rodape {
        if (n.concluida) {
            Botao("2ª via", principal = false, peso = 0.7f) { vm.segundaVia() }
            Botao("Nova venda") { vm.novaVenda() }
        } else Botao("Aguarde…", habilitado = false) {}
    }
}

@Composable
private fun ColumnScope.TelaVendaAssistida(vm: PdvViewModel) {
    val d = vm.detalheVA
    Corpo {
        Titulo("Venda assistida")
        if (d == null) {
            Subtitulo("Pedidos liberados para o caixa.")
            if (vm.pedidosVA.isEmpty()) Text("Nenhum pedido pendente.", color = Color.White.copy(alpha = 0.8f), modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center)
            vm.pedidosVA.forEach { p ->
                Bloco("Pedido ${p.numped}", "${p.cliente} · ${brl(p.valor)}") { vm.abrirPedido(p) }
            }
        } else {
            Cartao {
                Text("Pedido ${d.pedido.numped}", fontWeight = FontWeight.Bold, color = Juru.Navy, fontSize = 18.sp)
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
            Botao("Voltar", principal = false, peso = 0.7f) { vm.voltarPedidos() }
            Botao("Faturar pedido") { vm.faturarPedido() }
        } else Botao("Concluir") { vm.irPara(Tela.MENU) }
    }
}

@Composable
private fun ColumnScope.TelaMovimento(vm: PdvViewModel) {
    var valor by remember { mutableStateOf("") }
    var obs by remember { mutableStateOf("") }
    Corpo {
        Titulo(vm.movimento)
        Subtitulo("Pode pedir a senha do supervisor, como no 2030.")
        Campo(valor, { valor = it }, "Valor", numerico = true)
        Campo(obs, { obs = it }, "Observação")
    }
    Rodape {
        Botao("Voltar", principal = false, peso = 0.7f) { vm.irPara(Tela.MENU) }
        Botao("Confirmar", habilitado = lerValor(valor) > 0) { vm.confirmarMovimento(lerValor(valor), obs) }
    }
}

@Composable
private fun ColumnScope.TelaFimDia(vm: PdvViewModel) {
    Corpo {
        Titulo("Fim do dia")
        Spacer(Modifier.height(12.dp))
        Cartao { Text(vm.resumoDia, color = Juru.Navy, fontSize = 16.sp) }
    }
    Rodape {
        Botao("Voltar", principal = false, peso = 0.7f) { vm.irPara(Tela.MENU) }
        Botao("Fechar o caixa") { vm.fecharCaixa() }
    }
}

// ====================================================================================================
// Bobina (prévia do cupom impresso) e diálogos
// ====================================================================================================

@Composable
private fun Bobina(cupom: android.graphics.Bitmap, vm: PdvViewModel) {
    Box(
        Modifier.fillMaxSize().background(Color(0xD9131D52)).clickable { vm.fecharCupom() }.windowInsetsPadding(WindowInsets.safeDrawing),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(Modifier.padding(top = 24.dp).verticalScroll(rememberScrollState()), horizontalAlignment = Alignment.CenterHorizontally) {
            Image(cupom.asImageBitmap(), "Cupom impresso", Modifier.width(300.dp).background(Color.White, RoundedCornerShape(12.dp)))
            Text(
                if (vm.posSimulado) "Este aparelho não tem impressora térmica. A prévia abaixo é só conferência. Toque para fechar."
                else "Cupom enviado à impressora. Toque para fechar.",
                color = Color.White, fontSize = 14.sp, modifier = Modifier.padding(12.dp), textAlign = TextAlign.Center,
            )
        }
    }
}

@Composable
private fun Dialogos(vm: PdvViewModel) {
    when (val d = vm.dialogo) {
        null -> {}
        is Dialogo.Mensagem -> Folha(d.titulo, d.texto) {
            BotaoDialogo("Entendi") { vm.dialogo = null }
        }
        is Dialogo.Confirmar -> Folha(d.titulo, d.texto) {
            BotaoDialogo(d.botao) { vm.dialogo = null; d.acao() }
            Spacer(Modifier.height(10.dp))
            BotaoDialogo("Agora não", secundario = true) { vm.dialogo = null }
        }
        Dialogo.EscolherCarga -> EscolherCarga(vm)
        is Dialogo.Progresso -> Folha(d.titulo, d.texto) {
            CircularProgressIndicator(Modifier.align(Alignment.CenterHorizontally), color = Juru.Azul, strokeWidth = 3.dp)
        }
        is Dialogo.Supervisor -> {
            var mat by remember { mutableStateOf("") }
            var senha by remember { mutableStateOf("") }
            Folha("Senha do supervisor", d.pedido.motivo) {
                Campo(mat, { mat = it.filter(Char::isDigit) }, "Matrícula", numerico = true, noNavy = false)
                Campo(senha, { senha = it.uppercase() }, "Senha", senha = true, noNavy = false)
                BotaoDialogo("Autorizar", habilitado = mat.isNotBlank()) {
                    d.pedido.continuar(org.json.JSONObject().put("matricula", mat.toInt()).put("senha", senha))
                }
                Spacer(Modifier.height(10.dp))
                BotaoDialogo("Cancelar", secundario = true) { vm.dialogo = null }
            }
        }
        is Dialogo.Dinheiro -> {
            val sugestoes = listOf(d.falta, ceil(d.falta / 10) * 10, ceil(d.falta / 50) * 50, ceil(d.falta / 100) * 100).distinct()
            var valor by remember { mutableStateOf(String.format("%.2f", sugestoes.last()).replace('.', ',')) }
            Folha("Dinheiro", "Falta ${brl(d.falta)}") {
                Campo(valor, { valor = it }, "Valor recebido", numerico = true, noNavy = false)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.padding(vertical = 6.dp)) {
                    sugestoes.forEach { s ->
                        Box(
                            Modifier.clip(RoundedCornerShape(999.dp)).background(Juru.Suave)
                                .clickable { valor = String.format("%.2f", s).replace('.', ',') }
                                .padding(horizontal = 10.dp, vertical = 8.dp),
                        ) { Text(brl(s), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Juru.Navy) }
                    }
                }
                BotaoDialogo("Confirmar", habilitado = lerValor(valor) > 0) { vm.pagarDinheiro(lerValor(valor)) }
                Spacer(Modifier.height(10.dp))
                BotaoDialogo("Cancelar", secundario = true) { vm.dialogo = null }
            }
        }
        is Dialogo.Parcelas -> Folha("Crédito · ${brl(d.falta)}", "Parcelas") {
            listOf(1, 2, 3, 4, 6, 10).chunked(2).forEach { par ->
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.padding(bottom = 8.dp)) {
                    par.forEach { n ->
                        Box(
                            Modifier.weight(1f).heightIn(min = 64.dp).clip(Raio).background(Juru.Suave)
                                .clickable { vm.pagarCartao(FormaCartao.CREDITO, n) }.padding(10.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text(if (n == 1) "À vista" else "${n}x", fontWeight = FontWeight.ExtraBold, color = Juru.Navy)
                                Text(brl(d.falta / n), fontSize = 12.sp, color = Juru.Texto2)
                            }
                        }
                    }
                }
            }
            BotaoDialogo("Cancelar", secundario = true) { vm.dialogo = null }
        }
        is Dialogo.Desconto -> {
            var valor by remember { mutableStateOf("") }
            Folha("Desconto", "Subtotal ${brl(d.subtotal)}") {
                Campo(valor, { valor = it }, "Valor do desconto", numerico = true, noNavy = false)
                BotaoDialogo("Aplicar", habilitado = lerValor(valor) > 0) { vm.aplicarDesconto(lerValor(valor)) }
                Spacer(Modifier.height(10.dp))
                BotaoDialogo("Cancelar", secundario = true) { vm.dialogo = null }
            }
        }
        is Dialogo.Pix -> Folha("${d.titulo} · ${brl(d.valor)}", "Peça ao cliente para ler o QR Code.") {
            d.qr?.let {
                Image(
                    it.asImageBitmap(), "QR Code ${d.titulo}",
                    Modifier.size(220.dp).align(Alignment.CenterHorizontally).background(Color.White, RaioCartao).padding(8.dp),
                )
            }
            Text(d.status, color = Juru.TextoDialogo, modifier = Modifier.fillMaxWidth().padding(8.dp), textAlign = TextAlign.Center)
            BotaoDialogo("Fechar", secundario = true) { vm.fecharPix() }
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
                Campo(texto, { texto = it }, "pdv2030://conectar?url=…&sig=…", noNavy = false)
                BotaoDialogo("Registrar", habilitado = texto.isNotBlank()) { vm.confirmarColarQr(texto) }
                Spacer(Modifier.height(10.dp))
                BotaoDialogo("Cancelar", secundario = true) { vm.dialogo = null }
            }
        }
        is Dialogo.Busca -> Folha("Buscar \"${d.termo}\"", "${d.resultados.size} produto(s)") {
            d.resultados.take(30).forEach { p ->
                Row(Modifier.fillMaxWidth().clickable { vm.dialogo = null; vm.adicionar(p.codigo) }.padding(vertical = 10.dp)) {
                    Text(p.descricao, Modifier.weight(1f), fontSize = 14.sp, color = Juru.Navy)
                    Text(brl(p.preco), fontWeight = FontWeight.Bold, fontSize = 14.sp, color = Juru.Navy)
                }
            }
            BotaoDialogo("Fechar", secundario = true) { vm.dialogo = null }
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
    Folha("Carga de dados", "Marque o que atualizar e toque em Atualizar. Cliente entra desde a última carga; produto e preço recarregam o cadastro marcado.") {
        LinhaCarga("Clientes", cliente) { cliente = it; if (!it) completa = false }
        LinhaCarga("Produtos", produto) { produto = it; if (!it) completa = false }
        LinhaCarga("Preços e estoque", preco) { preco = it; if (!it) completa = false }
        LinhaCarga("Empregados", empregado) { empregado = it; if (!it) completa = false }
        LinhaCarga("Planos e formas de pagamento", planoForma) { planoForma = it; if (!it) completa = false }
        LinhaCarga("Fiscal (tributação, setor, CFO)", fiscal) { fiscal = it; if (!it) completa = false }
        LinhaCarga("Carga completa", completa) { marcarCompleta(it) }
        Spacer(Modifier.height(8.dp))
        BotaoDialogo("Atualizar") {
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
            if (!completa && flags.isEmpty()) return@BotaoDialogo
            vm.cargaDosGrupos(completa, flags)
        }
        Spacer(Modifier.height(10.dp))
        BotaoDialogo("Cancelar", secundario = true) { vm.dialogo = null }
    }
}

@Composable
private fun LinhaCarga(texto: String, marcado: Boolean, onChange: (Boolean) -> Unit) {
    Row(
        Modifier.fillMaxWidth().padding(bottom = 8.dp).clip(RoundedCornerShape(12.dp)).background(Juru.Suave)
            .clickable { onChange(!marcado) }.padding(horizontal = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Checkbox(checked = marcado, onCheckedChange = onChange, colors = CheckboxDefaults.colors(checkedColor = Juru.Azul))
        Text(texto, color = Juru.Navy, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun BotaoDialogo(texto: String, secundario: Boolean = false, habilitado: Boolean = true, acao: () -> Unit) {
    Box(
        Modifier.fillMaxWidth().heightIn(min = 52.dp).clip(Raio)
            .background(if (secundario) Color.Transparent else if (habilitado) Juru.Azul else Juru.Azul.copy(alpha = 0.45f))
            .border(2.dp, if (secundario) Juru.Borda else Color.Transparent, Raio)
            .clickable(enabled = habilitado, onClick = acao),
        contentAlignment = Alignment.Center,
    ) {
        Text(texto, color = if (secundario) Juru.Navy else Color.White, fontWeight = FontWeight.ExtraBold, fontSize = 16.sp)
    }
}

@Composable
private fun Folha(titulo: String, sub: String, conteudo: @Composable ColumnScope.() -> Unit) {
    Dialog(onDismissRequest = {}) {
        Column(
            Modifier.fillMaxWidth().background(Color.White, RaioCartao).padding(22.dp).verticalScroll(rememberScrollState()),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(titulo, fontSize = 22.sp, fontWeight = FontWeight.ExtraBold, color = Juru.Navy, textAlign = TextAlign.Center)
            Text(sub, fontSize = 15.sp, color = Juru.TextoDialogo, textAlign = TextAlign.Center, modifier = Modifier.padding(top = 8.dp, bottom = 12.dp))
            conteudo()
        }
    }
}
