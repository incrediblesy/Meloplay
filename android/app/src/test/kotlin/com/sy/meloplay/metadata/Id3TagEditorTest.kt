package com.sy.meloplay.metadata

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.charset.StandardCharsets

class Id3TagEditorTest {
    @get:Rule
    val tempFolder = TemporaryFolder()

    @Test
    fun `stages ID3v2_3 MP3 preserving artwork and exact audio hash`() {
        val fakeAudio = ByteArray(128 * 1024) { i -> ((i * 31 + 7) and 0xFF).toByte() }
        val apicPayload = byteArrayOf(0x00, 'i'.code.toByte(), 'm'.code.toByte(), 0x00, 0x03, 0x00, 0xFF.toByte(), 0xD8.toByte(), 0x01, 0x02)
        val original = buildMp3WithId3v2(
            majorVersion = 3,
            frames = listOf(
                buildTextFrameV23("TIT2", "Old Title"),
                buildRawFrameV23("APIC", apicPayload),
            ),
            audioPayload = fakeAudio,
        )

        val src = tempFolder.newFile("source_v23.mp3").apply { writeBytes(original) }
        val staged = File(tempFolder.root, "staged_v23.mp3")

        val result = Mp3TagPatcher.stagePatchedMp3(
            sourceFile = src,
            stagedFile = staged,
            fields = TagFields(
                title = "Привет Мир 🎵",
                artist = "Артист",
                album = "Альбом",
                albumArtist = "Album Artist",
                genre = "Electronic",
                year = "2026",
                track = "3",
                disc = "1",
            ),
        )

        assertEquals(Mp3TagPatcher.StageStatus.STAGED, result.status)
        val originalAudio = result.originalAudio!!
        val stagedAudio = result.stagedAudio!!
        assertEquals(fakeAudio.size.toLong(), stagedAudio.audioLength)
        assertEquals(originalAudio.sha256Hex, stagedAudio.sha256Hex)

        // Verify staged file starts with ID3v2.3 and preserves APIC frame + audio bytes verbatim.
        val stagedBytes = staged.readBytes()
        assertEquals('I'.code.toByte(), stagedBytes[0])
        assertEquals('D'.code.toByte(), stagedBytes[1])
        assertEquals('3'.code.toByte(), stagedBytes[2])
        assertEquals(3.toByte(), stagedBytes[3])

        val audioStart = stagedAudio.audioOffset.toInt()
        assertArrayEquals(fakeAudio, stagedBytes.copyOfRange(audioStart, stagedBytes.size))
        // APIC frame ID must still be present in the header.
        val headerString = String(stagedBytes, 0, audioStart, StandardCharsets.ISO_8859_1)
        assertTrue(headerString.contains("APIC"))
        assertTrue(headerString.contains("TIT2"))
        assertTrue(headerString.contains("TYER"))
    }

    @Test
    fun `stages ID3v2_4 MP3 preserving v2_4 format and audio payload`() {
        val fakeAudio = ByteArray(64 * 1024) { i -> ((i * 17) and 0xFF).toByte() }
        val original = buildMp3WithId3v2(
            majorVersion = 4,
            frames = listOf(
                buildTextFrameV24("TIT2", "Old V24"),
                buildRawFrameV24("COMM", byteArrayOf(0x03, 'e'.code.toByte(), 'n'.code.toByte(), 'g'.code.toByte(), 0x00, 'o'.code.toByte(), 'k'.code.toByte())),
            ),
            audioPayload = fakeAudio,
        )

        val src = tempFolder.newFile("source_v24.mp3").apply { writeBytes(original) }
        val staged = File(tempFolder.root, "staged_v24.mp3")

        val result = Mp3TagPatcher.stagePatchedMp3(
            sourceFile = src,
            stagedFile = staged,
            fields = TagFields(title = "Updated V24", year = "2026"),
        )

        assertEquals(Mp3TagPatcher.StageStatus.STAGED, result.status)
        val stagedBytes = staged.readBytes()
        assertEquals(4.toByte(), stagedBytes[3]) // Kept ID3v2.4
        val audioStart = result.stagedAudio!!.audioOffset.toInt()
        assertArrayEquals(fakeAudio, stagedBytes.copyOfRange(audioStart, stagedBytes.size))
        val headerStr = String(stagedBytes, 0, audioStart, StandardCharsets.ISO_8859_1)
        assertTrue(headerStr.contains("COMM"))
        assertTrue(headerStr.contains("TDRC"))
    }

