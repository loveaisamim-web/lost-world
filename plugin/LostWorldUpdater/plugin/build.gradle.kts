plugins {
    id("com.android.library")
}

// LOST WORLD in-app update installer plugin (Godot 4.2+ v2 architecture).
// Java only. Depends on the Godot Android library for the exact engine
// version this game is built with (Godot 4.5.0 stable).

val pluginName = "LostWorldUpdater"
val pluginPackageName = "org.lostworld.updater"

android {
    namespace = pluginPackageName
    compileSdk = 34

    buildFeatures {
        buildConfig = true
    }

    defaultConfig {
        minSdk = 24

        manifestPlaceholders["godotPluginName"] = pluginName
        manifestPlaceholders["godotPluginPackageName"] = pluginPackageName
        buildConfigField("String", "GODOT_PLUGIN_NAME", "\"${pluginName}\"")
        setProperty("archivesBaseName", pluginName)
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

dependencies {
    // Only the Godot library. The APK file sharing uses our own
    // ApkFileProvider (no androidx dependency) on purpose.
    implementation("org.godotengine:godot:4.5.0.stable")
}

// Copy the built AAR into the game's addons directory, where the
// EditorExportPlugin (addons/LostWorldUpdater/export_plugin.gd) picks it up.
val copyReleaseAARToAddons by tasks.registering(Copy::class) {
    description = "Copies the release AAR to the game's addons directory"
    from("build/outputs/aar")
    include("$pluginName-release.aar")
    into("../../addons/$pluginName/bin/release")
}

// FIX 2026-12-11: assembleRelease does NOT exist yet at configuration
// time - the Android plugin creates variant tasks only after evaluation.
// Looking it up directly fails with "Task with name 'assembleRelease'
// not found in project ':plugin'". Defer the lookup until afterEvaluate.
afterEvaluate {
    tasks.named("assembleRelease").configure {
        finalizedBy(copyReleaseAARToAddons)
    }
}
