import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The key a release is signed with. Neither the key nor its passwords belong in the
// repository: they come from android/key.properties on your own computer, or from
// environment variables on a build server. The file wins when both are there.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

/** An empty variable counts as none: that is how GitHub passes a secret that is not set. */
fun releaseKey(property: String, variable: String): String? =
    keyProperties.getProperty(property)
        ?: providers.environmentVariable(variable).orNull?.takeIf { it.isNotBlank() }

android {
    namespace = "edu.gulmohar.campus"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "edu.gulmohar.campus"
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

    signingConfigs {
        releaseKey("storeFile", "ANDROID_KEYSTORE_FILE")?.let { path ->
            create("release") {
                storeFile = file(path)
                storePassword = releaseKey("storePassword", "ANDROID_KEYSTORE_PASSWORD")
                keyAlias = releaseKey("keyAlias", "ANDROID_KEY_ALIAS")
                keyPassword = releaseKey("keyPassword", "ANDROID_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Without a key of your own the debug key signs, so that `flutter run --release`
            // works for everybody. Such a file is not for publishing: no store takes it, and a
            // phone does not accept a later version with another key as its update.
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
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
