import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    // Not applied: it only raises the Kotlin version built into AGP.
    alias(libs.plugins.kotlin.android) apply false
    alias(libs.plugins.compose.compiler)
    alias(libs.plugins.roborazzi)
}

val phone = file("../app/android")
val fixtures = file("../app/test/fixtures")

// Both apps need the same key to be able to talk to each other.
val keyProperties = Properties().apply {
    phone.resolve("key.properties").takeIf { it.exists() }?.inputStream()?.use { load(it) }
}

android {
    namespace = "one.jiri.easydict"
    compileSdk = 37

    defaultConfig {
        applicationId = "one.jiri.easydict"
        minSdk = 36
        targetSdk = 36
        versionCode = 1
        versionName = "1.0.0"
    }

    sourceSets {
        getByName("main").kotlin.directories += "$phone/app/src/main/kotlin/one/jiri/easydict/api"
        getByName("test").kotlin.directories += "$phone/app/src/test/kotlin/one/jiri/easydict/api"
    }

    signingConfigs {
        if (keyProperties.isNotEmpty()) {
            create("release") {
                storeFile = phone.resolve(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }

    buildFeatures {
        compose = true
    }

    androidResources {
        localeFilters += listOf("en", "cs")
    }

    testOptions {
        unitTests.isIncludeAndroidResources = true
    }
}

tasks.named("preBuild") {
    // A missing link target would only leave the dictionary out of the APK.
    val dictionary = file("../app/assets/dictionary/easydict.sqlite")
    doFirst { check(dictionary.exists()) { "Run app/tool/build_dictionary.sh first" } }
}

val testDictionary = layout.buildDirectory.file("test-dictionary.sqlite")
val buildTestDictionary = tasks.register<Exec>("buildTestDictionary") {
    val builder = file("../data/tools/build_db.py")
    inputs.files(fileTree("../data") { include("tools/*.py", "frequency/**") }, fixtures)
    outputs.file(testDictionary)
    commandLine(
        "python3", builder, testDictionary.get().asFile,
        "--en-cs", "$fixtures/lookup/en-cs.txt",
        "--english-forms", "$fixtures/lookup/en-forms.tsv",
        "--wiktionary", "$fixtures/lookup/cs-forms.tsv",
        "--hunspell-dir", "$fixtures/hunspell",
    )
}

tasks.withType<Test>().configureEach {
    // Gradle does not notice changes of files named only in the environment.
    inputs.files(buildTestDictionary, fixtures)
    environment("LOOKUP_DATABASE", testDictionary.get().asFile)
    environment("LOOKUP_CASES", "$fixtures/lookup/cases.json")
}

dependencies {
    implementation(libs.activity.compose)
    implementation(libs.wear.compose.foundation)
    implementation(libs.wear.compose.material3)
    implementation(libs.tiles)
    implementation(libs.protolayout.material3)

    testImplementation(libs.junit)
    testImplementation(libs.json)
    testImplementation(libs.sqlite.jdbc)
    testImplementation(libs.robolectric)
    testImplementation(libs.roborazzi)
    testImplementation(libs.compose.ui.test.junit4)
    testImplementation(libs.tiles.testing)
    debugImplementation(libs.compose.ui.test.manifest)
    // Only for tests, but as a test dependency its resources would be missing.
    debugImplementation(libs.tiles.renderer)
}
