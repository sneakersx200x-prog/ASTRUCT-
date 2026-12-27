import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The release key is not in this repository: a key anyone can download is a key
// anyone can sign a fake update with. It is written to android/key.properties by
// whoever builds a release, from the keystore they hold, and it is the same key
// the app already installed on his phone was signed with - a different one
// installs over nothing. The build workflow checks the certificate against
// deck/lib/release_identity.dart before it builds, and refuses to publish a file
// it did not sign.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}


android {
    namespace = "com.example.rc_design_suite_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.rc_design_suite_app"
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

        // One ABI: his phone, and every phone made since about 2016. Flutter's
        // default build carries the arm32 and x86_64 engines as well, which is
        // about 8 MB of metered data for code the phone will never run.
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    // The plugin puts the other engines back after the filter above, so the
    // folders are kept out of the package itself.
    packaging {
        jniLibs {
            excludes += setOf("lib/armeabi-v7a/**", "lib/x86/**", "lib/x86_64/**")
        }
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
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
            // No key here is not a build failure: the file still compiles, and
            // the build workflow refuses to publish it as an update. It is said
            // out loud because an unsigned APK installs over nothing, and the
            // only symptom is the installer's "app not installed" on the phone.
            if (!keystorePropertiesFile.exists()) {
                logger.warn(
                    "android/key.properties is missing: this release APK is " +
                        "UNSIGNED and cannot install over the app already on " +
                        "the phone. It is not published as an update.",
                )
            }
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                null
            }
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