    @Test
    fun `stages untagged MP3 by prepending ID3v2_3 without altering audio`() {
        val fakeAudio = byteArrayOf(0xFF.toByte(), 0xFB.toByte(), 0x90.toByte(), 0x64.toByte()) + ByteArray(4096) { 0x55 }
        val src = tempFolder.newFile("untagged.mp3").apply { writeBytes(fakeAudio) }
        val staged = File(tempFolder.root, "staged_untagged.mp3")

        val result = Mp3TagPatcher.stagePatchedMp3(
            sourceFile = src,
            stagedFile = staged,
            fields = TagFields(title = "Fresh Track", artist = "Artist"),
        )

        assertEquals(Mp3TagPatcher.StageStatus.STAGED, result.status)
        val stagedAudio = result.stagedAudio!!
        assertEquals(fakeAudio.size.toLong(), stagedAudio.audioLength)
        val stagedBytes = staged.readBytes()
        assertArrayEquals(
            fakeAudio,
            stagedBytes.copyOfRange(stagedAudio.audioOffset.toInt(), stagedBytes.size),
        )
    }

    @Test
    fun `rejects unsynchronized, extended-header, encrypted-frame, and malformed MP3s safely`() {
        val fakeAudio = ByteArray(1024) { 0x42 }

        // 1. Unsynchronized header (flags = 0x80)
        val unsync = buildMp3WithId3v2(3, listOf(buildTextFrameV23("TIT2", "A")), fakeAudio, headerFlags = 0x80)
        val f1 = tempFolder.newFile("unsync.mp3").apply { writeBytes(unsync) }
        val r1 = Mp3TagPatcher.stagePatchedMp3(f1, File(tempFolder.root, "s1.mp3"), TagFields("B"))
        assertEquals(Mp3TagPatcher.StageStatus.UNSUPPORTED, r1.status)
        assertArrayEquals(unsync, f1.readBytes())

        // 2. Extended header (flags = 0x40)
        val ext = buildMp3WithId3v2(3, listOf(buildTextFrameV23("TIT2", "A")), fakeAudio, headerFlags = 0x40)
        val f2 = tempFolder.newFile("ext.mp3").apply { writeBytes(ext) }
        val r2 = Mp3TagPatcher.stagePatchedMp3(f2, File(tempFolder.root, "s2.mp3"), TagFields("B"))
        assertEquals(Mp3TagPatcher.StageStatus.UNSUPPORTED, r2.status)
        assertArrayEquals(ext, f2.readBytes())

        // 3. Encrypted/compressed preserved frame (flag2 != 0)
        val encFrame = buildRawFrameV23("PRIV", byteArrayOf(1, 2, 3), flag2 = 0x40)
        val enc = buildMp3WithId3v2(3, listOf(encFrame), fakeAudio)
        val f3 = tempFolder.newFile("enc.mp3").apply { writeBytes(enc) }
        val r3 = Mp3TagPatcher.stagePatchedMp3(f3, File(tempFolder.root, "s3.mp3"), TagFields("B"))
        assertEquals(Mp3TagPatcher.StageStatus.UNSUPPORTED, r3.status)

        // 4. Malformed frame ID
        val badFrame = buildRawFrameV23("t!@#", byteArrayOf(1, 2, 3))
        val bad = buildMp3WithId3v2(3, listOf(badFrame), fakeAudio)
        val f4 = tempFolder.newFile("bad.mp3").apply { writeBytes(bad) }
        val r4 = Mp3TagPatcher.stagePatchedMp3(f4, File(tempFolder.root, "s4.mp3"), TagFields("B"))
        assertEquals(Mp3TagPatcher.StageStatus.MALFORMED, r4.status)

        // 5. Empty audio payload
        val noAudio = buildMp3WithId3v2(3, listOf(buildTextFrameV23("TIT2", "A")), ByteArray(0))
        val f5 = tempFolder.newFile("no_audio.mp3").apply { writeBytes(noAudio) }
        val r5 = Mp3TagPatcher.stagePatchedMp3(f5, File(tempFolder.root, "s5.mp3"), TagFields("B"))
        assertEquals(Mp3TagPatcher.StageStatus.MALFORMED, r5.status)
    }

