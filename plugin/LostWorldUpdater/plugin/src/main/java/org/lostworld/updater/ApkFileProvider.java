package org.lostworld.updater;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.net.Uri;
import android.os.ParcelFileDescriptor;

import java.io.File;
import java.io.FileNotFoundException;
import java.util.List;

/**
 * Minimal ContentProvider that serves ONLY files from the app's internal
 * updates/ folder (user://updates/ in Godot, i.e. getFilesDir()/updates).
 *
 * This replaces androidx FileProvider on purpose: the plugin then has ZERO
 * external dependencies — only the Godot library and the Android SDK.
 * (The sandbox VM cannot download androidx from Maven Central, and the
 * plugin does not need a full library for one file.)
 *
 * URI shape handed to Android's installer:
 *   content://<package>.lostworld.fileprovider/apk/lost-world-release.apk
 * The installer opens it read-only through openFile(); nothing else is
 * served — path traversal ("..", "/", subfolders) is rejected.
 */
public class ApkFileProvider extends ContentProvider {

    private static final String APK_MIME = "application/vnd.android.package-archive";

    @Override
    public boolean onCreate() {
        return true;
    }

    @Override
    public String getType(Uri uri) {
        return APK_MIME;
    }

    @Override
    public ParcelFileDescriptor openFile(Uri uri, String mode) throws FileNotFoundException {
        // The installer only ever reads the APK.
        if (!"r".equals(mode)) {
            throw new FileNotFoundException("read-only provider: " + uri);
        }
        // Require exactly "apk/<filename>" — nothing else is served.
        List<String> segments = uri.getPathSegments();
        if (segments == null || segments.size() != 2 || !"apk".equals(segments.get(0))) {
            throw new FileNotFoundException("invalid APK URI: " + uri);
        }
        String name = segments.get(1);
        if (name == null || name.isEmpty() || name.contains("..")) {
            throw new FileNotFoundException("invalid APK URI: " + uri);
        }
        Context ctx = getContext();
        if (ctx == null) {
            throw new FileNotFoundException("no context for: " + uri);
        }
        File file = new File(new File(ctx.getFilesDir(), "updates"), name);
        if (!file.isFile()) {
            throw new FileNotFoundException("APK not found: " + uri);
        }
        return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY);
    }

    // The installer never uses these; refuse them.
    @Override
    public Cursor query(Uri uri, String[] projection, String selection, String[] selectionArgs, String sortOrder) {
        return null;
    }

    @Override
    public Uri insert(Uri uri, ContentValues values) {
        throw new UnsupportedOperationException("read-only provider");
    }

    @Override
    public int delete(Uri uri, String selection, String[] selectionArgs) {
        throw new UnsupportedOperationException("read-only provider");
    }

    @Override
    public int update(Uri uri, ContentValues values, String selection, String[] selectionArgs) {
        throw new UnsupportedOperationException("read-only provider");
    }
}
