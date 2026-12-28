import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// AdMob application id for the manifest placeholder. The real id arrives from
// CI (ADMOB_APP_ID_ANDROID); the Google test app id is only the fallback so a
// proof build can start the SDK. Store builds inject the real id, and the Dart
// side still refuses to request an ad unless the unit ids are real too.
// A proof build may carry Google's sample app id, and a release build can never
// be a proof build: the task name is the last word, whatever the environment says.
// AdMob application id for the manifest placeholder. The real id arrives from CI
// (ADMOB_APP_ID_ANDROID); Google's test publisher is the fallback so the SDK can
// initialise at all.
//
// This used to resolve to an empty string when no real id was supplied, and an
// empty id does not mean "no ads": the Ads SDK throws inside
// MobileAdsInitProvider while the process starts, so a build with no AdMob app
// record installed, opened and closed - the same symptom as the R8 launch crash,
// from a different cause. An optional SDK whose configuration is missing must
// degrade to no ads, never to a dead process. The Dart side still refuses to
// request an ad unless the unit ids are real, so a build that falls back here
// shows nothing and earns nothing, and a real id restores ads with no other
// change.
val admobRealId: String? =
    (System.getenv("ADMOB_APP_ID_ANDROID")
        ?: (project.findProperty("ADMOB_APP_ID_ANDROID") as String?))
        ?.trim()
        ?.takeIf { it.startsWith("ca-app-pub-") && !it.startsWith("ca-app-pub-3940256099942544") }
val admobAppId: String = admobRealId ?: "ca-app-pub-3940256099942544~3347511713"

if (admobRealId == null) {
    val admobMessage = listOf(
        "==============================================================",
        "ADMOB: this build has no real AdMob application id.",
        "  The SDK initialises against Google's test publisher so the",
        "  process can start; no ad is requested and nothing is earned.",
        "  Set ADMOB_APP_ID_ANDROID to this app's app id from AdMob.",
        "  Pass -PrequireAdmobAppId=true to make this a build failure.",
        "==============================================================",
    ).joinToString("\n")
    if ((project.findProperty("requireAdmobAppId") as String?) == "true") {
        throw GradleException(admobMessage)
    }
    logger.warn(admobMessage)
} else {
    logger.lifecycle("ADMOB: application id $admobAppId")
}

// The release key comes from CI secrets, written to key.properties. The workflow
// writes the file even when the secrets are empty, so existence is not enough:
// sign with it only when it carries real values.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
val hasReleaseKey = keystorePropertiesFile.exists() &&
    !keystoreProperties.getProperty("storePassword").isNullOrBlank() &&
    !keystoreProperties.getProperty("keyAlias").isNullOrBlank()

android {
    namespace = "com.roidnet.vocabnotebook"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.roidnet.vocabnotebook"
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
        manifestPlaceholders["admobAppId"] = admobAppId
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            // The release key comes from CI secrets. A test build with no key
            // still signs with the debug key; a store upload never can, because
            // the workflow fails when the key is missing.
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // R8 runs on release builds and keeps a class without keeping its
            // constructor. WorkManager, which google_mobile_ads pulls in, builds its
            // Room database by reflection on WorkDatabase_Impl's no-arg constructor,
            // so without this file the app dies during provider startup before any
            // Dart code runs. The rule itself is in proguard-rules.pro.
            proguardFile("proguard-rules.pro")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
