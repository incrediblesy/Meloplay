package com.sy.meloplay.metadata

import android.app.RecoverableSecurityException
import android.content.ContentResolver
import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.system.Os
import android.system.OsConstants
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.util.Properties
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Result status returned to Dart over `com.sy.meloplay/media_library`.
 */
enum class TagUpdateStatus(val wireValue: String) {
    EMBEDDED_WRITTEN("embedded_written"),
    MEDIASTORE_ONLY("mediastore_only"),
    UNSUPPORTED("unsupported"),
    PERMISSION_DENIED("permission_denied"),
    FAILED("failed"),
}

data class TagUpdateResult(
    val status: TagUpdateStatus,
    val detail: String? = null,
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "status" to status.wireValue,
        "detail" to detail,
    )
}

data class TagFields(
    val title: String,
    val artist: String = "",
    val album: String = "",
    val albumArtist: String = "",
    val genre: String = "",
    val year: String = "",
    val track: String = "",
    val disc: String = "",
)

/**
 * Pure-JVM, streaming MP3 ID3v2.3 / ID3v2.4 tag validator and staged patcher.
 *
 * Guarantees:
 * - Never loads the entire MP3 audio payload into memory.
 * - Rejects malformed, encrypted, compressed, unsynchronized, or extended-header tags
 *   without touching the source file.
 * - Preserves existing ID3v2 version (v2.3 stays v2.3, v2.4 stays v2.4) and all
 *   supported unrelated frames (including APIC artwork).
 * - Verifies exact audio payload byte length and SHA-256 hash on the staged output.
 */
object Mp3TagPatcher {
    private const val IO_BUFFER_SIZE = 32 * 1024
    private const val MAX_TAG_HEADER_BYTES = 16 * 1024 * 1024 // 16 MB max ID3 header (covers large art)
    private const val PADDING_BYTES = 128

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

    enum class StageStatus {
        STAGED,
        UNSUPPORTED,
        MALFORMED,
        IO_ERROR,
    }

    data class AudioFingerprint(
        val audioOffset: Long,
        val audioLength: Long,
        val sha256Hex: String,
    )

    data class StageResult(
        val status: StageStatus,
        val detail: String? = null,
        val originalAudio: AudioFingerprint? = null,
        val stagedAudio: AudioFingerprint? = null,
    )

    /**
     * Parses and validates [sourceFile]'s ID3v2 header (if present), writes a patched
     * candidate to [stagedFile] by streaming the audio payload, and verifies that the
     * staged audio payload has the exact same length and SHA-256 hash as [sourceFile].
     */
    fun stagePatchedMp3(
        sourceFile: File,
        stagedFile: File,
        fields: TagFields,
    ): StageResult {
        if (!sourceFile.exists() || !sourceFile.isFile) {
            return StageResult(StageStatus.IO_ERROR, "Source file missing")
        }
        val fileLength = sourceFile.length()
        if (fileLength <= 0L) {
            return StageResult(StageStatus.MALFORMED, "Empty audio file")
        }

        val parsed = try {
            parseAndValidateHeader(sourceFile, fileLength)
        } catch (e: Exception) {
            return StageResult(StageStatus.IO_ERROR, e.message)
        }

        if (parsed.errorStatus != null) {
            return StageResult(parsed.errorStatus, parsed.errorDetail)
        }

        val audioLength = fileLength - parsed.audioOffset
        if (audioLength <= 0L) {
            return StageResult(StageStatus.MALFORMED, "No audio payload after ID3 tag")
        }

        val targetVersion = parsed.majorVersion // 3 for v2.3 or untagged, 4 for v2.4
        val newTagBytes = buildTagHeader(
            majorVersion = targetVersion,
            fields = fields,
            preservedFrames = parsed.preservedFrames,
        )

        val originalDigest = MessageDigest.getInstance("SHA-256")
        var copiedAudioBytes = 0L

        try {
            FileInputStream(sourceFile).use { fis ->
                skipFully(fis, parsed.audioOffset)
                FileOutputStream(stagedFile).use { fos ->
                    val out = BufferedOutputStream(fos, IO_BUFFER_SIZE)
                    out.write(newTagBytes)
                    val buffer = ByteArray(IO_BUFFER_SIZE)
                    while (true) {
                        val read = fis.read(buffer)
                        if (read <= 0) break
                        originalDigest.update(buffer, 0, read)
                        out.write(buffer, 0, read)
                        copiedAudioBytes += read
                    }
                    out.flush()
                    fos.fd.sync()
                }
            }
        } catch (e: Exception) {
            stagedFile.delete()
            return StageResult(StageStatus.IO_ERROR, "Failed staging MP3: ${e.message}")
        }

        if (copiedAudioBytes != audioLength) {
            stagedFile.delete()
            return StageResult(StageStatus.IO_ERROR, "Audio byte count mismatch during staging")
        }

        val originalFp = AudioFingerprint(
            audioOffset = parsed.audioOffset,
            audioLength = copiedAudioBytes,
            sha256Hex = originalDigest.digest().toHex(),
        )

        val stagedFp = try {
            verifyAudioPayload(stagedFile)
        } catch (e: Exception) {
            stagedFile.delete()
            return StageResult(StageStatus.IO_ERROR, "Failed verifying staged MP3: ${e.message}")
        }

        if (stagedFp == null ||
            stagedFp.audioLength != originalFp.audioLength ||
            stagedFp.sha256Hex != originalFp.sha256Hex
        ) {
            stagedFile.delete()
            return StageResult(StageStatus.IO_ERROR, "Staged audio verification mismatch")
        }

        return StageResult(
            status = StageStatus.STAGED,
            originalAudio = originalFp,
            stagedAudio = stagedFp,
        )
    }

