import java.security.MessageDigest
import java.util.Base64
import groovy.json.JsonSlurper
import groovy.json.JsonOutput

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The default remains unflavored Stable for the inherited F-Droid recipe.
// Channel selection is explicit; Git branch names never affect build inputs.
val maiaChannel = providers.gradleProperty("mobileMaiaChannel").orNull ?: "stable"
require(maiaChannel in setOf("stable", "preview", "dev")) { "Unknown Mobile Maia channel: $maiaChannel" }
val channelFile = rootProject.file("../tool/build_channels.json")
val channels = JsonSlurper().parse(channelFile) as Map<*, *>
val channelConfig = channels[maiaChannel] as Map<*, *>
val dartDefines = (providers.gradleProperty("dart-defines").orNull ?: "")
    .split(',').filter { it.isNotEmpty() }.map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
val dartChannel = dartDefines.firstOrNull { it.startsWith("MOBILE_MAIA_CHANNEL=") }?.substringAfter('=')
require(if (maiaChannel == "stable") dartChannel in listOf(null, "", "stable") else dartChannel == maiaChannel) {
    "Dart and Android channels disagree; use tool/build_android_release.sh --channel $maiaChannel."
}
val modelAsset = channelConfig["model_asset"] as String
val modelBytes = (channelConfig["model_bytes"] as Number).toLong()
val modelSha256 = channelConfig["model_sha256"] as String

val releaseKeystorePath = System.getenv("MOBILE_MAIA_KEYSTORE")
val releaseStorePassword = System.getenv("MOBILE_MAIA_STORE_PASSWORD")
val releaseKeyPassword = System.getenv("MOBILE_MAIA_KEY_PASSWORD")
val releaseSigningValues = listOf(
    releaseKeystorePath,
    releaseStorePassword,
    releaseKeyPassword,
)

require(releaseSigningValues.all { it == null } || releaseSigningValues.all { it != null }) {
    "Set MOBILE_MAIA_KEYSTORE, MOBILE_MAIA_STORE_PASSWORD, and " +
        "MOBILE_MAIA_KEY_PASSWORD together."
}

require(maiaChannel != "dev" || releaseSigningValues.all { it == null }) {
    "Dev builds must not use production signing credentials; sign the unsigned APK with the existing Dev key."
}

// Includes the ARM32 tensor-attribute alignment fix (microsoft/onnxruntime#27312).
val maiaRuntimeVersion = "1.25.1"

dependencies {
    implementation("com.microsoft.onnxruntime:onnxruntime-android:$maiaRuntimeVersion")
    // AGP resolves AndroidTest consistently with the debug app. Flutter's
    // integration_test plugin also supplies AndroidX Test to that app, so both
    // APKs must select the same runner/JUnit dependencies. Keep release unchanged.
    listOf("debugImplementation", "androidTestImplementation").forEach { configuration ->
        add(configuration, "androidx.test.ext:junit:1.2.1")
        add(configuration, "androidx.test:runner:1.6.2")
    }
}

android {
    namespace = "com.dash1971.maia_chess"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    buildFeatures {
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.dash1971.maia_chess"
        // Unflavored Stable keeps the canonical F-Droid build command.
        // The shared native transport gates experimental boards on this value.
        buildConfigField("String", "FLAVOR", "\"stable\"")
        buildConfigField("String", "MAIA_RUNTIME_VERSION", "\"$maiaRuntimeVersion\"")
        buildConfigField("String", "MAIA_MODEL_ASSET", "\"flutter_assets/assets/models/maia3-79m.onnx\"")
        buildConfigField("String", "MAIA_MODEL_FILE", "\"maia3-79m-3454b03a-sha256.onnx\"")
        buildConfigField("long", "MAIA_MODEL_BYTES", "316034244L")
        buildConfigField("String", "MAIA_MODEL_SHA256", "\"3454b03ae78baa64a87b345fdb1a457265d912caec531039b074f07eda0d8010\"")
        manifestPlaceholders["maiaAppLabel"] = channelConfig["label"] as String
        manifestPlaceholders["maiaAppIcon"] = channelConfig["icon"] as String
        manifestPlaceholders["maiaAppRoundIcon"] = channelConfig["round_icon"] as String
        if (maiaChannel != "stable") {
            applicationId = channelConfig["package"] as String
            buildConfigField("String", "FLAVOR", "\"$maiaChannel\"")
            buildConfigField("String", "MAIA_MODEL_ASSET", "\"flutter_assets/$modelAsset\"")
            buildConfigField("String", "MAIA_MODEL_FILE", "\"${channelConfig["model_file"]}\"")
            buildConfigField("long", "MAIA_MODEL_BYTES", "${modelBytes}L")
            buildConfigField("String", "MAIA_MODEL_SHA256", "\"$modelSha256\"")
        }
        val arm64Only = providers.gradleProperty("mobileMaiaArm64Only").orNull == "true"
        require(!arm64Only || maiaChannel == "dev") { "ARM64-only builds are restricted to Dev." }
        if (arm64Only) ndk { abiFilters += "arm64-v8a" }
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
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    signingConfigs {
        if (releaseKeystorePath != null) {
            create("mobileMaiaRelease") {
                storeFile = file(releaseKeystorePath)
                storePassword = releaseStorePassword
                keyAlias = "mobile-maia"
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // F-Droid can build an unsigned release when signing credentials are
            // absent. Official Mobile Maia releases provide all three variables.
            signingConfig = signingConfigs.findByName("mobileMaiaRelease")
            // Remove unused Java/Kotlin bytecode, including Flutter's dormant
            // deferred-component bridge. JNI/reflection-sensitive ONNX classes
            // remain protected by the explicit rules in proguard-rules.pro.
            isMinifyEnabled = true
            isShrinkResources = false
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

// Fail before Flutter copies assets: GitHub ZIP downloads and incomplete LFS
// clones otherwise produce an installable APK with a tiny text pointer as Maia.
val verifyMaiaModel by tasks.registering {
    val model = rootProject.file("../$modelAsset")
    inputs.file(model)
    inputs.file(channelFile)
    doLast {
        require(model.isFile && model.length() == modelBytes) {
            "Maia model missing or wrong size. Run git lfs install && git lfs pull."
        }
        val digest = MessageDigest.getInstance("SHA-256")
        model.inputStream().buffered().use { stream ->
            val buffer = ByteArray(1024 * 1024)
            while (true) {
                val count = stream.read(buffer)
                if (count < 0) break
                digest.update(buffer, 0, count)
            }
        }
        val sha256 = digest.digest().joinToString("") { "%02x".format(it) }
        require(sha256 == modelSha256) {
            "Maia model SHA-256 mismatch. Restore the pinned Git LFS object."
        }
    }
}
tasks.matching { it.name == "preBuild" || it.name.startsWith("compileFlutterBuild") }.configureEach {
    dependsOn(verifyMaiaModel)
}

// Configuration-only audit used by CI; no model materialization or compilation.
tasks.register("printMaiaChannel") {
    doLast {
        val config = android.defaultConfig
        println("MAIA_CHANNEL=" + JsonOutput.toJson(mapOf(
            "channel" to config.buildConfigFields["FLAVOR"]!!.value.trim('"'),
            "package" to config.applicationId,
            "label" to config.manifestPlaceholders["maiaAppLabel"],
            "icon" to config.manifestPlaceholders["maiaAppIcon"],
            "round_icon" to config.manifestPlaceholders["maiaAppRoundIcon"],
            "model_sha256" to config.buildConfigFields["MAIA_MODEL_SHA256"]!!.value.trim('"'),
        )))
    }
}
