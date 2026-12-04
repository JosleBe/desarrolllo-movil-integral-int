// Imports para leer el archivo key.properties (firma del release).
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Las credenciales de firma viven en android/key.properties, que NO se sube a git.
// rootProject es la carpeta android/, por eso se busca ahí.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Solo exigimos key.properties al compilar un release; así debug sigue
// funcionando para quien no tiene las llaves.
val compilandoRelease = gradle.startParameter.taskNames.any { it.contains("Release") }
if (compilandoRelease && !keystorePropertiesFile.exists()) {
    throw GradleException(
        "Falta android/key.properties. Copia android/key.properties.example " +
            "como key.properties y completa tus contraseñas (ver RELEASE.md)."
    )
}

android {
    namespace = "mx.edu.utez.sruu"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "mx.edu.utez.sruu"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Se toman de "version: X.Y.Z+N" en pubspec.yaml:
        // versionName = X.Y.Z (lo que ve el usuario), versionCode = N (debe subir en cada envío a Play).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildFeatures {
        resValues = true
    }

    flavorDimensions += "environment"
    productFlavors {
        create("dev") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "SRUU Dev")
        }
        create("qa") {
            dimension = "environment"
            applicationIdSuffix = ".qa"
            resValue("string", "app_name", "SRUU QA")
        }
        create("prod") {
            dimension = "environment"
            resValue("string", "app_name", "SRUU")
        }
    }

    // Firma del release con tu keystore de subida. Los valores salen de key.properties.
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storePassword = keystoreProperties.getProperty("storePassword")
            // file() resuelve la ruta desde android/app/, donde vive upload-keystore.jks.
            storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
        }
    }

    buildTypes {
        release {
            // Usa la firma "release" (antes usaba la de debug, que Google Play rechaza).
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
