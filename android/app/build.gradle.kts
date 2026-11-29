import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_17
    }
}

val androidSdk = 37

android {
    namespace = "com.juanjuan.app"
    compileSdk = androidSdk

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.juanjuan.app"
        // The photos of notes are read with ImageDecoder (28+).
        minSdk = 28
        targetSdk = androidSdk
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // The app ships one APK; every current ARM phone is arm64. Dropping
        // other ABIs also keeps plugin-bundled native libraries (which
        // --target-platform does not filter) out of the package.
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    buildTypes {
        release {
            // R8 removes the Java/Kotlin code of plugins and AndroidX
            // support libraries the app never reaches.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // The app is Chinese only: the libraries' strings in other languages go.
    androidResources {
        localeFilters += listOf("zh", "en")
    }

    packaging {
        // Stored compressed, the code takes half the room in the APK.
        dex {
            useLegacyPackaging = true
        }
        resources {
            excludes += setOf(
                "kotlin/**",
                "META-INF/*.version",
                "META-INF/**/LICENSE.txt",
                "DebugProbesKt.bin",
            )
        }
        jniLibs {
            // Store the .so files compressed, which keeps the APK at ~10MB.
            // Android extracts them on install; that second copy is why the
            // installed footprint is larger than the APK.
            useLegacyPackaging = true
            // shared_preferences' DataStore ships a few-KB counter library
            // for every ABI; drop the ones the app cannot run, so the
            // manifest does not advertise 32-bit or x86 support.
            excludes += setOf("lib/armeabi-v7a/**", "lib/x86_64/**")
        }
    }
}

flutter {
    source = "../.."
}
