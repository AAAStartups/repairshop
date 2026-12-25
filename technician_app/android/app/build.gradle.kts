import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// --- Release signing: FAIL CLOSED (security audit #22) ---
// Debug builds never need key.properties. Release packaging tasks refuse to
// run without a complete key.properties AND an existing keystore file, so a
// release APK/AAB can never silently fall back to debug signing.
val requiredSigningKeys = listOf("storePassword", "keyPassword", "keyAlias", "storeFile")
val missingSigningKeys = if (keystorePropertiesFile.exists()) {
    requiredSigningKeys.filter { keystoreProperties.getProperty(it).isNullOrBlank() }
} else {
    requiredSigningKeys
}
val releaseStoreFile = keystoreProperties.getProperty("storeFile")
    ?.takeIf { it.isNotBlank() }
    ?.let { file(it) }
val hasReleaseSigning = keystorePropertiesFile.exists() &&
    missingSigningKeys.isEmpty() &&
    releaseStoreFile?.exists() == true

gradle.taskGraph.whenReady { graph ->
    val releasePackagingTasks = setOf(
        "assembleRelease", "bundleRelease", "packageRelease",
        "packageReleaseBundle", "signReleaseBundle", "installRelease",
    )
    val releaseRequested = graph.allTasks.any { it.name in releasePackagingTasks }
    if (releaseRequested && !hasReleaseSigning) {
        val detail = if (missingSigningKeys.isEmpty()) {
            "key.properties is complete but no keystore file exists at the storeFile path"
        } else {
            "missing/blank keys: " + missingSigningKeys.joinToString(", ")
        }
        throw GradleException(
            "Fixilex Technician release signing is not configured, so this release build was stopped " +
                "(there is NO debug-signing fallback). Create android/key.properties from " +
                "android/key.properties.example in this app, point storeFile at your upload " +
                "keystore OUTSIDE this repo and outside OneDrive (forward slashes in the " +
                "path), and make sure that file exists. Problem: " + detail + ". " +
                "Debug builds do not need this. See SECURITY_RELEASE_CHECKLIST.md."
        )
    }
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.quickfix.quickfix_technician"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Fixilex Technician application ID. Namespace/MainActivity package stay internal for now.
        applicationId = "in.fixilex.technician"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Fail-closed: signingConfig stays unset without key.properties +
            // keystore, and the task-graph guard above stops release packaging
            // with guidance. Never fall back to the debug key for release.
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
            // R8 code/resource shrinking (security audit #32). MUST be
            // smoke-tested on a real device before Play Store upload; keep the
            // R8 mapping file (build/app/outputs/mapping/release/mapping.txt)
            // so crash stack traces can be de-obfuscated.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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
