import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
}

// Adresse og token kan bakes inn i en APK du deler. Filen er ignorert av git.
val lokal = Properties().apply {
    rootProject.file("lokal.properties").takeIf { it.exists() }?.reader()?.use { load(it) }
}

android {
    namespace = "no.fugleramme.boox"
    compileSdk = 37

    defaultConfig {
        applicationId = "no.fugleramme.boox"
        minSdk = 31 // Boox Go Color 7 har Android 12
        // Med 37 krever Android 17 en egen tillatelse for å nå serveren på hjemmenettet.
        targetSdk = 36
        versionCode = 4
        versionName = "0.4"
        buildConfigField("String", "ADRESSE", "\"${lokal.getProperty("adresse", "")}\"")
        buildConfigField("String", "TOKEN", "\"${lokal.getProperty("token", "")}\"")
    }

    buildTypes {
        // Compose er merkbart tregere i debug. Samme nøkkel, så den kan
        // installeres over versjonen som ligger der.
        release { signingConfig = signingConfigs.getByName("debug") }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2026.08.00"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.13.1")
}
