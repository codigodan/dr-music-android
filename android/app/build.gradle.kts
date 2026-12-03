plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.drmusic.free"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.drmusic.free"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // yt-dlp (Python) solo se incluye para estas arquitecturas.
        // Prueba F1: solo arm64 (Redmi Note 15). En F5 se generan APK por arquitectura.
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    // youtubedl-android necesita que las librerías nativas (Python, QuickJS)
    // se extraigan al instalar la app.
    packaging {
        jniLibs {
            useLegacyPackaging = true
            // El módulo FFmpeg trae otras arquitecturas que abiFilters no quita.
            // Mientras se pruebe solo en arm64 se excluyen (en F5: un APK por arquitectura).
            excludes += listOf("lib/armeabi-v7a/**", "lib/x86_64/**", "lib/x86/**")
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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

dependencies {
    // yt-dlp + Python + QuickJS para Android (GPL-3.0)
    // https://github.com/yausername/youtubedl-android
    implementation("io.github.junkfood02.youtubedl-android:library:0.18.1")
    // FFmpeg para las descargas: M4A estándar con título, artista y carátula
    implementation("io.github.junkfood02.youtubedl-android:ffmpeg:0.18.1")
}