    @Test
    fun `recovery journal restores corrupted target and verifies full-file SHA-256 before cleanup`() {
        val originalBytes = buildMp3WithId3v2(
            3,
            listOf(buildTextFrameV23("TIT2", "Original")),
            ByteArray(8192) { i -> (i and 0xFF).toByte() },
        )
        val backupFile = tempFolder.newFile("backup.mp3").apply { writeBytes(originalBytes) }
        val targetFile = tempFolder.newFile("target.mp3").apply {
            // Simulate a crash mid-write leaving truncated/damaged bytes in target.
            writeBytes(originalBytes.copyOfRange(0, 120))
        }
        val journalFile = File(tempFolder.root, "journal_1.properties")
        val originalFullSha = Mp3TagPatcher.sha256File(backupFile)!!

        TagRecoveryJournal.write(
            journalFile,
            TagRecoveryJournal.Entry(
                uriString = "content://media/external/audio/media/42",
                backupPath = backupFile.absolutePath,
                backupFullSha256 = originalFullSha,
                stagedFullSha256 = "0000000000000000000000000000000000000000000000000000000000000000",
                expectedAudioSha256 = "abc",
                expectedAudioLength = 8192L,
            ),
        )

        // First simulate a failing restore write -> backup and journal MUST be retained.
        val failedRestore = TagRecoveryJournal.reconcileEntry(
            journalFile = journalFile,
            readTargetFullSha256 = { Mp3TagPatcher.sha256File(targetFile) },
            writeBackupToTarget = { false },
        )
        assertEquals(false, failedRestore)
        assertTrue(backupFile.exists())
        assertTrue(journalFile.exists())

        // Now perform a real restore -> target must match original byte-for-byte and cleanup runs.
        val succeededRestore = TagRecoveryJournal.reconcileEntry(
            journalFile = journalFile,
            readTargetFullSha256 = { Mp3TagPatcher.sha256File(targetFile) },
            writeBackupToTarget = { backup ->
                targetFile.writeBytes(backup.readBytes())
                true
            },
        )
        assertEquals(true, succeededRestore)
        assertArrayEquals(originalBytes, targetFile.readBytes())
        assertEquals(false, backupFile.exists())
        assertEquals(false, journalFile.exists())
    }

    @Test
    fun recoveryJournalRetainsCorruptJournalAndBackupHashMismatch() {
        val corruptJournal = tempFolder.newFile("journal_corrupt.properties")
        corruptJournal.writeText("uri=content://incomplete\n")
        assertEquals(
            false,
            TagRecoveryJournal.reconcileEntry(
                journalFile = corruptJournal,
                readTargetFullSha256 = { "deadbeef" },
                writeBackupToTarget = { true },
            ),
        )
        assertTrue(corruptJournal.exists())

        val backupFile = tempFolder.newFile("backup_corrupt.mp3")
        backupFile.writeBytes(byteArrayOf(1, 2, 3, 4))
        val journalFile = File(tempFolder.root, "journal_mismatch.properties")
        TagRecoveryJournal.write(
            journalFile,
            TagRecoveryJournal.Entry(
                uriString = "content://media/external/audio/media/99",
                backupPath = backupFile.absolutePath,
                backupFullSha256 = "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
                stagedFullSha256 = "0000000000000000000000000000000000000000000000000000000000000000",
                expectedAudioSha256 = "abc",
                expectedAudioLength = 4L,
            ),
        )
        var writeAttempted = false
        assertEquals(
            false,
            TagRecoveryJournal.reconcileEntry(
                journalFile = journalFile,
                readTargetFullSha256 = { "11111111" },
                writeBackupToTarget = {
                    writeAttempted = true
                    true
                },
            ),
        )
        assertEquals(false, writeAttempted)
        assertTrue(backupFile.exists())
        assertTrue(journalFile.exists())
    }

