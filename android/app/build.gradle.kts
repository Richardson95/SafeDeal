plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.safedeal.safedeal"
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
        applicationId = "com.safedeal.safedeal"

        // API 23 (Android 6.0) is a hard security floor, for two reasons:
        //  * flutter_secure_storage's EncryptedSharedPreferences backend needs
        //    it — below 23 it silently degrades to plain SharedPreferences,
        //    i.e. refresh tokens sitting in cleartext on disk;
        //  * local_auth's BiometricPrompt needs it.
        //
        // Flutter's own default is currently higher (24), so this normally
        // resolves to that. Taking the max rather than hardcoding 23 means we
        // ride Flutter's floor upward but can never sink below ours, even if a
        // future `flutter create` migration rewrites this line — which is
        // exactly what happened once already.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO(safedeal): replace with a real upload key before shipping.
            // Signing with debug keys so `flutter run --release` works locally.
            signingConfig = signingConfigs.getByName("debug")

            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}
