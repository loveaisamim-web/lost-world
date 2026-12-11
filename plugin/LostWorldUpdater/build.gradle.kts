// Top-level build file for the LostWorldUpdater Android plugin.
// Java only (no Kotlin) to keep the build minimal.
// NOTE: pluginManagement / dependencyResolutionManagement MUST live in
// settings.gradle.kts, not here - Gradle only reads them from settings.
// (Fix 2026-12-11: they were here before, so Gradle could not find
// com.android.library 8.13.2 - only the Gradle Plugin Portal was searched.)
plugins {
    id("com.android.library") version "8.13.2" apply false
}
