package com.sy.meloplay.media

import android.content.ContentResolver
import android.content.ContentUris
import android.net.Uri
import android.os.Build
import android.provider.MediaStore

/**
 * Encapsulates background-threaded MediaStore queries for songs, albums,
 * artists, genres, collection lookups, and filtered search.
 */
internal class MediaStoreQueryHelper(
    private val resolver: ContentResolver,
    private val hasAudioPermission: () -> Boolean,
) {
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

    private fun escapeLike(value: String): String {
        val out = StringBuilder(value.length + 8)
        for (ch in value) {
            if (ch == '\\' || ch == '%' || ch == '_') {
                out.append('\\')
            }
            out.append(ch)
        }
        return out.toString()
    }

    private fun likeContains(value: String): String = "%${escapeLike(value)}%"

    private fun likeContainsSelection(column: String): String = "$column LIKE ? ESCAPE '\\'"

    fun querySongs(
        sortType: Int,
        orderType: Int,
        selection: String? = "${MediaStore.Audio.Media.IS_MUSIC} != 0",
        selectionArgs: Array<String>? = null,
        uri: Uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
    ): List<Map<String, Any?>> {
        if (!hasAudioPermission()) return emptyList()
        val songs = mutableListOf<Map<String, Any?>>()
        val sortOrder = resolveSongSortOrder(sortType, orderType)

        resolver.query(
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
                        "_size" to if (sizeIdx >= 0) cursor.getLong(sizeIdx) else 0L,
                        "album" to if (albumIdx >= 0) cursor.getString(albumIdx) else null,
                        "album_id" to if (albumIdIdx >= 0 && !cursor.isNull(albumIdIdx)) {
                            cursor.getLong(albumIdIdx)
                        } else {
                            null
                        },
                        "artist" to if (artistIdx >= 0) cursor.getString(artistIdx) else null,
                        "artist_id" to if (artistIdIdx >= 0 && !cursor.isNull(artistIdIdx)) {
                            cursor.getLong(artistIdIdx)
                        } else {
                            null
                        },
                        "album_artist" to if (albumArtistIdx >= 0) cursor.getString(albumArtistIdx) else null,
                        "genre" to if (genreIdx >= 0) cursor.getString(genreIdx) else null,
                        "genre_id" to if (genreIdIdx >= 0 && !cursor.isNull(genreIdIdx)) {
                            cursor.getLong(genreIdIdx)
                        } else {
                            null
                        },
                        "composer" to if (composerIdx >= 0) cursor.getString(composerIdx) else null,
                        "date_added" to if (dateAddedIdx >= 0) cursor.getLong(dateAddedIdx) else null,
                        "date_modified" to if (dateModIdx >= 0) cursor.getLong(dateModIdx) else null,
                        "duration" to if (durationIdx >= 0 && !cursor.isNull(durationIdx)) {
                            cursor.getInt(durationIdx)
                        } else {
                            null
                        },
                        "title" to if (titleIdx >= 0) cursor.getString(titleIdx) ?: displayNameWOExt else displayNameWOExt,
                        "track" to if (trackIdx >= 0 && !cursor.isNull(trackIdx)) {
                            cursor.getInt(trackIdx)
                        } else {
                            null
                        },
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

    fun queryAlbums(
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
        resolver.query(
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

    fun queryArtists(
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
        resolver.query(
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

    fun queryGenres(nameFilter: String? = null): List<Map<String, Any?>> {
        if (!hasAudioPermission()) return emptyList()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val counts = LinkedHashMap<Long, Pair<String, Int>>()
            val projection = arrayOf(
                MediaStore.Audio.Media.GENRE_ID,
                MediaStore.Audio.Media.GENRE,
            )
            val selection = if (nameFilter != null) {
                "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND " +
                    likeContainsSelection(MediaStore.Audio.Media.GENRE)
            } else {
                "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.GENRE_ID} IS NOT NULL"
            }
            val args = if (nameFilter != null) arrayOf(likeContains(nameFilter)) else null

            resolver.query(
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

        val genres = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf(
            MediaStore.Audio.Genres._ID,
            MediaStore.Audio.Genres.NAME,
        )
        val selection = if (nameFilter != null) {
            likeContainsSelection(MediaStore.Audio.Genres.NAME)
        } else {
            null
        }
        val args = if (nameFilter != null) arrayOf(likeContains(nameFilter)) else null
        resolver.query(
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
            resolver.query(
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

    fun queryAudiosFrom(type: Int, where: Any?): List<Map<String, Any?>> {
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

    fun queryWithFilters(query: String, type: Int): List<Map<String, Any?>> {
        val trimmed = query.trim()
        if (trimmed.isEmpty() || !hasAudioPermission()) return emptyList()
        val like = likeContains(trimmed)
        return when (type) {
            0 -> querySongs(
                0,
                0,
                selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND (" +
                    "${likeContainsSelection(MediaStore.Audio.Media.TITLE)} OR " +
                    "${likeContainsSelection(MediaStore.Audio.Media.ARTIST)} OR " +
                    "${likeContainsSelection(MediaStore.Audio.Media.ALBUM)})",
                selectionArgs = arrayOf(like, like, like),
            )
            1 -> queryAlbums(
                selection = "${likeContainsSelection(MediaStore.Audio.Albums.ALBUM)} OR " +
                    likeContainsSelection(MediaStore.Audio.Albums.ARTIST),
                selectionArgs = arrayOf(like, like),
            )
            2 -> queryArtists(
                selection = likeContainsSelection(MediaStore.Audio.Artists.ARTIST),
                selectionArgs = arrayOf(like),
            )
            3 -> queryGenres(nameFilter = trimmed)
            else -> emptyList()
        }
    }
}
