plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.posfrontend"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.example.posfrontend"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        multiDexEnabled = true
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
}

// AGP normally creates write<Variant>AppMetadata and wires it into
// package<Variant>, but a stale Gradle build cache can leave package<Variant>
// expecting app-metadata.properties without regenerating it. Keep that
// dependency explicit and force this tiny file to be rewritten on every build.
tasks.matching { it.name.startsWith("write") && it.name.endsWith("AppMetadata") }.configureEach {
    outputs.upToDateWhen { false }
}

tasks.matching { it.name.startsWith("package") }.configureEach {
    val variant = name.removePrefix("package")
    dependsOn(tasks.matching { it.name == "write${variant}AppMetadata" })
}
