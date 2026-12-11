package org.lostworld.updater;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.util.Log;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.File;
import java.util.HashSet;
import java.util.Set;

/**
 * LOST WORLD — in-app update installer plugin (Godot 4.2+ v2 plugin).
 *
 * Lets the game download a new APK inside the app and hand it to Android's
 * installer, so the update happens without ever opening a browser.
 *
 * Honest limits (also documented in DEVELOPMENT_STATUS.md):
 * - Android still shows its own Install confirmation screen once per
 *   update. There is no fully silent install for sideloaded apps.
 * - The install only succeeds as an UPDATE (keeping save data) when the
 *   new APK has the SAME package name, the SAME signing keystore, and a
 *   HIGHER version code. Otherwise Android refuses with
 *   INSTALL_FAILED_UPDATE_INCOMPATIBLE.
 * - "Install unknown apps" must be allowed once for LOST WORLD
 *   (Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES). The user grants it.
 */
public class LostWorldUpdaterPlugin extends GodotPlugin {

    public LostWorldUpdaterPlugin(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "LostWorldUpdater";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        return new HashSet<>();
    }

    /**
     * True when Android will let this app trigger an APK install right now.
     * On Android 8+ (API 26) this is the per-app "Install unknown apps"
     * switch. Below API 26 there is no per-app switch, so it is allowed.
     */
    @UsedByGodot
    public boolean isInstallUnknownAppsAllowed() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return true;
        }
        Activity activity = getActivity();
        if (activity == null) {
            return false;
        }
        return activity.getPackageManager().canRequestPackageInstalls();
    }

    /**
     * Opens the system screen where the user allows "Install unknown apps"
     * for LOST WORLD. The user comes back to the game afterwards and taps
     * "I Allowed It" in the update popup.
     */
    @UsedByGodot
    public void openInstallPermissionSettings() {
        Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        try {
            Intent intent = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES);
            intent.setData(Uri.parse("package:" + activity.getPackageName()));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(intent);
        } catch (Exception e) {
            Log.e(getPluginName(), "openInstallPermissionSettings failed", e);
        }
    }

    /**
     * Hands the downloaded APK to Android's installer.
     * Returns "ok" when the installer was started, otherwise a string
     * starting with "error:". The game is backgrounded while the system
     * installer is on screen — that is expected Android behaviour.
     */
    @UsedByGodot
    public String installApk(String apkAbsolutePath) {
        try {
            if (apkAbsolutePath == null || apkAbsolutePath.isEmpty()) {
                return "error: empty APK path";
            }
            File apkFile = new File(apkAbsolutePath);
            if (!apkFile.exists()) {
                return "error: APK file not found: " + apkAbsolutePath;
            }
            Activity activity = getActivity();
            if (activity == null) {
                return "error: no Android activity available";
            }
            String authority = activity.getPackageName() + ".lostworld.fileprovider";
            // ApkFileProvider (same package) serves ONLY files from the
            // app's internal updates/ folder, as content://<authority>/apk/<name>.
            Uri apkUri = Uri.parse("content://" + authority + "/apk/" + apkFile.getName());
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(apkUri, "application/vnd.android.package-archive");
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(intent);
            return "ok";
        } catch (Exception e) {
            Log.e(getPluginName(), "installApk failed", e);
            String message = e.getMessage();
            return "error: " + (message != null ? message : e.toString());
        }
    }
}
