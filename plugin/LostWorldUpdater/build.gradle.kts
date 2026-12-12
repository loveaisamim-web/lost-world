// Top-level build file for the LostWorldUpdater Android plugin.
// Java only (no Kotlin) to keep the build minimal.
// NOTE: pluginManagement / dependencyResolutionManagement MUST live in
// settings.gradle.kts, not here - Gradle only reads them from settings.
// (Fix 2026-12-11: they were here before, so Gradle could not find
// com.android.library - only the Gradle Plugin Portal was searched.)
// AGP 8.6.1 + Gradle 8.11.1 on purpose (fix 2026-12-12): this is the
// SAME toolchain the Godot Android template uses for the app build
// (android/build/config.gradle pins androidGradlePlugin 8.6.1, wrapper
// 8.11.1). Building the plugin AAR with a newer AGP (8.13.2) than the
// app build is an unneeded variable — one toolchain, one behaviour.
plugins {
    id("com.android.library") version "8.6.1" apply false
}
