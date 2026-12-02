package com.sy.meloplay

import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.ComponentName
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val MEDIA_STORE_CHANNEL = "com.sy.meloplay/media_store"
        private const val APP_ICON_CHANNEL = "com.sy.meloplay/app_icon"
        private const val WIDGET_CHANNEL = "com.sy.meloplay/widget"
        private const val DELETE_REQUEST_CODE = 4201

        private val ICON_ALIASES = mapOf(
            "default" to "com.sy.meloplay.MainActivityDefault",
            "midnight" to "com.sy.meloplay.MainActivityMidnight",
            "emerald" to "com.sy.meloplay.MainActivityEmerald",
            "sunset" to "com.sy.meloplay.MainActivitySunset",
        )
    }

    private var pendingDeleteResult: MethodChannel.Result? = null
    private var mediaLibraryPlugin: MediaLibraryPlugin? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
    }

    private fun enableHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val activeDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return
            val currentMode = activeDisplay.mode
            val bestMode = activeDisplay.supportedModes
                .filter {
                    it.physicalWidth == currentMode.physicalWidth &&
                        it.physicalHeight == currentMode.physicalHeight
                }
                .maxByOrNull { it.refreshRate } ?: return
            if (bestMode.modeId != currentMode.modeId) {
                val params = window.attributes
                params.preferredDisplayModeId = bestMode.modeId
                window.attributes = params
            }
        } catch (_: Exception) {
            // Safe fallback to system default refresh rate.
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
            MEDIA_STORE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "deleteSong") {
                val id = (call.arguments as? Map<*, *>)?.get("id") as? Number
                val path = (call.arguments as? Map<*, *>)?.get("path") as? String
                if (id == null) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                handleDeleteSong(id.toLong(), path, result)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_ICON_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getIcon" -> result.success(getActiveAppIcon())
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
            // Enable the new alias FIRST so the launcher always sees at least
            // one active LAUNCHER entry during the transition.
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

    private fun handleDeleteSong(id: Long, path: String?, result: MethodChannel.Result) {
        val uri = ContentUris.withAppendedId(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            id,
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val pendingIntent = MediaStore.createDeleteRequest(
                    contentResolver,
                    listOf(uri),
                )
                pendingDeleteResult?.success(false)
                pendingDeleteResult = result
                startIntentSenderForResult(
                    pendingIntent.intentSender,
                    DELETE_REQUEST_CODE,
                    null,
                    0,
                    0,
                    0,
                )
            } else if (Build.VERSION.SDK_INT == Build.VERSION_CODES.Q) {
                try {
                    val deleted = contentResolver.delete(uri, null, null) > 0
                    result.success(deleted)
                } catch (e: RecoverableSecurityException) {
                    pendingDeleteResult?.success(false)
                    pendingDeleteResult = result
                    startIntentSenderForResult(
                        e.userAction.actionIntent.intentSender,
                        DELETE_REQUEST_CODE,
                        null,
                        0,
                        0,
                        0,
                    )
                }
            } else {
                val deleted = contentResolver.delete(uri, null, null) > 0 ||
                    (!path.isNullOrEmpty() && File(path).delete())
                result.success(deleted)
            }
        } catch (e: Exception) {
            result.error("DELETE_FAILED", e.message, null)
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
        mediaLibraryPlugin?.dispose()
        mediaLibraryPlugin = null
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == DELETE_REQUEST_CODE) {
            val res = pendingDeleteResult
            pendingDeleteResult = null
            res?.success(resultCode == Activity.RESULT_OK)
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }
}
