package com.example.rc_design_suite_app

import android.Manifest
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.Locale

// Two methods, one reason: the app has no install or URL plugin, and the update
// notice has to hand a downloaded APK to Android's own installer. Everything
// else in the app is Dart.
class MainActivity : FlutterActivity() {
    private val channelName = "astruct/update"

    override fun onResume() {
        super.onResume()
        inForeground = true
    }

    override fun onPause() {
        inForeground = false
        super.onPause()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The check that runs with the app closed is scheduled here, and again
        // after every reboot by the receiver itself.
        UpdateCheckReceiver.schedule(this)
        // Android 13 and later will not show a notification without this. He is
        // asked once, here, and a refusal only removes the notification: the
        // notice inside the app still appears when he opens it.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 10)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "installApk" -> installApk(call.argument<String>("path"), result)
                    "certificateOf" -> certificateOf(call.argument<String>("path"), result)
                    "saveExport" -> saveExport(
                        call.argument<String>("name"),
                        call.argument<String>("text"),
                        result,
                    )
                    "shareExport" -> shareExport(
                        call.argument<String>("name"),
                        call.argument<String>("text"),
                        result,
                    )
                    "pickExport" -> pickExport(result)
                    "openInstallSettings" -> openInstallSettings(result)
                    "openUrl" -> openUrl(call.argument<String>("url"), result)
                    "notificationsEnabled" -> notificationsEnabled(result)
                    "declineVersion" -> {
                        val version = call.argument<String>("version")
                        if (version != null) {
                            UpdateCheckReceiver.rememberDeclined(this, version)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // The app cannot install its own update: no ordinary app can, on any Android
    // version. What it can do is put the file in front of the system installer,
    // which is what this does, and the person taps install there.
    private fun installApk(path: String?, result: MethodChannel.Result) {
        if (path.isNullOrEmpty()) {
            result.success("failed")
            return
        }
        val file = File(path)
        if (!file.exists()) {
            result.success("failed")
            return
        }
        // Android 8 and later will not let this app install anything until the
        // person allows it once, per app. It is a settings screen, not a browser,
        // and the Dart side tells him what it is for.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            result.success("needsPermission")
            return
        }
        try {
            // A file:// URI from one app to another has been refused since
            // Android 7.0, so the APK goes through this app's own provider with
            // a read grant that lasts for this intent.
            val uri = Uri.parse("content://$packageName.apkprovider/${file.name}")
            val intent = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            result.success("started")
        } catch (e: ActivityNotFoundException) {
            // Nothing on the phone opens a package.
            result.success("noInstaller")
        } catch (e: Exception) {
            result.success("failed")
        }
    }

    // Who signed the file that would be installed.
    //
    // A matching digest says the file is the one that was published. It says
    // nothing about whether Android will take it: the system replaces an app
    // only with a file signed by the same key, and refuses anything else with
    // "app not installed" on the phone and nothing on the screen. So the file
    // on disk is asked, before it is handed to the installer, and the answer is
    // the SHA-256 of the certificate that signs it - the same value the build
    // workflow checks and the app carries in release_identity.dart.
    private fun certificateOf(path: String?, result: MethodChannel.Result) {
        if (path.isNullOrEmpty()) {
            result.error("unreadable", "no path", null)
            return
        }
        val file = File(path)
        if (!file.exists() || file.length() == 0L) {
            result.error("unreadable", "the file is not there", null)
            return
        }
        try {
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageManager.getPackageArchiveInfo(path, PackageManager.GET_SIGNING_CERTIFICATES)
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageArchiveInfo(path, PackageManager.GET_SIGNATURES)
            }
            if (info == null) {
                result.error("unreadable", "the file is not a package", null)
                return
            }
            val certificate: ByteArray? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                // apkContentsSigners is the certificate that signs this file.
                // signingCertificateHistory would answer for a key that used to
                // sign it, which is not the question being asked here.
                info.signingInfo?.apkContentsSigners?.firstOrNull()?.toByteArray()
            } else {
                @Suppress("DEPRECATION")
                info.signatures?.firstOrNull()?.toByteArray()
            }
            if (certificate == null) {
                // A file with no signature: not an error, an answer.
                result.success(null)
                return
            }
            val digest = MessageDigest.getInstance("SHA-256").digest(certificate)
            result.success(
                digest.joinToString(":") { String.format(Locale.US, "%02X", it) },
            )
        } catch (e: Exception) {
            result.error("unreadable", e.message ?: "the certificate could not be read", null)
        }
    }

