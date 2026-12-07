package com.sy.meloplay

import android.content.ContentResolver
import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.provider.MediaStore
import java.io.ByteArrayOutputStream
import java.io.FileOutputStream
import java.nio.charset.StandardCharsets
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Lightweight ID3v2.3 UTF-16LE tag writer for MP3 files plus MediaStore metadata
 * synchronization. Preserves existing non-edited frames (including APIC artwork)
 * and awaits MediaScannerConnection completion before returning.
 */
object Id3TagEditor {
    private const val MAX_PATCHABLE_BYTES = 64 * 1024 * 1024 // 64 MB safety cap

    private val MANAGED_FRAMES = setOf(
        "TIT2",
        "TPE1",
        "TALB",
        "TPE2",
        "TCON",
        "TYER",
        "TDRC",
        "TRCK",
        "TPOS",
    )

    fun applyTags(
        context: Context,
        uri: Uri,
        path: String?,
        mimeType: String?,
        title: String,
        artist: String,
        album: String,
        albumArtist: String = "",
        genre: String = "",
        year: String = "",
        track: String = "",
        disc: String = "",
    ): Boolean {
        val resolver = context.contentResolver
        val isMp3 = (mimeType?.equals("audio/mpeg", ignoreCase = true) == true) ||
            (path?.endsWith(".mp3", ignoreCase = true) == true)

        var wroteFileTags = false
        if (isMp3) {
            wroteFileTags = tryPatchMp3Id3v2(
                resolver = resolver,
                uri = uri,
                title = title,
                artist = artist,
                album = album,
                albumArtist = albumArtist,
                genre = genre,
                year = year,
                track = track,
                disc = disc,
            )
        }

        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.TITLE, title)
            put(MediaStore.Audio.Media.ARTIST, artist)
            put(MediaStore.Audio.Media.ALBUM, album)
            val parsedYear = year.trim().toIntOrNull()
            if (parsedYear != null && parsedYear > 0) {
                put(MediaStore.Audio.Media.YEAR, parsedYear)
            }
        }
        val rowsUpdated = try {
            resolver.update(uri, values, null, null)
        } catch (_: Exception) {
            0
        }

        if (wroteFileTags && !path.isNullOrEmpty()) {
            val latch = CountDownLatch(1)
            MediaScannerConnection.scanFile(
                context,
                arrayOf(path),
                null,
            ) { _, _ ->
                latch.countDown()
            }
            try {
                latch.await(3, TimeUnit.SECONDS)
            } catch (_: InterruptedException) {
            }
        }

        return wroteFileTags || rowsUpdated > 0
    }

    private fun tryPatchMp3Id3v2(
        resolver: ContentResolver,
        uri: Uri,
        title: String,
        artist: String,
        album: String,
        albumArtist: String,
        genre: String,
        year: String,
        track: String,
        disc: String,
    ): Boolean {
        val originalBytes = try {
            resolver.openInputStream(uri)?.use { input ->
                val buffer = ByteArrayOutputStream()
                val chunk = ByteArray(16384)
                var total = 0
                while (true) {
                    val read = input.read(chunk)
                    if (read <= 0) break
                    total += read
                    if (total > MAX_PATCHABLE_BYTES) return false
                    buffer.write(chunk, 0, read)
                }
                buffer.toByteArray()
            } ?: return false
        } catch (_: Exception) {
            return false
        }

        val updatedBytes = buildPatchedMp3Bytes(
            bytes = originalBytes,
            title = title,
            artist = artist,
            album = album,
            albumArtist = albumArtist,
            genre = genre,
            year = year,
            track = track,
            disc = disc,
        ) ?: return false

        return try {
            resolver.openFileDescriptor(uri, "rw")?.use { pfd ->
                FileOutputStream(pfd.fileDescriptor).use { out ->
                    out.channel.truncate(0)
                    out.write(updatedBytes)
                    out.flush()
                }
            } != null
        } catch (_: Exception) {
            false
        }
    }

    private fun buildPatchedMp3Bytes(
        bytes: ByteArray,
        title: String,
        artist: String,
        album: String,
        albumArtist: String,
        genre: String,
        year: String,
        track: String,
        disc: String,
    ): ByteArray? {
        val preservedFrames = ByteArrayOutputStream()
        var audioOffset = 0

        if (bytes.size >= 10 &&
            bytes[0] == 'I'.code.toByte() &&
            bytes[1] == 'D'.code.toByte() &&
            bytes[2] == '3'.code.toByte()
        ) {
            val majorVersion = bytes[3].toInt() and 0xFF
            val flags = bytes[5].toInt() and 0xFF
            val unsync = (flags and 0x80) != 0
            val extendedHeader = (flags and 0x40) != 0
            if (unsync || extendedHeader || (majorVersion != 3 && majorVersion != 4)) {
                return null
            }
            val tagSize = decodeSyncSafeInt(bytes, 6)
            if (tagSize < 0 || 10 + tagSize > bytes.size) return null
            audioOffset = 10 + tagSize

            var pos = 10
            val end = audioOffset
            while (pos + 10 <= end) {
                if (bytes[pos] == 0.toByte()) break // padding
                val frameId = String(bytes, pos, 4, StandardCharsets.ISO_8859_1)
                val frameSize = if (majorVersion == 4) {
                    decodeSyncSafeInt(bytes, pos + 4)
                } else {
                    decodeBigEndianInt(bytes, pos + 4)
                }
                if (frameSize <= 0 || pos + 10 + frameSize > end) break

                if (!MANAGED_FRAMES.contains(frameId)) {
                    preservedFrames.write(bytes, pos, 4)
                    writeBigEndianInt(preservedFrames, frameSize)
                    preservedFrames.write(bytes, pos + 8, 2)
                    preservedFrames.write(bytes, pos + 10, frameSize)
                }
                pos += 10 + frameSize
            }
        }

        val newFrames = ByteArrayOutputStream()
        writeTextFrameV23(newFrames, "TIT2", title)
        if (artist.isNotEmpty()) writeTextFrameV23(newFrames, "TPE1", artist)
        if (album.isNotEmpty()) writeTextFrameV23(newFrames, "TALB", album)
        if (albumArtist.isNotEmpty()) writeTextFrameV23(newFrames, "TPE2", albumArtist)
        if (genre.isNotEmpty()) writeTextFrameV23(newFrames, "TCON", genre)
        if (year.isNotEmpty()) writeTextFrameV23(newFrames, "TYER", year)
        if (track.isNotEmpty()) writeTextFrameV23(newFrames, "TRCK", track)
        if (disc.isNotEmpty()) writeTextFrameV23(newFrames, "TPOS", disc)
        preservedFrames.writeTo(newFrames)

        val framesBytes = newFrames.toByteArray()
        val padding = 128
        val tagBodySize = framesBytes.size + padding

        val out = ByteArrayOutputStream(10 + tagBodySize + (bytes.size - audioOffset))
        out.write('I'.code)
        out.write('D'.code)
        out.write('3'.code)
        out.write(3) // ID3v2.3
        out.write(0)
        out.write(0) // flags
        writeSyncSafeInt(out, tagBodySize)
        out.write(framesBytes)
        out.write(ByteArray(padding))
        out.write(bytes, audioOffset, bytes.size - audioOffset)
        return out.toByteArray()
    }

    private fun writeTextFrameV23(out: ByteArrayOutputStream, frameId: String, text: String) {
        val textBytes = text.toByteArray(StandardCharsets.UTF_16LE)
        val payloadSize = 3 + textBytes.size // encoding (1) + BOM (2) + text
        out.write(frameId.toByteArray(StandardCharsets.ISO_8859_1))
        writeBigEndianInt(out, payloadSize)
        out.write(0)
        out.write(0)
        out.write(0x01) // UTF-16 with BOM
        out.write(0xFF)
        out.write(0xFE)
        out.write(textBytes)
    }

    private fun decodeSyncSafeInt(bytes: ByteArray, offset: Int): Int {
        return ((bytes[offset].toInt() and 0x7F) shl 21) or
            ((bytes[offset + 1].toInt() and 0x7F) shl 14) or
            ((bytes[offset + 2].toInt() and 0x7F) shl 7) or
            (bytes[offset + 3].toInt() and 0x7F)
    }

    private fun writeSyncSafeInt(out: ByteArrayOutputStream, value: Int) {
        out.write((value shr 21) and 0x7F)
        out.write((value shr 14) and 0x7F)
        out.write((value shr 7) and 0x7F)
        out.write(value and 0x7F)
    }

    private fun decodeBigEndianInt(bytes: ByteArray, offset: Int): Int {
        return ((bytes[offset].toInt() and 0xFF) shl 24) or
            ((bytes[offset + 1].toInt() and 0xFF) shl 16) or
            ((bytes[offset + 2].toInt() and 0xFF) shl 8) or
            (bytes[offset + 3].toInt() and 0xFF)
    }

    private fun writeBigEndianInt(out: ByteArrayOutputStream, value: Int) {
        out.write((value shr 24) and 0xFF)
        out.write((value shr 16) and 0xFF)
        out.write((value shr 8) and 0xFF)
        out.write(value and 0xFF)
    }
}
