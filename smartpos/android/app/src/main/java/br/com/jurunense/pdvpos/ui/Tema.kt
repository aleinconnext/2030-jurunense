package br.com.jurunense.pdvpos.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import br.com.jurunense.pdvpos.R

/** Cores do autosserviço Electron (`autoservico/electron/renderer/app.css`). */
object Juru {
    val Azul = Color(0xFF0E32C8)
    val Navy = Color(0xFF131D52)
    val Vermelho = Color(0xFFFE3B1F)
    val OffWhite = Color(0xFFF4F2EA)
    val Cinza = Color(0xFFBDBDBD)
    val Fundo = Color(0xFF131D52)
    val Suave = Color(0xFFE3E5EE)
    val Texto2 = Color(0xFF5A5F7A)
    val TextoDialogo = Color(0xFF475067)
    val Borda = Color(0xFFC9CDE0)
    val Verde = Color(0xFF16A34A)
    val Ambar = Color(0xFFF59E0B)
    val AvisoFundo = Color(0xFFFDE7C7)
    val AvisoTexto = Color(0xFF7A4B00)
    val Vidro = Color(0x1AFFFFFF)
    val FaixaAzul = Color(0x660E32C8)
    val FaixaVermelha = Color(0xCCFE3B1F)
}

val Montserrat = FontFamily(
    Font(R.font.montserrat_regular, FontWeight.Normal),
    Font(R.font.montserrat_medium, FontWeight.Medium),
    Font(R.font.montserrat_semibold, FontWeight.SemiBold),
    Font(R.font.montserrat_bold, FontWeight.Bold),
    Font(R.font.montserrat_extrabold, FontWeight.ExtraBold),
)

private fun estilo(peso: FontWeight, tamanho: Int) = TextStyle(
    fontFamily = Montserrat,
    fontWeight = peso,
    fontSize = tamanho.sp,
)

private val Tipografia = Typography(
    displayLarge = estilo(FontWeight.ExtraBold, 32),
    headlineLarge = estilo(FontWeight.ExtraBold, 28),
    headlineMedium = estilo(FontWeight.Bold, 22),
    titleLarge = estilo(FontWeight.Bold, 20),
    titleMedium = estilo(FontWeight.SemiBold, 16),
    bodyLarge = estilo(FontWeight.Normal, 16),
    bodyMedium = estilo(FontWeight.Normal, 14),
    bodySmall = estilo(FontWeight.Normal, 12),
    labelLarge = estilo(FontWeight.Bold, 16),
)

@Composable
fun TemaPdv(conteudo: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = Juru.Azul,
            secondary = Juru.Vermelho,
            background = Juru.Navy,
            surface = Color.White,
            onPrimary = Color.White,
            onBackground = Color.White,
            onSurface = Juru.Navy,
        ),
        typography = Tipografia,
        content = conteudo,
    )
}
