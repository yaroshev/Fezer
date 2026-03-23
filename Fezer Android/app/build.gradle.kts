plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

import java.util.Properties
import org.gradle.api.GradleException
import org.gradle.api.tasks.Copy

// ---- Release signing (keystore.properties) ----
val keystorePropsFile = rootProject.file("keystore.properties")
val keystoreProps = Properties().apply {
    if (keystorePropsFile.exists()) {
        keystorePropsFile.inputStream().use { load(it) }
    }
}

android {
    namespace = "me.fezer"
    compileSdk = 36

    defaultConfig {
        applicationId = "me.fezer"
        minSdk = 24
        targetSdk = 36
        versionCode = 5
        versionName = "1.0.4"

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    signingConfigs {
        create("release") {
            if (keystorePropsFile.exists()) {
                val storeFile = keystoreProps.getProperty("storeFile")
                val storePassword = keystoreProps.getProperty("storePassword")
                val keyAlias = keystoreProps.getProperty("keyAlias")
                val keyPassword = keystoreProps.getProperty("keyPassword")
                if (storeFile != null && storePassword != null && keyAlias != null && keyPassword != null) {
                    this.storeFile = rootProject.file(storeFile)
                    this.storePassword = storePassword
                    this.keyAlias = keyAlias
                    this.keyPassword = keyPassword
                }
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    sourceSets {
        getByName("main") {
            // Pull shared assets directly from the sibling `Fezer Assets/` folder.
            // This avoids duplicating binaries in the Android repo while keeping UI consistent.
            assets.srcDirs(
                file("../../Fezer Assets/Fezer Logos"),
                file("../../Fezer Assets/Fezer App Assets"),
                file("../../Fezer Assets/Fezer Socials Assets"),
                file("../../Fezer Assets/App Icons"),
            )

            // Launcher icon is an Android *resource*, not an asset. To keep your icon source-of-truth
            // in `Fezer Assets/`, we copy it into a generated res folder during the build.
            res.srcDir(layout.buildDirectory.dir("generated/fezerLauncherIconRes"))
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
    kotlinOptions {
        jvmTarget = "11"
        freeCompilerArgs += listOf(
            "-opt-in=androidx.compose.material3.ExperimentalMaterial3Api",
        )
    }
}

dependencies {

    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.appcompat)
    implementation(libs.material)

    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.tooling.preview)
    implementation(libs.compose.material3)
    implementation(libs.compose.material.icons.extended)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.runtime.compose)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.androidx.navigation.compose)

    implementation(libs.okhttp)
    implementation(libs.okhttp.logging)
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.androidx.security.crypto)
    implementation(libs.androidx.browser)
    implementation(libs.coil.compose)
    implementation(libs.androidx.camera.core)
    implementation(libs.androidx.camera.camera2)
    implementation(libs.androidx.camera.lifecycle)
    implementation(libs.androidx.camera.view)
    implementation(libs.mlkit.barcode.scanning)
    implementation(libs.zxing.core)

    debugImplementation(libs.compose.ui.tooling)

    testImplementation(libs.junit)
    androidTestImplementation(libs.androidx.junit)
    androidTestImplementation(libs.androidx.espresso.core)
}

// ---- BuildConfig secrets ----
// Supabase keys are expected in `local.properties` (recommended) or environment variables.
// local.properties example:
//   SUPABASE_URL=https://xyzcompany.supabase.co
//   SUPABASE_ANON_KEY=eyJhbGciOi...
val localProps = Properties().apply {
    val propsFile = rootProject.file("local.properties")
    if (propsFile.exists()) {
        propsFile.inputStream().use { stream -> this.load(stream) }
    }
}
fun secret(name: String): String =
    localProps.getProperty(name)?.trim().orEmpty().ifEmpty { System.getenv(name)?.trim().orEmpty() }

val supabaseUrl = secret("SUPABASE_URL")
val supabaseAnonKey = secret("SUPABASE_ANON_KEY")

android.defaultConfig.buildConfigField("String", "SUPABASE_URL", "\"$supabaseUrl\"")
android.defaultConfig.buildConfigField("String", "SUPABASE_ANON_KEY", "\"$supabaseAnonKey\"")

// ---- Generated launcher icon resource (from Fezer Assets) ----
val fezerAppIconSource = file("../../Fezer Assets/App Icons/Fezer App Icon.png")
val fezerGeneratedResDir = layout.buildDirectory.dir("generated/fezerLauncherIconRes/drawable-nodpi")

val syncLauncherIcon = tasks.register("syncLauncherIcon", Copy::class.java) {
    doFirst {
        if (!fezerAppIconSource.exists()) {
            throw GradleException("Missing app icon file: ${fezerAppIconSource.absolutePath}")
        }
    }
    from(fezerAppIconSource)
    into(fezerGeneratedResDir)
    rename { "fezer_app_icon.png" }
}

// ---- Create release keystore (run once: ./gradlew createReleaseKeystore -PstorePassword=xxx -PkeyPassword=xxx) ----
tasks.register("createReleaseKeystore") {
    group = "build"
    description = "Creates fezer-upload.keystore and keystore.properties for release signing"
    doLast {
        val keystoreFile = rootProject.file("fezer-upload.keystore")
        if (keystoreFile.exists()) {
            logger.lifecycle("Keystore already exists: ${keystoreFile.absolutePath}")
            return@doLast
        }
        val storePass = project.findProperty("storePassword")?.toString() ?: System.getenv("KEYSTORE_PASSWORD")
            ?: throw GradleException("Pass -PstorePassword=xxx or set KEYSTORE_PASSWORD env var")
        val keyPass = project.findProperty("keyPassword")?.toString() ?: System.getenv("KEY_PASSWORD") ?: storePass
        project.exec {
            commandLine(
                "keytool", "-genkey", "-v",
                "-keystore", keystoreFile.absolutePath,
                "-alias", "fezer",
                "-keyalg", "RSA",
                "-keysize", "2048",
                "-validity", "10000",
                "-storepass", storePass,
                "-keypass", keyPass,
                "-dname", "CN=Fezer, OU=Mobile, O=Fezer, L=Unknown, ST=Unknown, C=US"
            )
        }
        val propsFile = rootProject.file("keystore.properties")
        propsFile.writeText("""
            storeFile=fezer-upload.keystore
            storePassword=$storePass
            keyAlias=fezer
            keyPassword=$keyPass
        """.trimIndent())
        logger.lifecycle("Created ${keystoreFile.absolutePath} and keystore.properties")
    }
}

tasks.named("preBuild").configure {
    dependsOn(syncLauncherIcon)
    doFirst {
        if (supabaseUrl.isBlank() || supabaseAnonKey.isBlank()) {
            throw GradleException(
                "Supabase is not configured. Add SUPABASE_URL and SUPABASE_ANON_KEY to `local.properties` " +
                    "(or set them as environment variables) before building.",
            )
        }
        // Release builds require keystore
        if (gradle.startParameter.taskNames.any { it.contains("Release") }) {
            val hasStore = keystoreProps.getProperty("storeFile")?.let { rootProject.file(it).exists() } == true
            val hasCreds = listOf("storePassword", "keyAlias", "keyPassword").all { keystoreProps.getProperty(it)?.isNotBlank() == true }
            if (!hasStore || !hasCreds) {
                throw GradleException(
                    "Release signing not configured. Create keystore.properties (see keystore.properties.example) " +
                        "with storeFile, storePassword, keyAlias, keyPassword. Run: ./gradlew createReleaseKeystore"
                )
            }
        }
    }
}