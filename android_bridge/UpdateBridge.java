package org.creatures.update;

import android.app.Activity;
import android.app.DownloadManager;
import android.content.Context;
import android.content.Intent;
import android.content.ClipData;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.provider.Settings;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.security.MessageDigest;
import java.util.concurrent.ConcurrentHashMap;

/** Small Android-only bridge. The APK remains in this app's external files area.
 * DownloadManager exposes it through its own content provider, never file://. */
public final class UpdateBridge {
    private static final String MIME = "application/vnd.android.package-archive";
    private static final String PREFIX = "https://github.com/mboupgomisyvane-cloud/Le-monde-des-cr-atures-fantastiques-/releases/download/";
    private static final ConcurrentHashMap<Long,String> verified = new ConcurrentHashMap<>();
    private UpdateBridge() {}
    private static DownloadManager manager(Activity a) {
        return (DownloadManager)a.getSystemService(Context.DOWNLOAD_SERVICE);
    }
    private static File file(Activity a, String version) {
        if (!version.matches("[0-9]+\\.[0-9]+\\.[0-9]+")) throw new IllegalArgumentException("Invalid version");
        File folder = a.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS);
        if (folder == null) throw new IllegalStateException("Storage unavailable");
        return new File(folder, "Creatures-" + version + ".apk");
    }
    public static String start(Activity a, String url, String version) {
        try {
            if (!url.startsWith(PREFIX) || !url.endsWith(".apk")) return "ERROR|Adresse APK invalide";
            File target = file(a, version);
            if (target.exists() && !target.delete()) return "ERROR|Impossible de remplacer un ancien téléchargement";
            DownloadManager.Request r = new DownloadManager.Request(Uri.parse(url));
            r.setTitle("Créatures fantastiques " + version);
            r.setDescription("Mise à jour du jeu");
            r.setMimeType(MIME);
            r.addRequestHeader("User-Agent", "Creatures-Fantastiques/Android");
            r.setAllowedOverMetered(true);
            r.setAllowedOverRoaming(false);
            r.setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
            r.setDestinationInExternalFilesDir(a, Environment.DIRECTORY_DOWNLOADS, target.getName());
            return "OK|" + manager(a).enqueue(r);
        } catch (Exception e) { return "ERROR|" + e.getClass().getSimpleName(); }
    }
    public static String poll(Activity a, long id, String version, long expectedBytes, String digest) {
        try (Cursor c = manager(a).query(new DownloadManager.Query().setFilterById(id))) {
            if (c == null || !c.moveToFirst()) return "ERROR|Téléchargement introuvable";
            int state = c.getInt(c.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS));
            long loaded = c.getLong(c.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR));
            long total = c.getLong(c.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES));
            int reason = c.getInt(c.getColumnIndexOrThrow(DownloadManager.COLUMN_REASON));
            if (state == DownloadManager.STATUS_FAILED) return "ERROR|Android : erreur " + reason;
            if (state == DownloadManager.STATUS_PAUSED) return "WAIT|" + reason;
            if (state != DownloadManager.STATUS_SUCCESSFUL) {
                long max = total > 0 ? total : expectedBytes;
                return "PROGRESS|" + (max > 0 ? Math.min(99, loaded * 100 / max) : 0);
            }
            if (loaded <= 0 || (expectedBytes > 0 && loaded != expectedBytes))
                return "ERROR|Taille APK incorrecte";
            String result = verified.putIfAbsent(id, "VERIFY|100");
            if (result != null) return result;
            new Thread(() -> {
                try {
                    File f = file(a, version);
                    if (!f.isFile() || f.length() != loaded) throw new IllegalStateException("Fichier incomplet");
                    MessageDigest hash = MessageDigest.getInstance("SHA-256");
                    try (InputStream in = new FileInputStream(f)) {
                        byte[] buf = new byte[65536];
                        int n;
                        while ((n = in.read(buf)) != -1) hash.update(buf, 0, n);
                    }
                    StringBuilder hex = new StringBuilder(64);
                    for (byte b : hash.digest()) hex.append(String.format(java.util.Locale.ROOT, "%02x", b & 255));
                    if (!digest.isEmpty() && !hex.toString().equalsIgnoreCase(digest))
                        throw new IllegalStateException("SHA-256 incorrect");
                    PackageManager pm = a.getPackageManager();
                    int flags = Build.VERSION.SDK_INT >= 28 ? PackageManager.GET_SIGNING_CERTIFICATES : PackageManager.GET_SIGNATURES;
                    PackageInfo incoming = pm.getPackageArchiveInfo(f.getAbsolutePath(), flags);
                    PackageInfo installed = pm.getPackageInfo(a.getPackageName(), flags);
                    if (incoming == null || !a.getPackageName().equals(incoming.packageName))
                        throw new IllegalStateException("APK non reconnu");
                    long newCode = Build.VERSION.SDK_INT >= 28 ? incoming.getLongVersionCode() : incoming.versionCode;
                    long oldCode = Build.VERSION.SDK_INT >= 28 ? installed.getLongVersionCode() : installed.versionCode;
                    if (newCode <= oldCode || !version.equals(incoming.versionName)) throw new IllegalStateException("Version incompatible");
                    android.content.pm.Signature[] oldSigners = Build.VERSION.SDK_INT >= 28 ? installed.signingInfo.getApkContentsSigners() : installed.signatures;
                    android.content.pm.Signature[] newSigners = Build.VERSION.SDK_INT >= 28 ? incoming.signingInfo.getApkContentsSigners() : incoming.signatures;
                    if (oldSigners == null || newSigners == null || !new java.util.HashSet<>(java.util.Arrays.asList(oldSigners)).equals(new java.util.HashSet<>(java.util.Arrays.asList(newSigners))))
                        throw new IllegalStateException("Signature différente");
                    Uri uri = manager(a).getUriForDownloadedFile(id);
                    if (uri == null || !"content".equals(uri.getScheme())) throw new IllegalStateException("APK inaccessible");
                    verified.put(id, "READY|100");
                } catch (Exception e) {
                    verified.put(id, "ERROR|" + (e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage()));
                }
            }, "creatures-update-check").start();
            return "VERIFY|100";
        } catch (Exception e) { return "ERROR|" + e.getClass().getSimpleName(); }
    }
    public static String install(Activity a, long id) {
        try {
            if (!"READY|100".equals(verified.get(id))) return "ERROR|APK non vérifié";
            Uri uri = manager(a).getUriForDownloadedFile(id);
            if (uri == null || !"content".equals(uri.getScheme())) return "ERROR|APK inaccessible";
            if (Build.VERSION.SDK_INT >= 26 && !a.getPackageManager().canRequestPackageInstalls()) {
                Intent settings = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + a.getPackageName()));
                a.startActivity(settings);
                return "PERMISSION";
            }
            Intent install = new Intent(Intent.ACTION_VIEW);
            install.setDataAndType(uri, MIME);
            install.setClipData(ClipData.newRawUri("APK", uri));
            install.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            a.startActivity(install);
            return "OPENED";
        } catch (Exception e) { return "ERROR|" + e.getClass().getSimpleName(); }
    }
    public static void cancel(Activity a, long id) {
        try { manager(a).remove(id); verified.remove(id); } catch (Exception ignored) {}
    }
}
