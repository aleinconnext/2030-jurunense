package br.com.jurunense.pdvpos.fiscal

import android.content.Context
import android.os.Build
import android.security.keystore.KeyProperties
import android.security.keystore.KeyProtection
import java.io.ByteArrayInputStream
import java.io.File
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.Signature
import java.security.cert.X509Certificate

/**
 * Certificado A1 da rotina 535 no POS. A carga traz o PFX; ele vai para o Android Keystore (chave
 * privada que não sai do aparelho) e o PFX não fica gravado. Em Android 5 (sem KeyProtection) o PFX
 * fica na área privada do app.
 */
object CertificadoPos {
    private const val ALIAS = "nfce-a1"
    private const val PFX_LEGADO = "nfce-a1.pfx"

    private fun prefs(ctx: Context) = ctx.getSharedPreferences("certificado", Context.MODE_PRIVATE)

    /** Importa o PFX. Devolve o titular e a validade, para mostrar na tela de carga. */
    fun importar(ctx: Context, pfx: ByteArray, senha: String): String {
        val p12 = KeyStore.getInstance("PKCS12")
        p12.load(ByteArrayInputStream(pfx), senha.toCharArray())
        val alias = p12.aliases().toList().first { p12.isKeyEntry(it) }
        val chave = p12.getKey(alias, senha.toCharArray()) as PrivateKey
        val cadeia = p12.getCertificateChain(alias)
        val cert = cadeia[0] as X509Certificate
        if (Build.VERSION.SDK_INT >= 23) {
            val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
            ks.setEntry(ALIAS, KeyStore.PrivateKeyEntry(chave, cadeia),
                KeyProtection.Builder(KeyProperties.PURPOSE_SIGN)
                    .setDigests(KeyProperties.DIGEST_SHA1, KeyProperties.DIGEST_SHA256)
                    .setSignaturePaddings(KeyProperties.SIGNATURE_PADDING_RSA_PKCS1)
                    .build())
            File(ctx.filesDir, PFX_LEGADO).delete()
            prefs(ctx).edit().remove("senha").putString("modo", "keystore").apply()
        } else {
            ctx.openFileOutput(PFX_LEGADO, Context.MODE_PRIVATE).use { it.write(pfx) }
            prefs(ctx).edit().putString("senha", senha).putString("modo", "arquivo").apply()
        }
        val titular = cert.subjectX500Principal.name.split(",").firstOrNull { it.trim().startsWith("CN=") }?.substringAfter("CN=") ?: ""
        return "$titular · válido até ${java.text.SimpleDateFormat("dd/MM/yyyy", java.util.Locale.US).format(cert.notAfter)}"
    }

    fun disponivel(ctx: Context): Boolean = prefs(ctx).getString("modo", null) != null

    /** Assinador com o certificado A1, ou null se a carga ainda não trouxe o certificado. */
    fun assinador(ctx: Context): Assinador? {
        val (chave, cert) = when (prefs(ctx).getString("modo", null)) {
            "keystore" -> {
                val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                val e = ks.getEntry(ALIAS, null) as? KeyStore.PrivateKeyEntry ?: return null
                e.privateKey to e.certificate.encoded
            }
            "arquivo" -> {
                val arq = File(ctx.filesDir, PFX_LEGADO)
                if (!arq.exists()) return null
                val senha = prefs(ctx).getString("senha", "") ?: ""
                val p12 = KeyStore.getInstance("PKCS12").apply { load(arq.inputStream(), senha.toCharArray()) }
                val alias = p12.aliases().toList().first { p12.isKeyEntry(it) }
                (p12.getKey(alias, senha.toCharArray()) as PrivateKey) to p12.getCertificate(alias).encoded
            }
            else -> return null
        }
        return object : Assinador {
            override fun assinar(dados: ByteArray): ByteArray =
                Signature.getInstance("SHA1withRSA").run { initSign(chave); update(dados); sign() }
            override val certificadoDer: ByteArray? = cert
        }
    }

    /** Modo demonstração: chave RSA gerada no aparelho, sem certificado (nota sem valor fiscal). */
    fun assinadorDemonstracao(): Assinador {
        val par = KeyPairGenerator.getInstance("RSA").apply { initialize(2048) }.generateKeyPair()
        return object : Assinador {
            override fun assinar(dados: ByteArray): ByteArray =
                Signature.getInstance("SHA1withRSA").run { initSign(par.private); update(dados); sign() }
            override val certificadoDer: ByteArray? = null
        }
    }
}