    /**
     * Computes the audio payload offset, length, and SHA-256 hash of [file], skipping
     * any valid leading ID3v2 header. Returns null if the leading ID3v2 header is invalid.
     */
    fun verifyAudioPayload(file: File): AudioFingerprint? {
        if (!file.exists() || !file.isFile) return null
        val fileLength = file.length()
        if (fileLength <= 0L) return null

        FileInputStream(file).use { fis ->
            val audioOffset = detectAudioOffset(fis, fileLength) ?: return null
            if (audioOffset >= fileLength) return null
            val digest = MessageDigest.getInstance("SHA-256")
            var total = 0L
            val buffer = ByteArray(IO_BUFFER_SIZE)
            while (true) {
                val read = fis.read(buffer)
                if (read <= 0) break
                digest.update(buffer, 0, read)
                total += read
            }
            return AudioFingerprint(
                audioOffset = audioOffset,
                audioLength = total,
                sha256Hex = digest.digest().toHex(),
            )
        }
    }

    /**
     * Computes audio fingerprint from an [InputStream] whose total length is unknown.
     */
    fun verifyAudioPayloadStream(input: InputStream): AudioFingerprint? {
        val buffered = BufferedInputStream(input, IO_BUFFER_SIZE)
        buffered.mark(10)
        val header = ByteArray(10)
        val headerRead = readFully(buffered, header)
        var audioOffset = 0L
        if (headerRead == 10 &&
            header[0] == 'I'.code.toByte() &&
            header[1] == 'D'.code.toByte() &&
            header[2] == '3'.code.toByte()
        ) {
            if (!isSyncSafe(header, 6)) return null
            val tagSize = decodeSyncSafeInt(header, 6)
            if (tagSize < 0) return null
            skipFully(buffered, tagSize.toLong())
            audioOffset = 10L + tagSize
        } else {
            buffered.reset()
        }

        val digest = MessageDigest.getInstance("SHA-256")
        var total = 0L
        val buffer = ByteArray(IO_BUFFER_SIZE)
        while (true) {
            val read = buffered.read(buffer)
            if (read <= 0) break
            digest.update(buffer, 0, read)
            total += read
        }
        if (total <= 0L) return null
        return AudioFingerprint(
            audioOffset = audioOffset,
            audioLength = total,
            sha256Hex = digest.digest().toHex(),
        )
    }

    private data class ParsedHeader(
        val majorVersion: Int = 3,
        val audioOffset: Long = 0L,
        val preservedFrames: ByteArray = ByteArray(0),
        val errorStatus: StageStatus? = null,
        val errorDetail: String? = null,
    )

