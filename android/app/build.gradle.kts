plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.tlio"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.tlio"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // GitHub Actions signs release APKs with the Tlio key (secrets
    // TLIO_KEYSTORE_B64 / TLIO_KEYSTORE_PASSWORD, see
    // .github/workflows/release-apk.yml), so every build installs over the
    // previous one. Local builds without that key keep the debug key.
    val releaseKeystore = System.getenv("TLIO_KEYSTORE")
    signingConfigs {
        if (releaseKeystore != null) {
            create("tlio") {
                storeFile = file(releaseKeystore)
                storePassword = System.getenv("TLIO_KEYSTORE_PASSWORD")
                keyAlias = "tlio"
                keyPassword = System.getenv("TLIO_KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (releaseKeystore != null) {
                signingConfigs.getByName("tlio")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}
