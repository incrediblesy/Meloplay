package com.sy.meloplay

import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import com.ryanheise.audioservice.AudioServiceActivity
import com.sy.meloplay.media.MediaLibraryPlugin
import com.sy.meloplay.metadata.Id3TagEditor
import com.sy.meloplay.widget.MeloplayAppWidgetProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.charset.StandardCharsets
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val APP_ICON_CHANNEL = "com.sy.meloplay/app_icon"
        private const val WIDGET_CHANNEL = "com.sy.meloplay/widget"
        private const val FILE_PICKER_CHANNEL = "com.sy.meloplay/file_picker"
        private const val PICK_TEXT_FILE_REQUEST_CODE = 4210
        private const val MAX_PICKED_TEXT_BYTES = 5 * 1024 * 1024
        private const val MAX_PICKED_BACKUP_BYTES = 32 * 1024 * 1024

        private val ICON_ALIASES = mapOf(
            "default" to "com.sy.meloplay.MainActivityDefault",
            "midnight" to "com.sy.meloplay.MainActivityMidnight",
            "emerald" to "com.sy.meloplay.MainActivityEmerald",
            "sunset" to "com.sy.meloplay.MainActivitySunset",
        )
    }

    private var mediaLibraryPlugin: MediaLibraryPlugin? = null
    private var pendingPickFileResult: SingleReplyResult? = null
    private var inFlightPickFileResult: SingleReplyResult? = null
    private var pendingPickFileMaxBytes = MAX_PICKED_TEXT_BYTES
    private val fileIoExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Preserve system adaptive refresh rate policy by default instead of
        // forcing max refresh rate on all screens.
        fileIoExecutor.execute {
            try {
                Id3TagEditor.recoverPendingWrites(applicationContext)
            } catch (_: Exception) {
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        mediaLibraryPlugin?.dispose()
        mediaLibraryPlugin = MediaLibraryPlugin(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_ICON_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getIcon" -> result.success(getActiveAppIcon())
                "getBackupIcon" -> result.success(
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) getActiveAppIcon() else null,
                )
                "setIcon" -> {
                    val icon = (call.arguments as? Map<*, *>)?.get("icon") as? String
                    if (icon == null || !ICON_ALIASES.containsKey(icon)) {
                        result.success(false)
                    } else {
                        result.success(setActiveAppIcon(icon))
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WIDGET_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "updateWidget") {
                val args = call.arguments as? Map<*, *>
                val title = args?.get("title") as? String ?: "Meloplay"
                val artist = args?.get("artist") as? String ?: ""
                val isPlaying = args?.get("isPlaying") as? Boolean ?: false
                val artPath = args?.get("artPath") as? String
                val hasMedia = args?.get("hasMedia") as? Boolean ?: false
                MeloplayAppWidgetProvider.updateFromFlutter(
                    applicationContext,
                    title,
                    artist,
                    isPlaying,
                    artPath,
                    hasMedia,
                )
                result.success(true)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FILE_PICKER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "pickTextFile") {
                val safeResult = SingleReplyResult(result)
                pendingPickFileResult?.success(null)
                pendingPickFileResult = safeResult
                pendingPickFileMaxBytes = (call.argument<Int>("maxBytes") ?: MAX_PICKED_TEXT_BYTES)
                    .coerceIn(1, MAX_PICKED_BACKUP_BYTES)
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                }
                try {
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, PICK_TEXT_FILE_REQUEST_CODE)
                } catch (e: Exception) {
                    pendingPickFileResult = null
                    safeResult.error("FILE_PICKER_ERROR", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private class PickedFileTooLarge : Exception()

    private fun readPickedTextFile(uri: Uri, maxBytes: Int): Map<String, String>? {
        return try {
            var displayName = ""
            contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    displayName = cursor.getString(0) ?: ""
                }
            }
            val content = contentResolver.openInputStream(uri)?.use { stream ->
                val out = ByteArrayOutputStream()
                val chunk = ByteArray(16384)
                var total = 0
                while (true) {
                    val read = stream.read(chunk)
                    if (read <= 0) break
                    total += read
                    if (total > maxBytes) {
                        throw PickedFileTooLarge()
                    }
                    out.write(chunk, 0, read)
                }
                StandardCharsets.UTF_8.newDecoder()
                    .decode(java.nio.ByteBuffer.wrap(out.toByteArray())).toString()
            } ?: return null
            mapOf("name" to displayName, "content" to content)
        } catch (e: PickedFileTooLarge) {
            throw e
        } catch (_: Exception) {
            null
        }
    }

    private fun getActiveAppIcon(): String {
        for ((key, className) in ICON_ALIASES) {
            val state = packageManager.getComponentEnabledSetting(
                ComponentName(packageName, className),
            )
            if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                return key
            }
        }
        return "default"
    }

    private fun setActiveAppIcon(targetKey: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val targetClass = ICON_ALIASES[targetKey] ?: return false
        return try {
            packageManager.setComponentEnabledSetting(
                ComponentName(packageName, targetClass),
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP,
            )
            for ((key, className) in ICON_ALIASES) {
                if (key == targetKey) continue
                packageManager.setComponentEnabledSetting(
                    ComponentName(packageName, className),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP,
                )
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (mediaLibraryPlugin?.onRequestPermissionsResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        pendingPickFileResult?.success(null)
        pendingPickFileResult = null
        inFlightPickFileResult?.success(null)
        inFlightPickFileResult = null
        mediaLibraryPlugin?.dispose()
        mediaLibraryPlugin = null
        fileIoExecutor.shutdownNow()
        mainHandler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == PICK_TEXT_FILE_REQUEST_CODE) {
            val res = pendingPickFileResult
            val maxBytes = pendingPickFileMaxBytes
            pendingPickFileResult = null
            val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (uri != null && res != null) {
                inFlightPickFileResult = res
                try {
                    fileIoExecutor.execute {
                        try {
                            val payload = readPickedTextFile(uri, maxBytes)
                            mainHandler.post {
                                if (inFlightPickFileResult === res) inFlightPickFileResult = null
                                if (payload == null) res.error("FILE_READ_ERROR", null, null)
                                else res.success(payload)
                            }
                        } catch (_: PickedFileTooLarge) {
                            mainHandler.post {
                                if (inFlightPickFileResult === res) inFlightPickFileResult = null
                                res.error("FILE_TOO_LARGE", null, null)
                            }
                        } catch (_: Exception) {
                            mainHandler.post {
                                if (inFlightPickFileResult === res) inFlightPickFileResult = null
                                res.error("FILE_READ_ERROR", null, null)
                            }
                        }
                    }
                } catch (_: Exception) {
                    if (inFlightPickFileResult === res) inFlightPickFileResult = null
                    res.error("FILE_READ_ERROR", null, null)
                }
            } else {
                res?.success(null)
            }
            return
        }
        if (mediaLibraryPlugin?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }
}
