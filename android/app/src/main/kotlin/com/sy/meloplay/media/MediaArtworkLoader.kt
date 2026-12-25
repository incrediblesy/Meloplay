package com.sy.meloplay.media

import android.content.ContentUris
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import java.io.ByteArrayOutputStream

/**
 * Loads bounded, downsampled album/track/artist/genre artwork thumbnails off
 * the Android main thread using API 29+ [android.content.ContentResolver.loadThumbnail]
 * with a bounded [MediaMetadataRetriever] fallback.
 */
internal class MediaArtworkLoader(
    private val context: Context,
    private val hasAudioPermission: () -> Boolean,
) {
    private companion object {
        const val MAX_EMBEDDED_PICTURE_BYTES = 8 * 1024 * 1024
        const val MAX_OUTPUT_ARTWORK_BYTES = 2 * 1024 * 1024
        const val RAW_PASSTHROUGH_LIMIT_BYTES = 768 * 1024
    }

    fun queryArtwork(
        id: Long,
        type: Int,
        size: Int,
        quality: Int,
        format: Int,
    ): ByteArray? {
        if (id <= 0L || !hasAudioPermission()) return null
        val targetSize = size.coerceIn(64, 1440)
        val safeQuality = quality.coerceIn(50, 100)
        val compressFormat = if (format == 1) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG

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

        // For high-resolution artwork (e.g. full-screen / Immersive player),
        // prefer the original embedded picture from the audio file over
        // MediaStore's pre-cached thumbnail, which is often capped at ~512px.
        if (targetSize >= 600) {
            loadEmbeddedPicture(id, type, uri, targetSize, compressFormat, safeQuality)?.let {
                return it
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val bitmap = context.contentResolver.loadThumbnail(
                    uri,
                    Size(targetSize, targetSize),
                    null,
                )
                try {
                    return compressBounded(bitmap, compressFormat, safeQuality)
                } finally {
                    if (!bitmap.isRecycled) bitmap.recycle()
                }
            } catch (_: Exception) {
                // Fall through to MediaMetadataRetriever fallback.
            }
        }

        return loadEmbeddedPicture(id, type, uri, targetSize, compressFormat, safeQuality)
    }

    private fun loadEmbeddedPicture(
        id: Long,
        type: Int,
        uri: Uri,
        targetSize: Int,
        compressFormat: Bitmap.CompressFormat,
        safeQuality: Int,
    ): ByteArray? {
        val retriever = MediaMetadataRetriever()
        return try {
            val audioUri = if (type == 1) {
                val audioId = findFirstAudioId(MediaStore.Audio.Media.ALBUM_ID, id) ?: return null
                ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, audioId)
            } else {
                uri
            }
            retriever.setDataSource(context, audioUri)
            val raw = retriever.embeddedPicture ?: return null
            if (raw.size > MAX_EMBEDDED_PICTURE_BYTES) return null
            downsampleIfNeeded(raw, targetSize, compressFormat, safeQuality)
        } catch (_: Exception) {
            null
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }

    /**
     * Downsamples oversized embedded artwork so Binder IPC payloads stay bounded.
     */
    private fun downsampleIfNeeded(
        raw: ByteArray,
        targetSize: Int,
        compressFormat: Bitmap.CompressFormat,
        quality: Int,
    ): ByteArray? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(raw, 0, raw.size, bounds)
        val width = bounds.outWidth
        val height = bounds.outHeight
        if (width <= 0 || height <= 0) return raw
        val maxDimension = maxOf(width, height)
        if (maxDimension <= targetSize && raw.size <= RAW_PASSTHROUGH_LIMIT_BYTES) {
            return raw
        }
        var sampleSize = 1
        while ((maxDimension / (sampleSize * 2)) >= targetSize) {
            sampleSize *= 2
        }
        val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
        val bitmap = BitmapFactory.decodeByteArray(raw, 0, raw.size, decodeOpts) ?: return raw
        return try {
            compressBounded(bitmap, compressFormat, quality)
        } finally {
            if (!bitmap.isRecycled) bitmap.recycle()
        }
    }

    /**
     * Compresses [bitmap] while enforcing a hard cap on the encoded byte size.
     * JPEG outputs are retried at lower quality before giving up; PNG cannot be
     * quality-adjusted so an oversized result is rejected.
     */
    private fun compressBounded(
        bitmap: Bitmap,
        compressFormat: Bitmap.CompressFormat,
        quality: Int,
    ): ByteArray? {
        var attemptQuality = quality.coerceIn(50, 100)
        val out = ByteArrayOutputStream()
        while (true) {
            out.reset()
            val wrote = bitmap.compress(compressFormat, attemptQuality, out)
            if (!wrote) return null
            if (out.size() <= MAX_OUTPUT_ARTWORK_BYTES) {
                return out.toByteArray()
            }
            if (compressFormat == Bitmap.CompressFormat.PNG || attemptQuality <= 50) {
                return null
            }
            attemptQuality = (attemptQuality - 15).coerceAtLeast(50)
        }
    }

    private fun findFirstAudioId(column: String, id: Long): Long? {
        return try {
            context.contentResolver.query(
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
            context.contentResolver.query(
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