    private fun parseAndValidateHeader(file: File, fileLength: Long): ParsedHeader {
        FileInputStream(file).use { fis ->
            val header = ByteArray(10)
            val read = readFully(fis, header)
            if (read < 10 ||
                header[0] != 'I'.code.toByte() ||
                header[1] != 'D'.code.toByte() ||
                header[2] != '3'.code.toByte()
            ) {
                // Untagged MP3: safe to prepend ID3v2.3.
                return ParsedHeader(majorVersion = 3, audioOffset = 0L)
            }

            val majorVersion = header[3].toInt() and 0xFF
            val flags = header[5].toInt() and 0xFF
            if (majorVersion != 3 && majorVersion != 4) {
                return ParsedHeader(
                    errorStatus = StageStatus.UNSUPPORTED,
                    errorDetail = "Unsupported ID3v2.$majorVersion tag",
                )
            }
            val unsync = (flags and 0x80) != 0
            val extendedHeader = (flags and 0x40) != 0
            val experimental = (flags and 0x20) != 0
            val footer = (flags and 0x10) != 0
            if (unsync || extendedHeader || experimental || footer) {
                return ParsedHeader(
                    errorStatus = StageStatus.UNSUPPORTED,
                    errorDetail = "Unsupported ID3v2 header flags: 0x${flags.toString(16)}",
                )
            }
            if (!isSyncSafe(header, 6)) {
                return ParsedHeader(
                    errorStatus = StageStatus.MALFORMED,
                    errorDetail = "Invalid ID3v2 syncsafe header size",
                )
            }
            val tagSize = decodeSyncSafeInt(header, 6)
            if (tagSize < 0 || tagSize > MAX_TAG_HEADER_BYTES || 10L + tagSize > fileLength) {
                return ParsedHeader(
                    errorStatus = StageStatus.MALFORMED,
                    errorDetail = "Invalid ID3v2 tag size: $tagSize",
                )
            }

            val tagBody = ByteArray(tagSize)
            if (readFully(fis, tagBody) != tagSize) {
                return ParsedHeader(
                    errorStatus = StageStatus.MALFORMED,
                    errorDetail = "Truncated ID3v2 tag body",
                )
            }

            val preserved = ByteArrayOutputStream()
            var pos = 0
            while (pos < tagSize) {
                if (tagBody[pos] == 0.toByte()) {
                    // Verify remaining bytes are zero padding (no hidden frames after corruption).
                    for (i in pos until tagSize) {
                        if (tagBody[i] != 0.toByte()) {
                            return ParsedHeader(
                                errorStatus = StageStatus.MALFORMED,
                                errorDetail = "Non-zero byte inside ID3 padding at offset $i",
                            )
                        }
                    }
                    break
                }
                if (pos + 10 > tagSize) {
                    return ParsedHeader(
                        errorStatus = StageStatus.MALFORMED,
                        errorDetail = "Truncated ID3 frame header at offset $pos",
                    )
                }

                val frameId = String(tagBody, pos, 4, StandardCharsets.ISO_8859_1)
                if (!isValidFrameId(frameId)) {
                    return ParsedHeader(
                        errorStatus = StageStatus.MALFORMED,
                        errorDetail = "Invalid ID3 frame ID: $frameId",
                    )
                }

                if (majorVersion == 4 && !isSyncSafe(tagBody, pos + 4)) {
                    return ParsedHeader(
                        errorStatus = StageStatus.MALFORMED,
                        errorDetail = "Invalid ID3v2.4 syncsafe frame size for $frameId",
                    )
                }
                val frameSize = if (majorVersion == 4) {
                    decodeSyncSafeInt(tagBody, pos + 4)
                } else {
                    decodeBigEndianInt(tagBody, pos + 4)
                }
                if (frameSize <= 0 || pos + 10L + frameSize > tagSize) {
                    return ParsedHeader(
                        errorStatus = StageStatus.MALFORMED,
                        errorDetail = "Invalid frame size $frameSize for $frameId",
                    )
                }

                val flag1 = tagBody[pos + 8].toInt() and 0xFF
                val flag2 = tagBody[pos + 9].toInt() and 0xFF
                if (!MANAGED_FRAMES.contains(frameId)) {
                    // Reject frames with compression, encryption, unsync, or data-length flags
                    // we do not explicitly decode/re-encode.
                    if (flag2 != 0) {
                        return ParsedHeader(
                            errorStatus = StageStatus.UNSUPPORTED,
                            errorDetail = "Unsupported frame format flags (0x${flag2.toString(16)}) on $frameId",
                        )
                    }
                    preserved.write(tagBody, pos, 4)
                    if (majorVersion == 4) {
                        writeSyncSafeInt(preserved, frameSize)
                    } else {
                        writeBigEndianInt(preserved, frameSize)
                    }
                    preserved.write(flag1)
                    preserved.write(flag2)
                    preserved.write(tagBody, pos + 10, frameSize)
                }
                pos += 10 + frameSize
            }

            return ParsedHeader(
                majorVersion = majorVersion,
                audioOffset = 10L + tagSize,
                preservedFrames = preserved.toByteArray(),
            )
        }
    }

    private fun buildTagHeader(
        majorVersion: Int,
        fields: TagFields,
        preservedFrames: ByteArray,
    ): ByteArray {
        val frames = ByteArrayOutputStream()
        writeTextFrame(frames, majorVersion, "TIT2", fields.title)
        if (fields.artist.isNotEmpty()) writeTextFrame(frames, majorVersion, "TPE1", fields.artist)
        if (fields.album.isNotEmpty()) writeTextFrame(frames, majorVersion, "TALB", fields.album)
        if (fields.albumArtist.isNotEmpty()) writeTextFrame(frames, majorVersion, "TPE2", fields.albumArtist)
        if (fields.genre.isNotEmpty()) writeTextFrame(frames, majorVersion, "TCON", fields.genre)
        if (fields.year.isNotEmpty()) {
            val yearFrame = if (majorVersion == 4) "TDRC" else "TYER"
            writeTextFrame(frames, majorVersion, yearFrame, fields.year)
        }
        if (fields.track.isNotEmpty()) writeTextFrame(frames, majorVersion, "TRCK", fields.track)
        if (fields.disc.isNotEmpty()) writeTextFrame(frames, majorVersion, "TPOS", fields.disc)
        frames.write(preservedFrames)

        val framesBytes = frames.toByteArray()
        val tagBodySize = framesBytes.size + PADDING_BYTES

        val out = ByteArrayOutputStream(10 + tagBodySize)
        out.write('I'.code)
        out.write('D'.code)
        out.write('3'.code)
        out.write(majorVersion)
        out.write(0)
        out.write(0)
        writeSyncSafeInt(out, tagBodySize)
        out.write(framesBytes)
        out.write(ByteArray(PADDING_BYTES))
        return out.toByteArray()
    }

