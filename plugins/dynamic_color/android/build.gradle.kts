// Built inside the app's Gradle build, which supplies the Android plugin, the
// repositories, Kotlin (AGP's built-in Kotlin) and its JVM target.
group = "io.material.plugins.dynamic_color"
version = "1.0-SNAPSHOT"

plugins {
    id("com.android.library")
}

android {
    namespace = "io.material.plugins.dynamic_color"
    compileSdk = flutter.compileSdkVersion

    defaultConfig {
        minSdk = 24
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    dependencies {
        implementation("com.google.android.material:material:1.7.0")
    }
}
