import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The signing key lives outside the project so it can never be committed.
val signing = Properties().apply {
    val f = file("${System.getProperty("user.home")}/.gymgen-signing/key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "app.gymgen"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    // Android lint crashes inside image_picker's own sources (a lint bug, not
    // ours). Dart analysis and the tests in tool/build_demo.sh still run.
    lint {
        checkReleaseBuilds = false
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "app.gymgen"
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
        if (signing.containsKey("storeFile")) {
            create("release") {
                storeFile = file(signing.getProperty("storeFile"))
                storePassword = signing.getProperty("storePassword")
                keyAlias = signing.getProperty("keyAlias")
                keyPassword = signing.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Never falls back to the debug key: without the real one the APK is unsigned and cannot be installed.
            signingConfig = signingConfigs.findByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

// The release Dart code is built for 64-bit ARM only, so the face and barcode
// libraries' x86_64 and 32-bit copies (about 23 MB) could never run there.
// Debug builds keep them for emulators.
androidComponents {
    onVariants(selector().withBuildType("release")) { v ->
        v.packaging.jniLibs.excludes.addAll(listOf("lib/x86_64/**", "lib/x86/**", "lib/armeabi-v7a/**"))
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
