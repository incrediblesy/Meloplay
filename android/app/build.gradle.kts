import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
val requireReleaseSigning =
    (project.findProperty("requireReleaseSigning")?.toString()?.equals("true", ignoreCase = true) == true) ||
        (System.getenv("REQUIRE_RELEASE_SIGNING")?.equals("true", ignoreCase = true) == true)
val allowDebugReleaseSigning =
    project.findProperty("allowDebugReleaseSigning")?.toString()?.equals("true", ignoreCase = true) == true

fun hasCompleteReleaseSigning(): Boolean {
    if (!keystorePropertiesFile.exists()) return false
    val requiredKeys = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
    if (requiredKeys.any { keystoreProperties.getProperty(it).isNullOrBlank() }) return false
    val storePath = keystoreProperties.getProperty("storeFile")
    return file(storePath).exists()
}

if (requireReleaseSigning && !hasCompleteReleaseSigning()) {
    throw GradleException(
        "Official release signing is required (requireReleaseSigning=true), " +
            "but android/key.properties or the keystore file is missing/incomplete.",
    )
}

android {
    namespace = "com.sy.meloplay"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.sy.meloplay"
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
        if (keystorePropertiesFile.exists()) {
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
            signingConfig = when {
                hasCompleteReleaseSigning() -> signingConfigs.getByName("release")
                allowDebugReleaseSigning -> signingConfigs.getByName("debug")
                else -> null
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

dependencies {
    testImplementation("junit:junit:4.13.2")
}

// Fail closed only when a release variant is actually part of the task graph,
// so local debug builds/tests still work without production signing material.
gradle.taskGraph.whenReady {
    val buildingRelease = allTasks.any { task ->
        task.name.contains("Release", ignoreCase = true)
    }
    if (buildingRelease && !hasCompleteReleaseSigning() && !allowDebugReleaseSigning) {
        throw GradleException(
            "Official release signing is missing or incomplete (android/key.properties " +
                "and keystore are required). Refusing to fall back to debug signing for a " +
                "release build. Pass -PallowDebugReleaseSigning=true to explicitly opt in " +
                "to debug signing for a non-official release build.",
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