    private fun writeTextFrame(
        out: ByteArrayOutputStream,
        majorVersion: Int,
        frameId: String,
        text: String,
    ) {
        out.write(frameId.toByteArray(StandardCharsets.ISO_8859_1))
        if (majorVersion == 4) {
            val textBytes = text.toByteArray(StandardCharsets.UTF_8)
            val payloadSize = 1 + textBytes.size
            writeSyncSafeInt(out, payloadSize)
            out.write(0)
            out.write(0)
            out.write(0x03) // UTF-8
            out.write(textBytes)
        } else {
            val textBytes = text.toByteArray(StandardCharsets.UTF_16LE)
            val payloadSize = 3 + textBytes.size
            writeBigEndianInt(out, payloadSize)
            out.write(0)
            out.write(0)
            out.write(0x01) // UTF-16 with BOM
            out.write(0xFF)
            out.write(0xFE)
            out.write(textBytes)
        }
    }

    private fun detectAudioOffset(fis: FileInputStream, fileLength: Long): Long? {
        val header = ByteArray(10)
        val read = readFully(fis, header)
        if (read < 10 ||
            header[0] != 'I'.code.toByte() ||
            header[1] != 'D'.code.toByte() ||
            header[2] != '3'.code.toByte()
        ) {
            fis.channel.position(0)
            return 0L
        }
        if (!isSyncSafe(header, 6)) return null
        val tagSize = decodeSyncSafeInt(header, 6)
        if (tagSize < 0 || 10L + tagSize > fileLength) return null
        skipFully(fis, tagSize.toLong())
        return 10L + tagSize
    }

    private fun isValidFrameId(id: String): Boolean {
        if (id.length != 4) return false
        for (ch in id) {
            val ok = (ch in 'A'..'Z') || (ch in '0'..'9')
            if (!ok) return false
        }
        return true
    }

    private fun isSyncSafe(bytes: ByteArray, offset: Int): Boolean {
        return (bytes[offset].toInt() and 0x80) == 0 &&
            (bytes[offset + 1].toInt() and 0x80) == 0 &&
            (bytes[offset + 2].toInt() and 0x80) == 0 &&
            (bytes[offset + 3].toInt() and 0x80) == 0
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

    private fun readFully(input: InputStream, dest: ByteArray): Int {
        var total = 0
        while (total < dest.size) {
            val read = input.read(dest, total, dest.size - total)
            if (read <= 0) break
            total += read
        }
        return total
    }

    private fun skipFully(input: InputStream, bytesToSkip: Long) {
        var remaining = bytesToSkip
        while (remaining > 0L) {
            val skipped = input.skip(remaining)
            if (skipped > 0L) {
                remaining -= skipped
            } else {
                if (input.read() == -1) break
                remaining -= 1L
            }
        }
    }

    /**
     * Computes full-file SHA-256 hex digest of [file].
     */
    fun sha256File(file: File): String? {
        if (!file.exists() || !file.isFile) return null
        return FileInputStream(file).use { sha256Stream(it) }
    }

    /**
     * Computes full-stream SHA-256 hex digest of [input].
     */
    fun sha256Stream(input: InputStream): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(IO_BUFFER_SIZE)
        while (true) {
            val read = input.read(buffer)
            if (read <= 0) break
            digest.update(buffer, 0, read)
        }
        return digest.digest().toHex()
    }

    private fun ByteArray.toHex(): String = joinToString("") { "%02x".format(it) }
}

/**
 * Pure-JVM persistent transaction journal for crash-safe MP3 tag writes.
 * Stored in persistent app storage (`noBackupFilesDir/tag_recovery`) so Android
 * cache eviction cannot discard an in-flight recovery backup.
 */
object TagRecoveryJournal {
    const val JOURNAL_PREFIX = "journal_"
    const val JOURNAL_SUFFIX = ".properties"

    data class Entry(
        val uriString: String,
        val backupPath: String,
        val backupFullSha256: String,
        val stagedFullSha256: String,
        val expectedAudioSha256: String,
        val expectedAudioLength: Long,
    )

    const val TEMP_SUFFIX = ".tmp"

    fun write(journalFile: File, entry: Entry) {
        val props = Properties().apply {
            setProperty("uri", entry.uriString)
            setProperty("backupPath", entry.backupPath)
            setProperty("backupFullSha256", entry.backupFullSha256)
            setProperty("stagedFullSha256", entry.stagedFullSha256)
            setProperty("expectedAudioSha256", entry.expectedAudioSha256)
            setProperty("expectedAudioLength", entry.expectedAudioLength.toString())
        }
        val tempFile = File(journalFile.parentFile, journalFile.name + TEMP_SUFFIX)
        try {
            FileOutputStream(tempFile).use { fos ->
                props.store(fos, "Meloplay MP3 Tag Recovery Journal")
                fos.flush()
                fos.fd.sync()
            }
            if (journalFile.exists() && !journalFile.delete()) {
                throw IOException("Failed removing previous recovery journal")
            }
            if (!tempFile.renameTo(journalFile)) {
                throw IOException("Failed atomically committing recovery journal")
            }
            syncDirectory(journalFile.parentFile)
        } catch (e: Exception) {
            tempFile.delete()
            throw e
        }
    }

