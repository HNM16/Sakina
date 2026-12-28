import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The app's id in the shop and on the phone. This is the one place it is
// written for Android. The Kotlin package (tj.sakina) is separate from it and
// does not change with it.
val sakinaId = "tj.sakina.app"

// Flutter passes the entry point as the Gradle property `target`. A build of
// lib/main_demo.dart is the trial app: its own id, name and icon, so that it
// lives beside the real app and can never be taken for it.
val entryPoint = project.findProperty("target")?.toString() ?: "lib/main.dart"
val isDemo = File(entryPoint).name == "main_demo.dart"

// ------------------------------------------------------------------ signing --
// The keys are never in the repository. Each value is read from the
// environment, or else from a properties file that holds the same names:
// SAKINA_KEY_PROPERTIES, by default ~/.sakina/key.properties.
val keyFile = File(
    System.getenv("SAKINA_KEY_PROPERTIES")
        ?: "${System.getProperty("user.home")}/.sakina/key.properties",
)
val keyProperties = Properties().apply {
    if (keyFile.isFile) keyFile.inputStream().use { load(it) }
}

fun keyValue(name: String): String? =
    (System.getenv(name) ?: keyProperties.getProperty(name))?.takeIf { it.isNotBlank() }

val keyPrefix = if (isDemo) "SAKINA_DEMO" else "SAKINA"
val keyNames = listOf("KEYSTORE", "KEYSTORE_PASSWORD", "KEY_ALIAS", "KEY_PASSWORD")
    .map { "${keyPrefix}_$it" }
val missingKeyNames = keyNames.filter { keyValue(it) == null }
// Set by `pnpm build:android --throwaway-key`.
val throwawayKey = System.getenv("SAKINA_THROWAWAY_KEY") == "1"
// The trial app takes its own key when one is named, and the debug key if not.
val ownKey =
    if (isDemo) keyValue("SAKINA_DEMO_KEYSTORE") != null
    else !throwawayKey && missingKeyNames.isEmpty()

android {
    namespace = "tj.sakina"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications needs java.time on older phones.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = if (isDemo) "$sakinaId.demo" else sakinaId
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // From pubspec.yaml, the same for the bundle and for each APK: see
        // force-version-code-ignoring-abi in gradle.properties.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Name and icon live in one of two folders, never both.
    sourceSets {
        getByName("main") {
            res.srcDir(if (isDemo) "src/demo/res" else "src/real/res")
        }
    }

    signingConfigs {
        if (ownKey && missingKeyNames.isEmpty()) {
            create("sakina") {
                storeFile = file(keyValue("${keyPrefix}_KEYSTORE")!!)
                storePassword = keyValue("${keyPrefix}_KEYSTORE_PASSWORD")
                keyAlias = keyValue("${keyPrefix}_KEY_ALIAS")
                keyPassword = keyValue("${keyPrefix}_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                signingConfigs.findByName("sakina") ?: signingConfigs.getByName("debug")
        }
    }
}

// A release of the real app without its key stops before anything is built,
// and so does a trial build whose named key is only half described.
gradle.taskGraph.whenReady {
    val releasing = allTasks.any {
        it.project == project && it.name in setOf("preReleaseBuild", "packageRelease", "bundleRelease")
    }
    if (!releasing || missingKeyNames.isEmpty()) return@whenReady
    if (!isDemo && !throwawayKey) {
        throw GradleException(
            "Sakina: a release of the real app needs its signing key. Set " +
                "${missingKeyNames.joinToString()} in the environment or in ${keyFile.path}. " +
                "For a build to try on your own phone, run `pnpm build:android --throwaway-key`.",
        )
    }
    if (isDemo && ownKey) {
        throw GradleException(
            "Sakina: SAKINA_DEMO_KEYSTORE is set, so ${missingKeyNames.joinToString()} " +
                "must be set too.",
        )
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
    // FileProvider, to hand a downloaded file to another app, and the
    // edge-to-edge window. Flutter's plugins already bring this library.
    implementation("androidx.core:core:1.16.0")
    // Reads the QR code in a camera frame on the phone itself (QrCamera.kt).
    // Apache 2.0, plain Java, no service of anybody's.
    implementation("com.google.zxing:core:3.5.4")
}

// The trial app has no notifications, and the file names the real app's id.
if (!isDemo && file("google-services.json").isFile) {
    apply(plugin = "com.google.gms.google-services")
}
