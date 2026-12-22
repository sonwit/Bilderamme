plugins {
    id("com.android.application")
}

android {
    namespace = "no.fugleramme.boox"
    compileSdk = 37

    defaultConfig {
        applicationId = "no.fugleramme.boox"
        minSdk = 31 // Boox Go Color 7 har Android 12
        targetSdk = 37
        versionCode = 2
        versionName = "0.2"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