    /**
     * Best-effort fsync of a directory entry so newly created/renamed/deleted
     * files are durable across power loss. Directory fsync is unsupported on
     * some desktop JVM platforms used by unit tests; failures are ignored there.
     */
    fun syncDirectory(dir: File?) {
        if (dir == null || !dir.isDirectory) return
        try {
            val fd = Os.open(dir.absolutePath, OsConstants.O_RDONLY, 0)
            try {
                Os.fsync(fd)
            } finally {
                Os.close(fd)
            }
        } catch (_: Throwable) {
            // Directory fsync is best-effort on unit-test JVMs and unsupported filesystems.
        }
    }

    fun read(journalFile: File): Entry? {
        if (!journalFile.exists() || !journalFile.isFile) return null
        return try {
            val props = Properties()
            FileInputStream(journalFile).use { props.load(it) }
            val uri = props.getProperty("uri")?.takeIf { it.isNotBlank() } ?: return null
            val backupPath = props.getProperty("backupPath")?.takeIf { it.isNotBlank() } ?: return null
            val backupFullSha = props.getProperty("backupFullSha256")?.takeIf { it.isNotBlank() } ?: return null
            val stagedFullSha = props.getProperty("stagedFullSha256")?.takeIf { it.isNotBlank() } ?: return null
            val audioSha = props.getProperty("expectedAudioSha256")?.takeIf { it.isNotBlank() } ?: return null
            val audioLen = props.getProperty("expectedAudioLength")?.toLongOrNull() ?: return null
            Entry(
                uriString = uri,
                backupPath = backupPath,
                backupFullSha256 = backupFullSha,
                stagedFullSha256 = stagedFullSha,
                expectedAudioSha256 = audioSha,
                expectedAudioLength = audioLen,
            )
        } catch (_: Exception) {
            null
        }
    }

    fun listJournals(recoveryDir: File): List<File> {
        if (!recoveryDir.exists() || !recoveryDir.isDirectory) return emptyList()
        return recoveryDir.listFiles { file ->
            file.isFile &&
                file.name.startsWith(JOURNAL_PREFIX) &&
                file.name.endsWith(JOURNAL_SUFFIX)
        }?.toList() ?: emptyList()
    }

    /**
     * Pure-JVM recovery reconciliation for a single [journalFile] against a
     * target file or URI abstraction. Returns `true` only when the target is
     * verified intact (either matching [Entry.stagedFullSha256] or restored and
     * verified against [Entry.backupFullSha256]) and the journal/backup have
     * been cleaned up.
     */
    fun reconcileEntry(
        journalFile: File,
        readTargetFullSha256: () -> String?,
        writeBackupToTarget: (File) -> Boolean,
        readTargetAudioPayload: (() -> Mp3TagPatcher.AudioFingerprint?)? = null,
    ): Boolean {
        val entry = read(journalFile) ?: return false
        val backupFile = File(entry.backupPath)
        val currentSha = readTargetFullSha256()

        // Target already matches either the committed staged file or the intact original.
        if (currentSha == entry.stagedFullSha256 || currentSha == entry.backupFullSha256) {
            cleanupArtifacts(journalFile, backupFile)
            return true
        }

        if (readTargetAudioPayload != null) {
            val currentAudio = readTargetAudioPayload()
            if (currentAudio != null &&
                currentAudio.audioLength == entry.expectedAudioLength &&
                currentAudio.sha256Hex == entry.expectedAudioSha256
            ) {
                // Target still carries the exact original audio payload, but its tags
                // changed (a newer successful edit). Never overwrite it with the old backup;
                // the stale transaction is resolved by discarding its artifacts.
                cleanupArtifacts(journalFile, backupFile)
                return true
            }
            if (currentAudio != null &&
                currentAudio.audioLength > 0L &&
                currentAudio.audioLength >= entry.expectedAudioLength
            ) {
                // Target is a complete, different audio file (unrelated/newer content).
                // Fail closed without overwriting it and retain the journal for inspection.
                return false
            }
        }

        // Target is damaged/partial: verify backup integrity before attempting restore.
        val backupSha = Mp3TagPatcher.sha256File(backupFile)
        if (backupSha != entry.backupFullSha256) {
            return false
        }

        val restored = writeBackupToTarget(backupFile)
        if (!restored) return false

        // Independently verify full-file SHA-256 of the restored target BEFORE
        // deleting the recovery backup or journal.
        val verifiedRestoredSha = readTargetFullSha256()
        if (verifiedRestoredSha != entry.backupFullSha256) {
            return false
        }

        cleanupArtifacts(journalFile, backupFile)
        return true
    }

    private fun cleanupArtifacts(journalFile: File, backupFile: File) {
        backupFile.delete()
        journalFile.delete()
        syncDirectory(journalFile.parentFile)
    }
}

/**
 * Android coordinator for crash-safe staged MP3 tag editing with persistent
 * transaction journaling, startup recovery, full-file SHA-256 verification,
 * and MediaStore synchronization.
 */
object Id3TagEditor {
    private const val IO_BUFFER_SIZE = 32 * 1024
    private val ioLock = Any()

    private fun recoveryDir(context: Context): File =
        File(context.noBackupFilesDir, "tag_recovery").apply { mkdirs() }

