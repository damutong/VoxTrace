plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.voxtrace.voxtrace"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.voxtrace.voxtrace"
        minSdk = maxOf(24, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // 剥离跨平台插件附带的 Web 专属 WASM / JS 冗余资源（节省 ~17 MB 无压缩资产）
    androidResources {
        ignoreAssetsPatterns += listOf(
            "sherpa_onnx_web",
            "record_web",
            "*.wasm",
        )
    }

    // 开启原生动态库 ZIP 压缩并剔除 Dart FFI 不使用的 C++ 封装库（节省 ~28 MB 安装包体积）
    packaging {
        jniLibs {
            useLegacyPackaging = true
            excludes += setOf(
                "**/libsherpa-onnx-cxx-api.so",
            )
        }
        resources {
            excludes += setOf(
                "DebugProbesKt.bin",
            )
        }
    }

    buildTypes {
        release {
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
