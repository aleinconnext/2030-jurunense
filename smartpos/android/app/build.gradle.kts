plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "br.com.jurunense.pdvpos"
    compileSdk = 35

    defaultConfig {
        applicationId = "br.com.jurunense.pdvpos"
        // Smart POS Getnet (APOS A8, DX8000, Sunmi P2, N910) rodam Android 5.1+.
        minSdk = 22
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0"
        // Endereço padrão da API Delphi (pode trocar na tela de configurações do app).
        // IP da loja (UrlPublica). Emulador: o app troca o host por 10.0.2.2 na conexão.
        buildConfigField("String", "API_PADRAO", "\"http://10.1.119.21:9000\"")
    }

    // "getnet": aparelho real, usa a libposdigital da Getnet (app/libs) e o app de pagamento por deeplink.
    // "simulado": emulador ou celular, sem a AAR da Getnet. Venda e API são reais; cartão e impressora térmica só no getnet.
    flavorDimensions += "pos"
    productFlavors {
        create("getnet") {
            dimension = "pos"
        }
        create("simulado") {
            dimension = "pos"
            applicationIdSuffix = ".simulado"
            versionNameSuffix = "-simulado"
        }
    }

    // TecToy Sunmi P2 (Getnet) exige assinatura v1 e v2.
    signingConfigs {
        getByName("debug") {
            enableV1Signing = true
            enableV2Signing = true
        }
    }
    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }
    buildFeatures {
        compose = true
        buildConfig = true
        aidl = false
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    val compose = platform("androidx.compose:compose-bom:2024.12.01")
    implementation(compose)
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.7")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.7")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.ui:ui-tooling-preview")
    debugImplementation("androidx.compose.ui:ui-tooling")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    // Impressora interna Sunmi (P3H): o flavor simulado imprime o DANFE da NFC-e nesta bobina.
    implementation("com.sunmi:printerlibrary:1.0.18")
    // QR Code da NFC-e em contingência, desenhado no próprio POS (puro Java).
    implementation("com.google.zxing:core:3.5.3")
    // Leitor de QR na câmera (configuração do caixa via /setup) — celular e emulador.
    implementation("com.journeyapps:zxing-android-embedded:4.3.0")

    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
    testImplementation("org.apache.santuario:xmlsec:4.0.3")

    // Biblioteca PosDigital da Getnet (impressora e câmera). Baixe no portal de desenvolvedores da Getnet
    // e copie para app/libs (ex.: libposdigital-1.8.1-13-release.aar). Não versionar.
    "getnetImplementation"(fileTree(mapOf("dir" to "libs", "include" to listOf("*.aar", "*.jar"))))
}
