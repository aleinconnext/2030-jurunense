package br.com.jurunense.pdvpos.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

/** Cores do design system da Jurunense (docs/design_system). */
object Juru {
    val Azul = Color(0xFF0E32C8)
    val Navy = Color(0xFF131D52)
    val Vermelho = Color(0xFFFE3B1F)
    val Cinza = Color(0xFFBDBDBD)
    val Fundo = Color(0xFFF4F6FB)
    val Suave = Color(0xFFE8EBF7)
    val Texto2 = Color(0xFF5A5F7A)
    val Verde = Color(0xFF16A34A)
    val Ambar = Color(0xFFF59E0B)
}

@Composable
fun TemaPdv(conteudo: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = lightColorScheme(
            primary = Juru.Azul,
            secondary = Juru.Vermelho,
            background = Juru.Fundo,
            surface = Color.White,
            onPrimary = Color.White,
            onBackground = Juru.Navy,
            onSurface = Juru.Navy,
        ),
        content = conteudo,
    )
}