    @Test
    fun `recovery journal never overwrites a newer edit that preserves the audio payload`() {
        val originalAudio = ByteArray(8192) { i -> ((i * 13 + 5) and 0xFF).toByte() }
        val originalBytes = buildMp3WithId3v2(
            3,
            listOf(buildTextFrameV23("TIT2", "Original")),
            originalAudio,
        )
        val newerBytes = buildMp3WithId3v2(
            3,
            listOf(buildTextFrameV23("TIT2", "Newer Successful Edit")),
            originalAudio,
        )
        val backupFile = tempFolder.newFile("backup_newer.mp3").apply { writeBytes(originalBytes) }
        val targetFile = tempFolder.newFile("target_newer.mp3").apply { writeBytes(newerBytes) }
        val journalFile = File(tempFolder.root, "journal_newer.properties")
        val originalFingerprint = Mp3TagPatcher.verifyAudioPayload(backupFile)!!

        TagRecoveryJournal.write(
            journalFile,
            TagRecoveryJournal.Entry(
                uriString = "content://media/external/audio/media/77",
                backupPath = backupFile.absolutePath,
                backupFullSha256 = Mp3TagPatcher.sha256File(backupFile)!!,
                stagedFullSha256 = "0000000000000000000000000000000000000000000000000000000000000000",
                expectedAudioSha256 = originalFingerprint.sha256Hex,
                expectedAudioLength = originalFingerprint.audioLength,
            ),
        )

        var writeAttempted = false
        val resolved = TagRecoveryJournal.reconcileEntry(
            journalFile = journalFile,
            readTargetFullSha256 = { Mp3TagPatcher.sha256File(targetFile) },
            writeBackupToTarget = { backup ->
                writeAttempted = true
                targetFile.writeBytes(backup.readBytes())
                true
            },
            readTargetAudioPayload = { Mp3TagPatcher.verifyAudioPayload(targetFile) },
        )

        assertTrue(resolved)
        assertFalse(writeAttempted)
        assertArrayEquals(newerBytes, targetFile.readBytes())
        assertFalse(backupFile.exists())
        assertFalse(journalFile.exists())
    }

    @Test
    fun `recovery journal fails closed instead of overwriting unrelated valid audio`() {
        val originalAudio = ByteArray(8192) { i -> (i and 0xFF).toByte() }
        val originalBytes = buildMp3WithId3v2(
            3,
            listOf(buildTextFrameV23("TIT2", "Original")),
            originalAudio,
        )
        val unrelatedAudio = ByteArray(8192) { i -> ((i + 1) and 0xFF).toByte() }
        val unrelatedBytes = buildMp3WithId3v2(
            3,
            listOf(buildTextFrameV23("TIT2", "Unrelated Track")),
            unrelatedAudio,
        )
        val backupFile = tempFolder.newFile("backup_unrelated.mp3").apply { writeBytes(originalBytes) }
        val targetFile = tempFolder.newFile("target_unrelated.mp3").apply { writeBytes(unrelatedBytes) }
        val journalFile = File(tempFolder.root, "journal_unrelated.properties")
        val originalFingerprint = Mp3TagPatcher.verifyAudioPayload(backupFile)!!

        TagRecoveryJournal.write(
            journalFile,
            TagRecoveryJournal.Entry(
                uriString = "content://media/external/audio/media/78",
                backupPath = backupFile.absolutePath,
                backupFullSha256 = Mp3TagPatcher.sha256File(backupFile)!!,
                stagedFullSha256 = "0000000000000000000000000000000000000000000000000000000000000000",
                expectedAudioSha256 = originalFingerprint.sha256Hex,
                expectedAudioLength = originalFingerprint.audioLength,
            ),
        )

        var writeAttempted = false
        val resolved = TagRecoveryJournal.reconcileEntry(
            journalFile = journalFile,
            readTargetFullSha256 = { Mp3TagPatcher.sha256File(targetFile) },
            writeBackupToTarget = { backup ->
                writeAttempted = true
                targetFile.writeBytes(backup.readBytes())
                true
            },
            readTargetAudioPayload = { Mp3TagPatcher.verifyAudioPayload(targetFile) },
        )

        assertFalse(resolved)
        assertFalse(writeAttempted)
        assertArrayEquals(unrelatedBytes, targetFile.readBytes())
        assertTrue(backupFile.exists())
        assertTrue(journalFile.exists())
        // Stale temp journal must never remain after atomic write.
        assertFalse(File(tempFolder.root, journalFile.name + TagRecoveryJournal.TEMP_SUFFIX).exists())
    }

    @Test
    fun `recovery journal still restores truncated partial target with audio fingerprint guard`() {
        val originalAudio = ByteArray(8192) { i -> ((i * 7) and 0xFF).toByte() }
        val originalBytes = buildMp3WithId3v2(
            3,
            listOf(buildTextFrameV23("TIT2", "Partial")),
            originalAudio,
        )
        val backupFile = tempFolder.newFile("backup_partial.mp3").apply { writeBytes(originalBytes) }
        val targetFile = tempFolder.newFile("target_partial.mp3").apply {
            writeBytes(originalBytes.copyOfRange(0, 120))
        }
        val journalFile = File(tempFolder.root, "journal_partial.properties")
        val originalFingerprint = Mp3TagPatcher.verifyAudioPayload(backupFile)!!

        TagRecoveryJournal.write(
            journalFile,
            TagRecoveryJournal.Entry(
                uriString = "content://media/external/audio/media/79",
                backupPath = backupFile.absolutePath,
                backupFullSha256 = Mp3TagPatcher.sha256File(backupFile)!!,
                stagedFullSha256 = "0000000000000000000000000000000000000000000000000000000000000000",
                expectedAudioSha256 = originalFingerprint.sha256Hex,
                expectedAudioLength = originalFingerprint.audioLength,
            ),
        )

        val resolved = TagRecoveryJournal.reconcileEntry(
            journalFile = journalFile,
            readTargetFullSha256 = { Mp3TagPatcher.sha256File(targetFile) },
            writeBackupToTarget = { backup ->
                targetFile.writeBytes(backup.readBytes())
                true
            },
            readTargetAudioPayload = { Mp3TagPatcher.verifyAudioPayload(targetFile) },
        )

        assertTrue(resolved)
        assertArrayEquals(originalBytes, targetFile.readBytes())
        assertFalse(backupFile.exists())
        assertFalse(journalFile.exists())
    }

