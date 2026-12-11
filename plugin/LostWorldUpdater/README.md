# LostWorldUpdater — Godot 4.2+ v2 Android plugin

Installs a downloaded APK from inside the game (no browser).

## What it does

- `isInstallUnknownAppsAllowed()` — is the per-app "Install unknown apps"
  switch on for LOST WORLD?
- `openInstallPermissionSettings()` — opens the system screen for that switch.
- `installApk(absolutePath)` — hands the APK to Android's installer via
  our own `ApkFileProvider` (`<package>.lostworld.fileprovider`) +
  `ACTION_VIEW`. Returns `"ok"` or `"error: …"`.

Android still shows its own Install confirmation once per update — there
is no fully silent install for sideloaded apps.

## Layout

- `plugin/src/main/java/org/lostworld/updater/LostWorldUpdaterPlugin.java`
  — the plugin init class (extends `GodotPlugin`, methods `@UsedByGodot`).
- `plugin/src/main/java/org/lostworld/updater/ApkFileProvider.java`
  — a tiny `ContentProvider` that serves ONLY files from the app's
  internal `updates/` folder (`user://updates/` in Godot). No androidx
  dependency — the plugin depends only on the Godot library.
- `plugin/src/main/AndroidManifest.xml` — v2 meta-data, the
  `REQUEST_INSTALL_PACKAGES` permission, and the provider declaration.
- `plugin/build.gradle.kts` — Android library, Godot 4.5.0 library dep.

## Building the AAR

```bash
cd game/plugin/LostWorldUpdater
export ANDROID_HOME=/path/to/android-sdk
./gradlew :plugin:assembleRelease
# → plugin/build/outputs/aar/LostWorldUpdater-release.aar
#   (also auto-copied to ../../addons/LostWorldUpdater/bin/release/)
```

Requirements: JDK 17, Android SDK (platform 34 + build-tools 34.0.0),
internet for the Gradle distribution + Maven Central.

## Building the AAR without Gradle (fallback, used in the sandbox VM)

Gradle's daemon cannot run in the sandbox VM (its TCP handshake is
intercepted), so the shipped AAR was built by hand with `aapt2` +
`javac` + `jar` from the same sources — no Gradle needed:

```bash
# 1. Godot library (for javac): download the Godot 4.5.0 AAR from
#    Maven Central and unzip classes.jar out of it.
# 2. Compile the manifest (substitute ${godotPluginName} and
#    ${godotPluginPackageName}; keep ${applicationId} as-is; add
#    package="org.lostworld.updater" for aapt2 only):
aapt2 link -o linked.ap_ -I $ANDROID_HOME/platforms/android-34/android.jar \
  --manifest AndroidManifest.xml --auto-add-overlay
# 3. Compile the Java (UTF-8! the comments contain em-dashes):
javac -encoding UTF-8 -source 17 -target 17 \
  -cp godot-classes.jar:$ANDROID_HOME/platforms/android-34/android.jar \
  -d classes plugin/src/main/java/org/lostworld/updater/*.java
# 4. Pack classes.jar, then the AAR (binary AndroidManifest.xml from
#    linked.ap_ + classes.jar + R.txt + aar-metadata.properties):
jar --create --file classes.jar -C classes .
```

The CI workflow rebuilds the AAR with Gradle from these same sources
and overwrites the prebuilt copy during the build, so the Gradle path
is still exercised on every push.

## How the game uses it

The prebuilt AAR lives in `game/addons/LostWorldUpdater/bin/release/`
with `plugin.cfg` + `export_plugin.gd` (an `EditorExportPlugin` that
returns the AAR for Android exports). The game export MUST use the
Gradle build (`gradle_build/use_gradle_build=true` in export_presets.cfg)
or the plugin is not included in the APK — v2 plugins require Gradle.

GDScript side: `scripts/systems/update_installer.gd` wraps the
`LostWorldUpdater` engine singleton; `scripts/systems/app_updater.gd`
owns the check / download state machine.
