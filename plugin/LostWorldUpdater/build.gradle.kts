// Top-level build file for the LostWorldUpdater Android plugin.
// Java only (no Kotlin) to keep the build minimal.
plugins {
    id("com.android.library") version "8.13.2" apply false
}

pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}