    @Test
    fun `recovery journal write is atomic and leaves no temporary file`() {
        val backupFile = tempFolder.newFile("backup_atomic.mp3").apply { writeBytes(byteArrayOf(1, 2, 3)) }
        val journalFile = File(tempFolder.root, "journal_atomic.properties")
        TagRecoveryJournal.write(
            journalFile,
            TagRecoveryJournal.Entry(
                uriString = "content://media/external/audio/media/80",
                backupPath = backupFile.absolutePath,
                backupFullSha256 = "aaaa",
                stagedFullSha256 = "bbbb",
                expectedAudioSha256 = "cccc",
                expectedAudioLength = 3L,
            ),
        )
        val readBack = TagRecoveryJournal.read(journalFile)
        assertNotNull(readBack)
        assertEquals("content://media/external/audio/media/80", readBack!!.uriString)
        assertFalse(File(tempFolder.root, journalFile.name + TagRecoveryJournal.TEMP_SUFFIX).exists())
        assertEquals(1, TagRecoveryJournal.listJournals(tempFolder.root).size)
    }

    private fun buildMp3WithId3v2(
        majorVersion: Int,
        frames: List<ByteArray>,
        audioPayload: ByteArray,
        headerFlags: Int = 0,
    ): ByteArray {
        val body = ByteArrayOutputStream()
        for (f in frames) body.write(f)
        val bodyBytes = body.toByteArray()
        val out = ByteArrayOutputStream()
        out.write('I'.code)
        out.write('D'.code)
        out.write('3'.code)
        out.write(majorVersion)
        out.write(0)
        out.write(headerFlags)
        writeSyncSafe(out, bodyBytes.size)
        out.write(bodyBytes)
        out.write(audioPayload)
        return out.toByteArray()
    }

    private fun buildTextFrameV23(id: String, text: String): ByteArray {
        val bytes = text.toByteArray(StandardCharsets.UTF_16LE)
        val payload = byteArrayOf(0x01, 0xFF.toByte(), 0xFE.toByte()) + bytes
        return buildRawFrameV23(id, payload)
    }

    private fun buildRawFrameV23(id: String, payload: ByteArray, flag1: Int = 0, flag2: Int = 0): ByteArray {
        val out = ByteArrayOutputStream()
        out.write(id.toByteArray(StandardCharsets.ISO_8859_1))
        out.write((payload.size shr 24) and 0xFF)
        out.write((payload.size shr 16) and 0xFF)
        out.write((payload.size shr 8) and 0xFF)
        out.write(payload.size and 0xFF)
        out.write(flag1)
        out.write(flag2)
        out.write(payload)
        return out.toByteArray()
    }

    private fun buildTextFrameV24(id: String, text: String): ByteArray {
        val bytes = text.toByteArray(StandardCharsets.UTF_8)
        val payload = byteArrayOf(0x03) + bytes
        return buildRawFrameV24(id, payload)
    }

    private fun buildRawFrameV24(id: String, payload: ByteArray, flag1: Int = 0, flag2: Int = 0): ByteArray {
        val out = ByteArrayOutputStream()
        out.write(id.toByteArray(StandardCharsets.ISO_8859_1))
        writeSyncSafe(out, payload.size)
        out.write(flag1)
        out.write(flag2)
        out.write(payload)
        return out.toByteArray()
    }

    private fun writeSyncSafe(out: ByteArrayOutputStream, value: Int) {
        out.write((value shr 21) and 0x7F)
        out.write((value shr 14) and 0x7F)
        out.write((value shr 7) and 0x7F)
        out.write(value and 0x7F)
    }
}
