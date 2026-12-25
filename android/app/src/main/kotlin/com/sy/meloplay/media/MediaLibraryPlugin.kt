package com.sy.meloplay.media

import android.Manifest
import com.sy.meloplay.SingleReplyResult
import com.sy.meloplay.metadata.Id3TagEditor
import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.sy.meloplay.metadata.TagUpdateResult
import com.sy.meloplay.metadata.TagUpdateStatus
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Native Android MediaStore channel & lifecycle coordinator for Meloplay.
 *
 * Delegates MediaStore queries to [MediaStoreQueryHelper], thumbnail loading
 * to [MediaArtworkLoader], and staged MP3 tag writes to [Id3TagEditor].
 */
class MediaLibraryPlugin(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "com.sy.meloplay/media_library"
        const val EVENTS_CHANNEL = "com.sy.meloplay/media_library_events"
        const val DELETE_REQUEST_CODE = 4201
        const val PERMISSION_REQUEST_CODE = 4202
        const val WRITE_TAGS_REQUEST_CODE = 4203
        private const val OBSERVER_DEBOUNCE_MS = 1200L
    }


    private data class PendingTagUpdate(
        val uri: Uri,
        val path: String?,
        val mimeType: String?,
        val title: String,
        val artist: String,
        val album: String,
        val albumArtist: String,
        val genre: String,
        val year: String,
        val track: String,
        val disc: String,
        val result: MethodChannel.Result,
    )

    private val channel = MethodChannel(messenger, CHANNEL)
    private val eventsChannel = EventChannel(messenger, EVENTS_CHANNEL)
    private val executor = Executors.newFixedThreadPool(4)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val queryHelper = MediaStoreQueryHelper(activity.contentResolver, ::hasAudioPermission)
    private val artworkLoader = MediaArtworkLoader(activity.applicationContext, ::hasAudioPermission)
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingDeleteResult: MethodChannel.Result? = null
    private var pendingDeleteUri: Uri? = null
    private var pendingTagUpdate: PendingTagUpdate? = null
    private var mediaObserver: ContentObserver? = null
    private var pendingNotifyRunnable: Runnable? = null

    init {
        channel.setMethodCallHandler(this)
        eventsChannel.setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    unregisterMediaObserver()
                    if (events == null) return
                    val observer = object : ContentObserver(mainHandler) {
                        override fun onChange(selfChange: Boolean) {
                            pendingNotifyRunnable?.let { mainHandler.removeCallbacks(it) }
                            val r = Runnable { events.success(System.currentTimeMillis()) }
                            pendingNotifyRunnable = r
                            mainHandler.postDelayed(r, OBSERVER_DEBOUNCE_MS)
                        }
                    }
                    mediaObserver = observer
                    try {
                        activity.contentResolver.registerContentObserver(
                            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                            true,
                            observer,
                        )
                    } catch (_: Exception) {
                        mediaObserver = null
                    }
                }

                override fun onCancel(arguments: Any?) {
                    unregisterMediaObserver()
                }
            },
        )
    }

    private fun unregisterMediaObserver() {
        pendingNotifyRunnable?.let { mainHandler.removeCallbacks(it) }
        pendingNotifyRunnable = null
        mediaObserver?.let {
            try {
                activity.contentResolver.unregisterContentObserver(it)
            } catch (_: Exception) {
            }
        }
        mediaObserver = null
    }

    fun dispose() {
        unregisterMediaObserver()
        pendingPermissionResult?.success(false)
        pendingPermissionResult = null
        pendingDeleteResult?.success(false)
        pendingDeleteResult = null
        pendingDeleteUri = null
        pendingTagUpdate?.result?.success(
            TagUpdateResult(
                TagUpdateStatus.FAILED,
                "Activity destroyed before tag update completed",
            ).toMap(),
        )
        pendingTagUpdate = null
        channel.setMethodCallHandler(null)
        eventsChannel.setStreamHandler(null)
        executor.shutdownNow()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        handleMethodCall(call, SingleReplyResult(result))
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkAndRequest" -> {
                val retry = call.argument<Boolean>("retryRequest") ?: false
                handlePermission(retry, result)
            }
            "querySongs" -> {
                val sortType = call.argument<Int>("sortType") ?: 0
                val orderType = call.argument<Int>("orderType") ?: 0
                runAsync(result) { queryHelper.querySongs(sortType, orderType) }
            }
            "queryAlbums" -> runAsync(result) { queryHelper.queryAlbums() }
            "queryArtists" -> runAsync(result) { queryHelper.queryArtists() }
            "queryGenres" -> runAsync(result) { queryHelper.queryGenres() }
            "queryAudiosFrom" -> {
                val type = call.argument<Int>("type") ?: 0
                val where = call.argument<Any>("where")
                runAsync(result) { queryHelper.queryAudiosFrom(type, where) }
            }
            "queryWithFilters" -> {
                val query = call.argument<String>("query") ?: ""
                val type = call.argument<Int>("type") ?: 0
                runAsync(result) { queryHelper.queryWithFilters(query, type) }
            }
            "queryArtwork" -> {
                val id = (call.argument<Number>("id"))?.toLong() ?: 0L
                val type = call.argument<Int>("type") ?: 0
                val size = call.argument<Int>("size") ?: 256
                val quality = call.argument<Int>("quality") ?: 90
                val format = call.argument<Int>("format") ?: 0
                runAsync(result) { artworkLoader.queryArtwork(id, type, size, quality, format) }
            }
            "deleteSong" -> {
                val id = (call.argument<Number>("id"))?.toLong()
                val path = call.argument<String>("path")
                if (id == null) {
                    result.success(false)
                } else {
                    handleDeleteSong(id, path, result)
                }
            }
            "updateSongTags" -> {
                val id = (call.argument<Number>("id"))?.toLong()
                val title = call.argument<String>("title")?.trim()
                val artist = call.argument<String>("artist")?.trim() ?: ""
                val album = call.argument<String>("album")?.trim() ?: ""
                val albumArtist = call.argument<String>("albumArtist")?.trim() ?: ""
                val genre = call.argument<String>("genre")?.trim() ?: ""
                val year = call.argument<String>("year")?.trim() ?: ""
                val track = call.argument<String>("track")?.trim() ?: ""
                val disc = call.argument<String>("disc")?.trim() ?: ""
                val path = call.argument<String>("path")
                val mimeType = call.argument<String>("mimeType")
                if (id == null || title.isNullOrEmpty()) {
                    result.success(TagUpdateResult(TagUpdateStatus.FAILED, "Missing ID or title").toMap())
                } else {
                    handleUpdateSongTags(
                        id = id,
                        path = path,
                        mimeType = mimeType,
                        title = title,
                        artist = artist,
                        album = album,
                        albumArtist = albumArtist,
                        genre = genre,
                        year = year,
                        track = track,
                        disc = disc,
                        result = result,
                    )
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun <T> runAsync(result: MethodChannel.Result, block: () -> T) {
        executor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: Exception) {
                mainHandler.post { result.error("MEDIA_LIBRARY_ERROR", e.message, null) }
            }
        }
    }

    private fun runTagUpdateAsync(
        uri: Uri,
        path: String?,
        mimeType: String?,
        title: String,
        artist: String,
        album: String,
        albumArtist: String,
        genre: String,
        year: String,
        track: String,
        disc: String,
        result: MethodChannel.Result,
        allowRecoverablePrompt: Boolean,
    ) {
        val appContext = activity.applicationContext
        executor.execute {
            try {
                val map = Id3TagEditor.applyTags(
                    appContext,
                    uri,
                    path,
                    mimeType,
                    title,
                    artist,
                    album,
                    albumArtist,
                    genre,
                    year,
                    track,
                    disc,
                ).toMap()
                mainHandler.post { result.success(map) }
            } catch (e: RecoverableSecurityException) {
                mainHandler.post {
                    if (allowRecoverablePrompt) {
                        requestTagWritePermission(
                            uri = uri,
                            path = path,
                            mimeType = mimeType,
                            title = title,
                            artist = artist,
                            album = album,
                            albumArtist = albumArtist,
                            genre = genre,
                            year = year,
                            track = track,
                            disc = disc,
                            exception = e,
                            result = result,
                        )
                    } else {
                        result.success(
                            TagUpdateResult(TagUpdateStatus.PERMISSION_DENIED, e.message).toMap(),
                        )
                    }
                }
            } catch (e: SecurityException) {
                mainHandler.post {
                    result.success(
                        TagUpdateResult(TagUpdateStatus.PERMISSION_DENIED, e.message).toMap(),
                    )
                }
            } catch (e: Exception) {
                mainHandler.post { result.error("MEDIA_LIBRARY_ERROR", e.message, null) }
            }
        }
    }

    private fun requestTagWritePermission(
        uri: Uri,
        path: String?,
        mimeType: String?,
        title: String,
        artist: String,
        album: String,
        albumArtist: String,
        genre: String,
        year: String,
        track: String,
        disc: String,
        exception: RecoverableSecurityException,
        result: MethodChannel.Result,
    ) {
        pendingTagUpdate?.result?.success(
            TagUpdateResult(TagUpdateStatus.PERMISSION_DENIED, "Superseded").toMap(),
        )
        val pending = PendingTagUpdate(
            uri = uri,
            path = path,
            mimeType = mimeType,
            title = title,
            artist = artist,
            album = album,
            albumArtist = albumArtist,
            genre = genre,
            year = year,
            track = track,
            disc = disc,
            result = result,
        )
        pendingTagUpdate = pending
        try {
            activity.startIntentSenderForResult(
                exception.userAction.actionIntent.intentSender,
                WRITE_TAGS_REQUEST_CODE,
                null,
                0,
                0,
                0,
            )
        } catch (e: Exception) {
            if (pendingTagUpdate === pending) pendingTagUpdate = null
            result.success(
                TagUpdateResult(
                    TagUpdateStatus.FAILED,
                    e.message ?: "Unable to request write permission",
                ).toMap(),
            )
        }
    }

    private fun requiredPermission(): String {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
    }

    private fun hasAudioPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            activity,
            requiredPermission(),
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun handlePermission(retry: Boolean, result: MethodChannel.Result) {
        if (hasAudioPermission()) {
            result.success(true)
            return
        }
        val permission = requiredPermission()
        if (!retry && ActivityCompat.shouldShowRequestPermissionRationale(activity, permission)) {
            // Still request once if user hasn't granted yet.
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(permission),
            PERMISSION_REQUEST_CODE,
        )
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) return false
        val res = pendingPermissionResult
        pendingPermissionResult = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        res?.success(granted)
        return true
    }

    private fun handleDeleteSong(id: Long, path: String?, result: MethodChannel.Result) {
        val uri = ContentUris.withAppendedId(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            id,
        )
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val pendingIntent = MediaStore.createDeleteRequest(
                    activity.contentResolver,
                    listOf(uri),
                )
                pendingDeleteResult?.success(false)
                pendingDeleteResult = result
                pendingDeleteUri = null
                activity.startIntentSenderForResult(
                    pendingIntent.intentSender,
                    DELETE_REQUEST_CODE,
                    null,
                    0,
                    0,
                    0,
                )
            } else if (Build.VERSION.SDK_INT == Build.VERSION_CODES.Q) {
                try {
                    val deleted = activity.contentResolver.delete(uri, null, null) > 0
                    result.success(deleted)
                } catch (e: RecoverableSecurityException) {
                    pendingDeleteResult?.success(false)
                    pendingDeleteResult = result
                    pendingDeleteUri = uri
                    activity.startIntentSenderForResult(
                        e.userAction.actionIntent.intentSender,
                        DELETE_REQUEST_CODE,
                        null,
                        0,
                        0,
                        0,
                    )
                }
            } else {
                val deleted = activity.contentResolver.delete(uri, null, null) > 0 ||
                    (!path.isNullOrEmpty() && File(path).delete())
                result.success(deleted)
            }
        } catch (e: Exception) {
            result.error("DELETE_FAILED", e.message, null)
        }
    }

    private fun handleUpdateSongTags(
        id: Long,
        path: String?,
        mimeType: String?,
        title: String,
        artist: String,
        album: String,
        albumArtist: String,
        genre: String,
        year: String,
        track: String,
        disc: String,
        result: MethodChannel.Result,
    ) {
        val uri = ContentUris.withAppendedId(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            id,
        )
        try {
            when (TagWritePlanPolicy.forSdk(Build.VERSION.SDK_INT)) {
                TagWritePlan.ScopedWriteRequest -> {
                val pendingIntent = MediaStore.createWriteRequest(
                    activity.contentResolver,
                    listOf(uri),
                )
                pendingTagUpdate?.result?.success(
                    TagUpdateResult(TagUpdateStatus.PERMISSION_DENIED, "Superseded").toMap(),
                )
                val pending = PendingTagUpdate(
                    uri = uri,
                    path = path,
                    mimeType = mimeType,
                    title = title,
                    artist = artist,
                    album = album,
                    albumArtist = albumArtist,
                    genre = genre,
                    year = year,
                    track = track,
                    disc = disc,
                    result = result,
                )
                pendingTagUpdate = pending
                try {
                    activity.startIntentSenderForResult(
                        pendingIntent.intentSender,
                        WRITE_TAGS_REQUEST_CODE,
                        null,
                        0,
                        0,
                        0,
                    )
                } catch (e: Exception) {
                    if (pendingTagUpdate === pending) pendingTagUpdate = null
                    result.error("UPDATE_TAGS_FAILED", e.message, null)
                }
                }
                TagWritePlan.LegacyRecoverablePrompt -> {
                    // On API 29 the worker can surface a RecoverableSecurityException from
                    // any ContentResolver read/write; it must be handled on the main thread.
                    runTagUpdateAsync(
                        uri = uri,
                        path = path,
                        mimeType = mimeType,
                        title = title,
                        artist = artist,
                        album = album,
                        albumArtist = albumArtist,
                        genre = genre,
                        year = year,
                        track = track,
                        disc = disc,
                        result = result,
                        allowRecoverablePrompt = true,
                    )
                }
                TagWritePlan.DirectEdit -> {
                    runTagUpdateAsync(
                        uri = uri,
                        path = path,
                        mimeType = mimeType,
                        title = title,
                        artist = artist,
                        album = album,
                        albumArtist = albumArtist,
                        genre = genre,
                        year = year,
                        track = track,
                        disc = disc,
                        result = result,
                        allowRecoverablePrompt = false,
                    )
                }
            }
        } catch (e: Exception) {
            result.error("UPDATE_TAGS_FAILED", e.message, null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == WRITE_TAGS_REQUEST_CODE) {
            val pending = pendingTagUpdate
            pendingTagUpdate = null
            if (pending == null) return true
            if (resultCode != Activity.RESULT_OK) {
                pending.result.success(
                    TagUpdateResult(TagUpdateStatus.PERMISSION_DENIED, "User denied write request").toMap(),
                )
                return true
            }
            runTagUpdateAsync(
                uri = pending.uri,
                path = pending.path,
                mimeType = pending.mimeType,
                title = pending.title,
                artist = pending.artist,
                album = pending.album,
                albumArtist = pending.albumArtist,
                genre = pending.genre,
                year = pending.year,
                track = pending.track,
                disc = pending.disc,
                result = pending.result,
                allowRecoverablePrompt = true,
            )
            return true
        }
        if (requestCode != DELETE_REQUEST_CODE) return false
        val res = pendingDeleteResult
        val uriToDelete = pendingDeleteUri
        pendingDeleteResult = null
        pendingDeleteUri = null
        if (resultCode == Activity.RESULT_OK && uriToDelete != null) {
            try {
                val deleted = activity.contentResolver.delete(uriToDelete, null, null) > 0
                res?.success(deleted)
            } catch (e: Exception) {
                res?.error("DELETE_FAILED", e.message, null)
            }
        } else {
            res?.success(resultCode == Activity.RESULT_OK)
        }
        return true
    }
}

internal enum class TagWritePlan {
    ScopedWriteRequest,
    LegacyRecoverablePrompt,
    DirectEdit,
}

internal object TagWritePlanPolicy {
    fun forSdk(sdkInt: Int): TagWritePlan = when {
        sdkInt >= Build.VERSION_CODES.R -> TagWritePlan.ScopedWriteRequest
        sdkInt == Build.VERSION_CODES.Q -> TagWritePlan.LegacyRecoverablePrompt
        else -> TagWritePlan.DirectEdit
    }
}
