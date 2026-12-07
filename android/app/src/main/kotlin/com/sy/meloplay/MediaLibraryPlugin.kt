package com.sy.meloplay

import android.Manifest
import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Size
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * Native Android MediaStore engine for Meloplay:
 * - Background-threaded queries for songs, albums, artists, genres, and search
 * - Rich metadata (year, bitrate, mimeType, albumArtist, discNumber)
 * - Fast single-pass genre aggregation on Android 11+ (eliminates N+1 queries)
 * - Scoped Storage safe track deletion (API 29 RecoverableSecurityException & API 30+ createDeleteRequest)
 * - API 29+ ContentResolver.loadThumbnail with MediaMetadataRetriever fallback
 * - Debounced ContentObserver EventChannel for automatic library refresh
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
        channel.setMethodCallHandler(null)
        eventsChannel.setStreamHandler(null)
        executor.shutdownNow()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkAndRequest" -> {
                val retry = call.argument<Boolean>("retryRequest") ?: false
                handlePermission(retry, result)
            }
            "querySongs" -> {
                val sortType = call.argument<Int>("sortType") ?: 0
                val orderType = call.argument<Int>("orderType") ?: 0
                runAsync(result) { querySongs(sortType, orderType) }
            }
            "queryAlbums" -> runAsync(result) { queryAlbums() }
            "queryArtists" -> runAsync(result) { queryArtists() }
            "queryGenres" -> runAsync(result) { queryGenres() }
            "queryAudiosFrom" -> {
                val type = call.argument<Int>("type") ?: 0
                val where = call.argument<Any>("where")
                runAsync(result) { queryAudiosFrom(type, where) }
            }
            "queryWithFilters" -> {
                val query = call.argument<String>("query") ?: ""
                val type = call.argument<Int>("type") ?: 0
                runAsync(result) { queryWithFilters(query, type) }
            }
            "queryArtwork" -> {
                val id = (call.argument<Number>("id"))?.toLong() ?: 0L
                val type = call.argument<Int>("type") ?: 0
                val size = call.argument<Int>("size") ?: 256
                val quality = call.argument<Int>("quality") ?: 90
                val format = call.argument<Int>("format") ?: 0
                runAsync(result) { queryArtwork(id, type, size, quality, format) }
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
                    result.success(false)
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
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val pendingIntent = MediaStore.createWriteRequest(
                    activity.contentResolver,
                    listOf(uri),
                )
                pendingTagUpdate?.result?.success(false)
                pendingTagUpdate = PendingTagUpdate(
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
                activity.startIntentSenderForResult(
                    pendingIntent.intentSender,
                    WRITE_TAGS_REQUEST_CODE,
                    null,
                    0,
                    0,
                    0,
                )
            } else if (Build.VERSION.SDK_INT == Build.VERSION_CODES.Q) {
                try {
                    runAsync(result) {
                        Id3TagEditor.applyTags(
                            activity.applicationContext,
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
                        )
                    }
                } catch (e: RecoverableSecurityException) {
                    pendingTagUpdate?.result?.success(false)
                    pendingTagUpdate = PendingTagUpdate(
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
                    activity.startIntentSenderForResult(
                        e.userAction.actionIntent.intentSender,
                        WRITE_TAGS_REQUEST_CODE,
                        null,
                        0,
                        0,
                        0,
                    )
                }
            } else {
                runAsync(result) {
                    Id3TagEditor.applyTags(
                        activity.applicationContext,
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
                pending.result.success(false)
                return true
            }
            runAsync(pending.result) {
                Id3TagEditor.applyTags(
                    activity.applicationContext,
                    pending.uri,
                    pending.path,
                    pending.mimeType,
                    pending.title,
                    pending.artist,
                    pending.album,
                    pending.albumArtist,
                    pending.genre,
                    pending.year,
                    pending.track,
                    pending.disc,
                )
            }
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

    private fun songProjection(): Array<String> {
        val cols = mutableListOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ARTIST_ID,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.DATE_MODIFIED,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.TRACK,
            MediaStore.Audio.Media.YEAR,
            MediaStore.Audio.Media.COMPOSER,
            MediaStore.Audio.Media.IS_MUSIC,
            MediaStore.Audio.Media.IS_ALARM,
            MediaStore.Audio.Media.IS_NOTIFICATION,
            MediaStore.Audio.Media.IS_PODCAST,
            MediaStore.Audio.Media.IS_RINGTONE,
            MediaStore.Audio.Media.MIME_TYPE,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            cols.add(MediaStore.Audio.Media.GENRE)
            cols.add(MediaStore.Audio.Media.GENRE_ID)
            cols.add(MediaStore.Audio.Media.BITRATE)
            cols.add(MediaStore.Audio.Media.ALBUM_ARTIST)
            cols.add(MediaStore.Audio.Media.DISC_NUMBER)
        }
        return cols.toTypedArray()
    }

    private fun resolveSongSortOrder(sortType: Int, orderType: Int): String {
        val (column, isText) = when (sortType) {
            0 -> MediaStore.Audio.Media.TITLE to true
            1 -> MediaStore.Audio.Media.ARTIST to true
            2 -> MediaStore.Audio.Media.ALBUM to true
            3 -> MediaStore.Audio.Media.DURATION to false
            4 -> MediaStore.Audio.Media.DATE_ADDED to false
            5 -> MediaStore.Audio.Media.SIZE to false
            6 -> MediaStore.Audio.Media.DISPLAY_NAME to true
            else -> MediaStore.Audio.Media.TITLE to true
        }
        val dir = if (orderType == 1) "DESC" else "ASC"
        return if (isText) "$column COLLATE NOCASE $dir" else "$column $dir"
    }

    private fun querySongs(
        sortType: Int,
        orderType: Int,
        selection: String? = "${MediaStore.Audio.Media.IS_MUSIC} != 0",
        selectionArgs: Array<String>? = null,
        uri: Uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
    ): List<Map<String, Any?>> {
        if (!hasAudioPermission()) return emptyList()
        val songs = mutableListOf<Map<String, Any?>>()
        val sortOrder = resolveSongSortOrder(sortType, orderType)

        activity.contentResolver.query(
            uri,
            songProjection(),
            selection,
            selectionArgs,
            sortOrder,
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(MediaStore.Audio.Media._ID)
            val dataIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATA)
            val displayNameIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DISPLAY_NAME)
            val sizeIdx = cursor.getColumnIndex(MediaStore.Audio.Media.SIZE)
            val albumIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM)
            val albumIdIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM_ID)
            val artistIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ARTIST)
            val artistIdIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ARTIST_ID)
            val dateAddedIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATE_ADDED)
            val dateModIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATE_MODIFIED)
            val durationIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DURATION)
            val titleIdx = cursor.getColumnIndex(MediaStore.Audio.Media.TITLE)
            val trackIdx = cursor.getColumnIndex(MediaStore.Audio.Media.TRACK)
            val yearIdx = cursor.getColumnIndex(MediaStore.Audio.Media.YEAR)
            val composerIdx = cursor.getColumnIndex(MediaStore.Audio.Media.COMPOSER)
            val isMusicIdx = cursor.getColumnIndex(MediaStore.Audio.Media.IS_MUSIC)
            val isAlarmIdx = cursor.getColumnIndex(MediaStore.Audio.Media.IS_ALARM)
            val isNotifIdx = cursor.getColumnIndex(MediaStore.Audio.Media.IS_NOTIFICATION)
            val isPodcastIdx = cursor.getColumnIndex(MediaStore.Audio.Media.IS_PODCAST)
            val isRingtoneIdx = cursor.getColumnIndex(MediaStore.Audio.Media.IS_RINGTONE)
            val mimeIdx = cursor.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
            val genreIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.GENRE)
            } else -1
            val genreIdIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.GENRE_ID)
            } else -1
            val bitrateIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.BITRATE)
            } else -1
            val albumArtistIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM_ARTIST)
            } else -1
            val discIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.DISC_NUMBER)
            } else -1

            while (cursor.moveToNext()) {
                val id = if (idIdx >= 0) cursor.getLong(idIdx) else 0L
                val data = if (dataIdx >= 0) cursor.getString(dataIdx) ?: "" else ""
                val displayName = if (displayNameIdx >= 0) cursor.getString(displayNameIdx) ?: "" else ""
                val dot = displayName.lastIndexOf('.')
                val ext = if (dot > 0 && dot < displayName.length - 1) displayName.substring(dot + 1) else ""
                val displayNameWOExt = if (dot > 0) displayName.substring(0, dot) else displayName
                val contentUri = ContentUris.withAppendedId(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    id,
                ).toString()

                songs.add(
                    mapOf(
                        "_id" to id,
                        "_data" to data,
                        "_uri" to contentUri,
                        "_display_name" to displayName,
                        "_display_name_wo_ext" to displayNameWOExt,
                        "_size" to if (sizeIdx >= 0) cursor.getInt(sizeIdx) else 0,
                        "album" to if (albumIdx >= 0) cursor.getString(albumIdx) else null,
                        "album_id" to if (albumIdIdx >= 0) cursor.getLong(albumIdIdx) else null,
                        "artist" to if (artistIdx >= 0) cursor.getString(artistIdx) else null,
                        "artist_id" to if (artistIdIdx >= 0) cursor.getLong(artistIdIdx) else null,
                        "album_artist" to if (albumArtistIdx >= 0) cursor.getString(albumArtistIdx) else null,
                        "genre" to if (genreIdx >= 0) cursor.getString(genreIdx) else null,
                        "genre_id" to if (genreIdIdx >= 0) cursor.getLong(genreIdIdx) else null,
                        "composer" to if (composerIdx >= 0) cursor.getString(composerIdx) else null,
                        "date_added" to if (dateAddedIdx >= 0) cursor.getInt(dateAddedIdx) else null,
                        "date_modified" to if (dateModIdx >= 0) cursor.getInt(dateModIdx) else null,
                        "duration" to if (durationIdx >= 0) cursor.getInt(durationIdx) else 0,
                        "title" to if (titleIdx >= 0) cursor.getString(titleIdx) ?: displayNameWOExt else displayNameWOExt,
                        "track" to if (trackIdx >= 0) cursor.getInt(trackIdx) else null,
                        "year" to if (yearIdx >= 0 && !cursor.isNull(yearIdx)) cursor.getInt(yearIdx) else null,
                        "bitrate" to if (bitrateIdx >= 0 && !cursor.isNull(bitrateIdx)) cursor.getInt(bitrateIdx) else null,
                        "disc_number" to if (discIdx >= 0) cursor.getString(discIdx) else null,
                        "file_extension" to ext,
                        "is_music" to (if (isMusicIdx >= 0) cursor.getInt(isMusicIdx) != 0 else true),
                        "is_alarm" to (if (isAlarmIdx >= 0) cursor.getInt(isAlarmIdx) != 0 else false),
                        "is_notification" to (if (isNotifIdx >= 0) cursor.getInt(isNotifIdx) != 0 else false),
                        "is_podcast" to (if (isPodcastIdx >= 0) cursor.getInt(isPodcastIdx) != 0 else false),
                        "is_ringtone" to (if (isRingtoneIdx >= 0) cursor.getInt(isRingtoneIdx) != 0 else false),
                        "mime_type" to if (mimeIdx >= 0) cursor.getString(mimeIdx) else null,
                    ),
                )
            }
        }
        return songs
    }

    private fun queryAlbums(
        selection: String? = null,
        selectionArgs: Array<String>? = null,
    ): List<Map<String, Any?>> {
        if (!hasAudioPermission()) return emptyList()
        val albums = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf(
            MediaStore.Audio.Albums._ID,
            MediaStore.Audio.Albums.ALBUM,
            MediaStore.Audio.Albums.ARTIST,
            MediaStore.Audio.Albums.NUMBER_OF_SONGS,
        )
        activity.contentResolver.query(
            MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            selectionArgs,
            "${MediaStore.Audio.Albums.ALBUM} COLLATE NOCASE ASC",
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(MediaStore.Audio.Albums._ID)
            val albumIdx = cursor.getColumnIndex(MediaStore.Audio.Albums.ALBUM)
            val artistIdx = cursor.getColumnIndex(MediaStore.Audio.Albums.ARTIST)
            val countIdx = cursor.getColumnIndex(MediaStore.Audio.Albums.NUMBER_OF_SONGS)
            while (cursor.moveToNext()) {
                albums.add(
                    mapOf(
                        "_id" to if (idIdx >= 0) cursor.getLong(idIdx) else 0L,
                        "album" to if (albumIdx >= 0) cursor.getString(albumIdx) ?: "<unknown>" else "<unknown>",
                        "artist" to if (artistIdx >= 0) cursor.getString(artistIdx) else null,
                        "numsongs" to if (countIdx >= 0) cursor.getInt(countIdx) else 0,
                    ),
                )
            }
        }
        return albums
    }

    private fun queryArtists(
        selection: String? = null,
        selectionArgs: Array<String>? = null,
    ): List<Map<String, Any?>> {
        if (!hasAudioPermission()) return emptyList()
        val artists = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf(
            MediaStore.Audio.Artists._ID,
            MediaStore.Audio.Artists.ARTIST,
            MediaStore.Audio.Artists.NUMBER_OF_ALBUMS,
            MediaStore.Audio.Artists.NUMBER_OF_TRACKS,
        )
        activity.contentResolver.query(
            MediaStore.Audio.Artists.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            selectionArgs,
            "${MediaStore.Audio.Artists.ARTIST} COLLATE NOCASE ASC",
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(MediaStore.Audio.Artists._ID)
            val artistIdx = cursor.getColumnIndex(MediaStore.Audio.Artists.ARTIST)
            val albumsIdx = cursor.getColumnIndex(MediaStore.Audio.Artists.NUMBER_OF_ALBUMS)
            val tracksIdx = cursor.getColumnIndex(MediaStore.Audio.Artists.NUMBER_OF_TRACKS)
            while (cursor.moveToNext()) {
                artists.add(
                    mapOf(
                        "_id" to if (idIdx >= 0) cursor.getLong(idIdx) else 0L,
                        "artist" to if (artistIdx >= 0) cursor.getString(artistIdx) ?: "<unknown>" else "<unknown>",
                        "number_of_albums" to if (albumsIdx >= 0) cursor.getInt(albumsIdx) else 0,
                        "number_of_tracks" to if (tracksIdx >= 0) cursor.getInt(tracksIdx) else 0,
                    ),
                )
            }
        }
        return artists
    }

    /**
     * Fast single-pass genre aggregation on Android 11+ (API 30+) using
     * MediaStore.Audio.Media.GENRE / GENRE_ID (eliminates N+1 queries).
     * Falls back to MediaStore.Audio.Genres on API < 30.
     */
    private fun queryGenres(
        nameFilter: String? = null,
    ): List<Map<String, Any?>> {
        if (!hasAudioPermission()) return emptyList()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val counts = LinkedHashMap<Long, Pair<String, Int>>()
            val projection = arrayOf(
                MediaStore.Audio.Media.GENRE_ID,
                MediaStore.Audio.Media.GENRE,
            )
            val selection = if (nameFilter != null) {
                "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.GENRE} LIKE ?"
            } else {
                "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.GENRE_ID} IS NOT NULL"
            }
            val args = if (nameFilter != null) arrayOf("%$nameFilter%") else null

            activity.contentResolver.query(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                projection,
                selection,
                args,
                null,
            )?.use { cursor ->
                val idIdx = cursor.getColumnIndex(MediaStore.Audio.Media.GENRE_ID)
                val nameIdx = cursor.getColumnIndex(MediaStore.Audio.Media.GENRE)
                while (cursor.moveToNext()) {
                    if (idIdx < 0 || cursor.isNull(idIdx)) continue
                    val id = cursor.getLong(idIdx)
                    val name = if (nameIdx >= 0) cursor.getString(nameIdx)?.trim() ?: "" else ""
                    if (id <= 0L || name.isEmpty()) continue
                    val prev = counts[id]
                    counts[id] = name to ((prev?.second ?: 0) + 1)
                }
            }

            return counts.entries
                .sortedBy { it.value.first.lowercase() }
                .map { (id, pair) ->
                    mapOf(
                        "_id" to id,
                        "name" to pair.first,
                        "num_of_songs" to pair.second,
                    )
                }
        }

        // Legacy Android 7-10 fallback
        val genres = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf(
            MediaStore.Audio.Genres._ID,
            MediaStore.Audio.Genres.NAME,
        )
        val selection = if (nameFilter != null) "${MediaStore.Audio.Genres.NAME} LIKE ?" else null
        val args = if (nameFilter != null) arrayOf("%$nameFilter%") else null
        activity.contentResolver.query(
            MediaStore.Audio.Genres.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            args,
            "${MediaStore.Audio.Genres.NAME} COLLATE NOCASE ASC",
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(MediaStore.Audio.Genres._ID)
            val nameIdx = cursor.getColumnIndex(MediaStore.Audio.Genres.NAME)
            while (cursor.moveToNext()) {
                val id = if (idIdx >= 0) cursor.getLong(idIdx) else 0L
                val name = if (nameIdx >= 0) cursor.getString(nameIdx)?.trim() ?: "" else ""
                if (name.isEmpty()) continue
                val count = countGenreMembers(id)
                if (count <= 0) continue
                genres.add(
                    mapOf(
                        "_id" to id,
                        "name" to name,
                        "num_of_songs" to count,
                    ),
                )
            }
        }
        return genres
    }

    private fun countGenreMembers(genreId: Long): Int {
        return try {
            val uri = MediaStore.Audio.Genres.Members.getContentUri("external", genreId)
            activity.contentResolver.query(
                uri,
                arrayOf(MediaStore.Audio.Media._ID),
                "${MediaStore.Audio.Media.IS_MUSIC} != 0",
                null,
                null,
            )?.use { it.count } ?: 0
        } catch (_: Exception) {
            0
        }
    }

    private fun queryAudiosFrom(type: Int, where: Any?): List<Map<String, Any?>> {
        if (!hasAudioPermission() || where == null) return emptyList()
        return when (type) {
            0 -> querySongs(
                0,
                0,
                selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.ALBUM_ID} = ?",
                selectionArgs = arrayOf(where.toString()),
            )
            1 -> querySongs(
                0,
                0,
                selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.ARTIST_ID} = ?",
                selectionArgs = arrayOf(where.toString()),
            )
            2 -> {
                val genreId = (where as? Number)?.toLong() ?: where.toString().toLongOrNull() ?: return emptyList()
                val uri = MediaStore.Audio.Genres.Members.getContentUri("external", genreId)
                querySongs(
                    0,
                    0,
                    selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0",
                    selectionArgs = null,
                    uri = uri,
                )
            }
            else -> emptyList()
        }
    }

    private fun queryWithFilters(query: String, type: Int): List<Map<String, Any?>> {
        val trimmed = query.trim()
        if (trimmed.isEmpty() || !hasAudioPermission()) return emptyList()
        val like = "%$trimmed%"
        return when (type) {
            0 -> querySongs(
                0,
                0,
                selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND (" +
                    "${MediaStore.Audio.Media.TITLE} LIKE ? OR " +
                    "${MediaStore.Audio.Media.ARTIST} LIKE ? OR " +
                    "${MediaStore.Audio.Media.ALBUM} LIKE ?)",
                selectionArgs = arrayOf(like, like, like),
            )
            1 -> queryAlbums(
                selection = "${MediaStore.Audio.Albums.ALBUM} LIKE ? OR ${MediaStore.Audio.Albums.ARTIST} LIKE ?",
                selectionArgs = arrayOf(like, like),
            )
            2 -> queryArtists(
                selection = "${MediaStore.Audio.Artists.ARTIST} LIKE ?",
                selectionArgs = arrayOf(like),
            )
            3 -> queryGenres(nameFilter = trimmed)
            else -> emptyList()
        }
    }

    private fun queryArtwork(
        id: Long,
        type: Int,
        size: Int,
        quality: Int,
        format: Int,
    ): ByteArray? {
        if (id <= 0L || !hasAudioPermission()) return null
        val targetSize = size.coerceIn(64, 1024)
        val uri: Uri = when (type) {
            0 -> ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id) // AUDIO
            1 -> ContentUris.withAppendedId(MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI, id) // ALBUM
            2 -> {
                val firstAudioId = findFirstAudioId(MediaStore.Audio.Media.ARTIST_ID, id) ?: return null
                ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, firstAudioId)
            }
            3 -> {
                val firstAudioId = findFirstGenreAudioId(id) ?: return null
                ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, firstAudioId)
            }
            else -> ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val bitmap = activity.contentResolver.loadThumbnail(
                    uri,
                    Size(targetSize, targetSize),
                    null,
                )
                val out = ByteArrayOutputStream()
                val compressFormat = if (format == 1) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG
                bitmap.compress(compressFormat, quality.coerceIn(50, 100), out)
                bitmap.recycle()
                return out.toByteArray()
            } catch (_: Exception) {
                // Fall through to MediaMetadataRetriever fallback.
            }
        }

        val retriever = MediaMetadataRetriever()
        return try {
            val audioUri = if (type == 1) {
                val audioId = findFirstAudioId(MediaStore.Audio.Media.ALBUM_ID, id) ?: return null
                ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, audioId)
            } else {
                uri
            }
            retriever.setDataSource(activity, audioUri)
            retriever.embeddedPicture
        } catch (_: Exception) {
            null
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun findFirstAudioId(column: String, id: Long): Long? {
        return try {
            activity.contentResolver.query(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                arrayOf(MediaStore.Audio.Media._ID),
                "$column = ?",
                arrayOf(id.toString()),
                null,
            )?.use { c ->
                if (c.moveToFirst()) c.getLong(0) else null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun findFirstGenreAudioId(genreId: Long): Long? {
        return try {
            val uri = MediaStore.Audio.Genres.Members.getContentUri("external", genreId)
            activity.contentResolver.query(
                uri,
                arrayOf(MediaStore.Audio.Media._ID),
                null,
                null,
                null,
            )?.use { c ->
                if (c.moveToFirst()) c.getLong(0) else null
            }
        } catch (_: Exception) {
            null
        }
    }
}
