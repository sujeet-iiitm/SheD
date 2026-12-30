import groovy.json.JsonSlurper

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.shed.shed_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.shed.shed_app"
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
    }

    // Lets Firebase start natively, so notifications work while the app is closed.
    // These are the values the google-services plugin would generate.
    buildFeatures.resValues = true
    val firebaseFile = rootProject.file("../firebase.json")
    if (firebaseFile.exists()) {
        val firebase = JsonSlurper().parse(firebaseFile) as Map<*, *>
        for ((resource, key) in mapOf(
            "google_app_id" to "FIREBASE_ANDROID_APP_ID",
            "google_api_key" to "FIREBASE_ANDROID_API_KEY",
            "gcm_defaultSenderId" to "FIREBASE_MESSAGING_SENDER_ID",
            "project_id" to "FIREBASE_PROJECT_ID",
        )) {
            defaultConfig.resValue("string", resource, firebase[key] as? String ?: "")
        }
    }

    // Android's release lint crashes on JDK 17 (it calls List.removeLast, added in JDK 21).
    lint.checkReleaseBuilds = false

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
