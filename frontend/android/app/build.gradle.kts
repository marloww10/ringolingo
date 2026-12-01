import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Chave de assinatura do app de produção (fora do git: android/key.properties
// e o arquivo .jks). Sem ela, o release usa a chave de debug, que só serve
// para testes — a Google Play exige uma chave própria.
val propriedadesDaChave = Properties()
val arquivoDaChave = rootProject.file("key.properties")
if (arquivoDaChave.exists()) {
    propriedadesDaChave.load(FileInputStream(arquivoDaChave))
}

android {
    namespace = "com.example.ringolingo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Exigido pelo flutter_local_notifications (lembrete diário).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.ringolingo"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (arquivoDaChave.exists()) {
            create("release") {
                keyAlias = propriedadesDaChave["keyAlias"] as String
                keyPassword = propriedadesDaChave["keyPassword"] as String
                storeFile = file(propriedadesDaChave["storeFile"] as String)
                storePassword = propriedadesDaChave["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (arquivoDaChave.exists())
                signingConfigs.getByName("release")
            else
                signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