    // Where an export lands: the phone's own Downloads folder, in a folder with
    // the app's name, through MediaStore. No storage permission is needed for
    // this on Android 10 and later, which is what makes it the right route: the
    // file is his, in the place he looks for downloads, and the app asks for
    // nothing to put it there.
    private fun saveExport(name: String?, text: String?, result: MethodChannel.Result) {
        if (name.isNullOrEmpty() || text == null) {
            result.error("write", "no name or no text", null)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            // Before Android 10 the public Downloads folder needs a storage
            // permission this app does not ask for. The answer is not a silent
            // failure: the caller offers the share sheet instead.
            result.success("unsupported")
            return
        }
        try {
            val values = android.content.ContentValues().apply {
                put(android.provider.MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(android.provider.MediaStore.MediaColumns.MIME_TYPE, "application/json")
                put(
                    android.provider.MediaStore.MediaColumns.RELATIVE_PATH,
                    android.os.Environment.DIRECTORY_DOWNLOADS + "/ASTRUCT",
                )
            }
            val uri = contentResolver.insert(
                android.provider.MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                values,
            )
            if (uri == null) {
                result.success("write")
                return
            }
            contentResolver.openOutputStream(uri)?.use { out ->
                out.write(text.toByteArray(Charsets.UTF_8))
                out.flush()
            } ?: run {
                result.success("write")
                return
            }
            result.success("saved")
        } catch (e: Exception) {
            result.success("write")
        }
    }

    // The other way out: the file goes into the app's cache and the system's
    // share sheet decides where it lands - Drive, Files, WhatsApp, a cable.
    private fun shareExport(name: String?, text: String?, result: MethodChannel.Result) {
        if (name.isNullOrEmpty() || text == null) {
            result.error("write", "no name or no text", null)
            return
        }
        try {
            val dir = File(cacheDir, "exports")
            if (!dir.exists()) dir.mkdirs()
            val file = File(dir, name)
            file.writeText(text, Charsets.UTF_8)
            val uri = Uri.parse("content://$packageName.exportprovider/${file.name}")
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "application/json"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, name)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, name).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            result.success("shared")
        } catch (e: Exception) {
            result.success("write")
        }
    }

    // Reading one back. The picker is the system's, so the app never sees the
    // phone's file list and never asks for a permission to read it.
    private fun pickExport(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("busy", "a file picker is already open", null)
            return
        }
        pendingPick = result
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "*/*"
            }
            startActivityForResult(intent, PICK_EXPORT)
        } catch (e: Exception) {
            pendingPick = null
            result.error("unreadable", e.message ?: "no file picker", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_EXPORT) return
        val waiting = pendingPick ?: return
        pendingPick = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            // Cancelled: not an error, and not an empty project either.
            waiting.success(null)
            return
        }
        try {
            val text = contentResolver.openInputStream(uri)?.use {
                it.readBytes().toString(Charsets.UTF_8)
            }
            waiting.success(text)
        } catch (e: Exception) {
            waiting.error("unreadable", e.message ?: "the file could not be read", null)
        }
    }

    // Whether Android will actually show the update notification. The settings
    // screen says so when it will not, because a refused permission cannot be
    // asked for twice.
    private fun notificationsEnabled(result: MethodChannel.Result) {
        // areNotificationsEnabled arrived in Android 7; before it there is no
        // per-app switch to report.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
            result.success(true)
            return
        }
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        result.success(manager?.areNotificationsEnabled() ?: true)
    }

    // The release page, in whatever the phone opens links with. It is the way
    // out when the person will not let this app install anything: the same APK
    // is there and a browser download is the route every phone understands.
    private fun openUrl(url: String?, result: MethodChannel.Result) {
        if (url.isNullOrEmpty()) {
            result.success(false)
            return
        }
        try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    // The one Android screen that turns on "install unknown apps" for this app.
    // Before Android 8 the setting is global and there is no per-app screen, so
    // there is nothing to open and the Dart side says so.
    private fun openInstallSettings(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success(false)
            return
        }
        try {
            val intent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    /// The file picker's request code, and the call waiting for its answer.
    private var pendingPick: MethodChannel.Result? = null

    companion object {
        private const val PICK_EXPORT = 21
        // The background check reads this before it posts: a notification on top
        // of the app that is showing him the same version is noise, and the
        // notice inside the app already says it.
        @Volatile
        var inForeground = false
    }
}