    /**
     * Reconciles any incomplete MP3 tag write transactions left behind after a
     * process crash or power loss. Safe to run on a background thread at startup
     * and serialized against active tag edits via [ioLock].
     */
    fun recoverPendingWrites(context: Context): Int = synchronized(ioLock) {
        val dir = recoveryDir(context)
        val resolver = context.contentResolver
        var recovered = 0
        for (journalFile in TagRecoveryJournal.listJournals(dir)) {
            val entry = TagRecoveryJournal.read(journalFile) ?: continue
            val uri = Uri.parse(entry.uriString)
            try {
                val ok = TagRecoveryJournal.reconcileEntry(
                    journalFile = journalFile,
                    readTargetFullSha256 = { readUriFullSha256(resolver, uri) },
                    writeBackupToTarget = { backup -> writeFileToUri(resolver, uri, backup) },
                    readTargetAudioPayload = { readUriAudioFingerprint(resolver, uri) },
                )
                if (ok) recovered++
            } catch (_: RecoverableSecurityException) {
                // Permission prompt not available at startup; keep journal for retry.
            } catch (_: Exception) {
                // Keep this journal and continue recovering other tracks.
            }
        }
        recovered
    }

    /**
     * Reconciles any pre-existing journal targeting [uri] before a new write.
     * Must be called while holding [ioLock]. Returns false (fail closed) if a
     * pending transaction for this URI cannot be safely reconciled.
     */
    private fun reconcilePendingJournalsForUri(
        dir: File,
        resolver: ContentResolver,
        uri: Uri,
    ): Boolean {
        val targetUri = uri.toString()
        for (journalFile in TagRecoveryJournal.listJournals(dir)) {
            val entry = TagRecoveryJournal.read(journalFile) ?: continue
            if (entry.uriString != targetUri) continue
            val ok = TagRecoveryJournal.reconcileEntry(
                journalFile = journalFile,
                readTargetFullSha256 = { readUriFullSha256(resolver, uri) },
                writeBackupToTarget = { backup -> writeFileToUri(resolver, uri, backup) },
                readTargetAudioPayload = { readUriAudioFingerprint(resolver, uri) },
            )
            if (!ok) return false
        }
        return true
    }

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
    ): TagUpdateResult {
        val resolver = context.contentResolver
        val isMp3 = (mimeType?.equals("audio/mpeg", ignoreCase = true) == true) ||
            (path?.endsWith(".mp3", ignoreCase = true) == true)

        val fields = TagFields(
            title = title,
            artist = artist,
            album = album,
            albumArtist = albumArtist,
            genre = genre,
            year = year,
            track = track,
            disc = disc,
        )

        if (isMp3) {
            val embeddedResult = trySafeStagedMp3Write(
                context = context,
                resolver = resolver,
                uri = uri,
                fields = fields,
            )
            if (embeddedResult.status != TagUpdateStatus.EMBEDDED_WRITTEN) {
                // Fail closed for unsafe/malformed/failed MP3 writes: never pretend
                // embedded tags were updated.
                return embeddedResult
            }
            val updateOutcome = updateMediaStore(resolver, uri, fields)
            val rescanned = rescanPath(context, path)
            if (updateOutcome.rowsUpdated <= 0 && !rescanned) {
                val reason = when {
                    updateOutcome.permissionDenied ->
                        updateOutcome.errorMessage ?: "Permission denied"
                    !updateOutcome.errorMessage.isNullOrBlank() -> updateOutcome.errorMessage
                    else -> "MediaStore update affected no rows"
                }
                return TagUpdateResult(
                    status = if (updateOutcome.permissionDenied) {
                        TagUpdateStatus.PERMISSION_DENIED
                    } else {
                        TagUpdateStatus.FAILED
                    },
                    detail = "Embedded tags written, but MediaStore metadata sync failed: $reason",
                )
            }
            return embeddedResult
        }

        // Non-MP3 formats: embedded writing is unsupported; update MediaStore only
        // and report that truthfully.
        val outcome = updateMediaStore(resolver, uri, fields)
        return when {
            outcome.rowsUpdated > 0 -> TagUpdateResult(TagUpdateStatus.MEDIASTORE_ONLY)
            outcome.permissionDenied -> TagUpdateResult(
                TagUpdateStatus.PERMISSION_DENIED,
                outcome.errorMessage,
            )
            else -> TagUpdateResult(
                TagUpdateStatus.FAILED,
                outcome.errorMessage ?: "MediaStore metadata update affected no rows",
            )
        }
    }

    private fun trySafeStagedMp3Write(
        context: Context,
        resolver: ContentResolver,
        uri: Uri,
        fields: TagFields,
    ): TagUpdateResult = synchronized(ioLock) {
        trySafeStagedMp3WriteUnlocked(context, resolver, uri, fields)
    }

    private fun trySafeStagedMp3WriteUnlocked(
        context: Context,
        resolver: ContentResolver,
        uri: Uri,
        fields: TagFields,
    ): TagUpdateResult {
        val dir = recoveryDir(context)
        if (!reconcilePendingJournalsForUri(dir, resolver, uri)) {
            return TagUpdateResult(
                TagUpdateStatus.FAILED,
                "Existing recovery journal for this track could not be reconciled",
            )
        }
        val stamp = System.currentTimeMillis()
        val backupFile = File(dir, "backup_$stamp.mp3")
        val stagedFile = File(dir, "staged_$stamp.mp3")
        val journalFile = File(dir, "${TagRecoveryJournal.JOURNAL_PREFIX}$stamp${TagRecoveryJournal.JOURNAL_SUFFIX}")

        try {
            // 1. Create a persistent recovery backup copy in noBackupFilesDir and
            //    compute its full-file SHA-256 digest before touching the target URI.
            var copiedBytes = 0L
            val opened = resolver.openInputStream(uri)?.use { input ->
                FileOutputStream(backupFile).use { fos ->
                    val out = BufferedOutputStream(fos, IO_BUFFER_SIZE)
                    copiedBytes = copyStream(input, out)
                    out.flush()
                    fos.fd.sync()
                }
                true
            } ?: false
            if (!opened) {
                backupFile.delete()
                stagedFile.delete()
                return TagUpdateResult(TagUpdateStatus.FAILED, "Could not open source stream")
            }

            if (copiedBytes <= 0L) {
                backupFile.delete()
                stagedFile.delete()
                return TagUpdateResult(TagUpdateStatus.FAILED, "Empty source file")
            }
            val backupFullSha256 = Mp3TagPatcher.sha256File(backupFile)
            if (backupFullSha256 == null) {
                backupFile.delete()
                stagedFile.delete()
                return TagUpdateResult(TagUpdateStatus.FAILED, "Failed hashing recovery backup")
            }

            // 2. Validate & stage the patched MP3 without touching the original URI.
            val stageResult = Mp3TagPatcher.stagePatchedMp3(
                sourceFile = backupFile,
                stagedFile = stagedFile,
                fields = fields,
            )
            when (stageResult.status) {
                Mp3TagPatcher.StageStatus.UNSUPPORTED -> {
                    backupFile.delete()
                    stagedFile.delete()
                    return TagUpdateResult(TagUpdateStatus.UNSUPPORTED, stageResult.detail)
                }
                Mp3TagPatcher.StageStatus.MALFORMED,
                Mp3TagPatcher.StageStatus.IO_ERROR -> {
                    backupFile.delete()
                    stagedFile.delete()
                    return TagUpdateResult(TagUpdateStatus.FAILED, stageResult.detail)
                }
                Mp3TagPatcher.StageStatus.STAGED -> Unit
            }

            val expectedAudio = stageResult.originalAudio
            if (expectedAudio == null) {
                backupFile.delete()
                stagedFile.delete()
                return TagUpdateResult(TagUpdateStatus.FAILED, "Missing audio fingerprint")
            }
            val stagedFullSha256 = Mp3TagPatcher.sha256File(stagedFile)
            if (stagedFullSha256 == null) {
                backupFile.delete()
                stagedFile.delete()
                return TagUpdateResult(TagUpdateStatus.FAILED, "Failed hashing staged candidate")
            }

            // Make both recovery artifacts durable before committing the journal.
            TagRecoveryJournal.syncDirectory(dir)

            // 3. Persist & fsync the transaction journal atomically BEFORE mutating the target URI.
            try {
                TagRecoveryJournal.write(
                    journalFile = journalFile,
                    entry = TagRecoveryJournal.Entry(
                        uriString = uri.toString(),
                        backupPath = backupFile.absolutePath,
                        backupFullSha256 = backupFullSha256,
                        stagedFullSha256 = stagedFullSha256,
                        expectedAudioSha256 = expectedAudio.sha256Hex,
                        expectedAudioLength = expectedAudio.audioLength,
                    ),
                )
            } catch (e: Exception) {
                // Journal write failed: discard all partial artifacts so no
                // half-transaction can be observed on a later startup.
                stagedFile.delete()
                backupFile.delete()
                journalFile.delete()
                File(journalFile.parentFile, journalFile.name + TagRecoveryJournal.TEMP_SUFFIX).delete()
                TagRecoveryJournal.syncDirectory(dir)
                return TagUpdateResult(
                    TagUpdateStatus.FAILED,
                    "Failed persisting recovery journal: ${e.message}",
                )
            }

            // 4. Write staged bytes into the authorized URI, then independently verify
            //    BOTH full-file SHA-256 AND audio payload SHA-256.
            val writeOk = writeFileToUri(resolver, uri, stagedFile)
            val verifiedAfterWrite = if (writeOk) {
                val finalFullSha = readUriFullSha256(resolver, uri)
                val finalAudioFp = readUriAudioFingerprint(resolver, uri)
                finalFullSha == stagedFullSha256 &&
                    finalAudioFp != null &&
                    finalAudioFp.audioLength == expectedAudio.audioLength &&
                    finalAudioFp.sha256Hex == expectedAudio.sha256Hex
            } else {
                false
            }

            if (!verifiedAfterWrite) {
                stagedFile.delete()
                val restoredAndVerified = TagRecoveryJournal.reconcileEntry(
                    journalFile = journalFile,
                    readTargetFullSha256 = { readUriFullSha256(resolver, uri) },
                    writeBackupToTarget = { backup -> writeFileToUri(resolver, uri, backup) },
                    readTargetAudioPayload = { readUriAudioFingerprint(resolver, uri) },
                )
                return if (restoredAndVerified) {
                    TagUpdateResult(
                        TagUpdateStatus.FAILED,
                        "Write verification failed; original audio restored and verified",
                    )
                } else {
                    // Retain persistent journal + backup in noBackupFilesDir for startup recovery.
                    TagUpdateResult(
                        TagUpdateStatus.FAILED,
                        "Write verification failed; persistent recovery backup retained",
                    )
                }
            }

            stagedFile.delete()
            backupFile.delete()
            journalFile.delete()
            TagRecoveryJournal.syncDirectory(dir)
            return TagUpdateResult(TagUpdateStatus.EMBEDDED_WRITTEN)
        } catch (e: RecoverableSecurityException) {
            stagedFile.delete()
            if (!journalFile.exists()) {
                backupFile.delete()
            }
            throw e
        } catch (e: SecurityException) {
            stagedFile.delete()
            if (!journalFile.exists()) {
                backupFile.delete()
            }
            return TagUpdateResult(TagUpdateStatus.PERMISSION_DENIED, e.message)
        } catch (e: Exception) {
            stagedFile.delete()
            // If journal exists, keep persistent backup + journal for startup recovery.
            if (!journalFile.exists()) {
                backupFile.delete()
            }
            return TagUpdateResult(TagUpdateStatus.FAILED, e.message)
        }
    }

    private fun readUriFullSha256(resolver: ContentResolver, uri: Uri): String? {
        return try {
            resolver.openInputStream(uri)?.use { Mp3TagPatcher.sha256Stream(it) }
        } catch (e: RecoverableSecurityException) {
            throw e
        } catch (_: Exception) {
            null
        }
    }

    private fun readUriAudioFingerprint(
        resolver: ContentResolver,
        uri: Uri,
    ): Mp3TagPatcher.AudioFingerprint? {
        return try {
            resolver.openInputStream(uri)?.use { input ->
                Mp3TagPatcher.verifyAudioPayloadStream(input)
            }
        } catch (e: RecoverableSecurityException) {
            throw e
        } catch (_: Exception) {
            null
        }
    }

    private fun writeFileToUri(
        resolver: ContentResolver,
        uri: Uri,
        source: File,
    ): Boolean {
        return try {
            resolver.openFileDescriptor(uri, "rw")?.use { pfd ->
                FileOutputStream(pfd.fileDescriptor).use { out ->
                    out.channel.position(0)
                    FileInputStream(source).use { fis ->
                        val written = copyStream(fis, out)
                        out.flush()
                        out.channel.truncate(written)
                        pfd.fileDescriptor.sync()
                        written == source.length()
                    }
                }
            } ?: false
        } catch (e: RecoverableSecurityException) {
            throw e
        } catch (_: Exception) {
            false
        }
    }

    private fun copyStream(input: InputStream, output: OutputStream): Long {
        val buffer = ByteArray(IO_BUFFER_SIZE)
        var total = 0L
        while (true) {
            val read = input.read(buffer)
            if (read <= 0) break
            output.write(buffer, 0, read)
            total += read
        }
        return total
    }

    private data class MediaStoreUpdateOutcome(
        val rowsUpdated: Int = 0,
        val errorMessage: String? = null,
        val permissionDenied: Boolean = false,
    )

    private fun parsePositiveInt(value: String): Int? {
        return value.substringBefore('/').trim().toIntOrNull()?.takeIf { it > 0 }
    }

    private fun updateMediaStore(
        resolver: ContentResolver,
        uri: Uri,
        fields: TagFields,
    ): MediaStoreUpdateOutcome {
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.TITLE, fields.title)
            put(MediaStore.Audio.Media.ARTIST, fields.artist)
            put(MediaStore.Audio.Media.ALBUM, fields.album)
            parsePositiveInt(fields.year)?.let {
                put(MediaStore.Audio.Media.YEAR, it)
            }
            parsePositiveInt(fields.track)?.let {
                put(MediaStore.Audio.Media.TRACK, it)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                put(MediaStore.Audio.Media.ALBUM_ARTIST, fields.albumArtist)
                put(MediaStore.Audio.Media.GENRE, fields.genre)
                parsePositiveInt(fields.disc)?.let {
                    put(MediaStore.Audio.Media.DISC_NUMBER, it)
                }
            }
        }
        return try {
            MediaStoreUpdateOutcome(
                rowsUpdated = resolver.update(uri, values, null, null),
            )
        } catch (e: RecoverableSecurityException) {
            throw e
        } catch (e: SecurityException) {
            MediaStoreUpdateOutcome(errorMessage = e.message, permissionDenied = true)
        } catch (e: Exception) {
            MediaStoreUpdateOutcome(errorMessage = e.message)
        }
    }

    private fun rescanPath(context: Context, path: String?): Boolean {
        if (path.isNullOrEmpty()) return false
        val latch = CountDownLatch(1)
        val scanned = AtomicBoolean(false)
        MediaScannerConnection.scanFile(
            context,
            arrayOf(path),
            null,
        ) { uri, _ ->
            if (uri != null) scanned.set(true)
            latch.countDown()
        }
        return try {
            val finished = latch.await(3, TimeUnit.SECONDS)
            finished && scanned.get()
        } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
            false
        }
    }
}
