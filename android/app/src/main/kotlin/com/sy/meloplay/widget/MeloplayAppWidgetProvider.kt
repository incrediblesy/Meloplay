package com.sy.meloplay.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.os.Build
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import com.ryanheise.audioservice.MediaButtonReceiver
import com.sy.meloplay.MainActivity
import com.sy.meloplay.R
import java.io.File
import java.util.concurrent.Executors

class MeloplayAppWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val pendingResult = goAsync()
        val appContext = context.applicationContext
        val widgetIds = appWidgetIds.copyOf()
        widgetExecutor.execute {
            try {
                val manager = AppWidgetManager.getInstance(appContext)
                for (appWidgetId in widgetIds) {
                    updateWidget(appContext, manager, appWidgetId)
                }
            } catch (_: Exception) {
            } finally {
                pendingResult.finish()
            }
        }
    }

    companion object {
        private const val PREFS = "meloplay_widget_prefs"
        private const val KEY_TITLE = "title"
        private const val KEY_ARTIST = "artist"
        private const val KEY_PLAYING = "is_playing"
        private const val KEY_ART_PATH = "art_path"
        private const val KEY_HAS_MEDIA = "has_media"

        private val widgetExecutor = Executors.newSingleThreadExecutor()
        private val artworkCacheLock = Any()
        private var cachedArtKey: String? = null
        private var cachedRoundedBitmap: Bitmap? = null

        fun updateFromFlutter(
            context: Context,
            title: String,
            artist: String,
            isPlaying: Boolean,
            artPath: String?,
            hasMedia: Boolean,
        ) {
            val appContext = context.applicationContext
            widgetExecutor.execute {
                try {
                    updateFromFlutterInternal(
                        appContext,
                        title,
                        artist,
                        isPlaying,
                        artPath,
                        hasMedia,
                    )
                } catch (_: Exception) {
                }
            }
        }

        private fun updateFromFlutterInternal(
            context: Context,
            title: String,
            artist: String,
            isPlaying: Boolean,
            artPath: String?,
            hasMedia: Boolean,
        ) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val prevTitle = prefs.getString(KEY_TITLE, null)
            val prevArtist = prefs.getString(KEY_ARTIST, null)
            val prevArtPath = prefs.getString(KEY_ART_PATH, null)
            val prevHasMedia = prefs.getBoolean(KEY_HAS_MEDIA, false)

            prefs.edit()
                .putString(KEY_TITLE, title)
                .putString(KEY_ARTIST, artist)
                .putBoolean(KEY_PLAYING, isPlaying)
                .putString(KEY_ART_PATH, artPath)
                .putBoolean(KEY_HAS_MEDIA, hasMedia)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, MeloplayAppWidgetProvider::class.java),
            )
            if (ids.isEmpty()) return

            // If only play/pause state changed, use partiallyUpdateAppWidget
            // so the artwork ImageView is never re-inflated (zero flicker).
            val onlyPlayStateChanged =
                prevTitle == title &&
                    prevArtist == artist &&
                    prevArtPath == artPath &&
                    prevHasMedia == hasMedia &&
                    hasMedia

            if (onlyPlayStateChanged) {
                val delta = RemoteViews(context.packageName, R.layout.meloplay_widget)
                delta.setImageViewResource(
                    R.id.widget_play_pause,
                    if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
                )
                for (id in ids) {
                    manager.partiallyUpdateAppWidget(id, delta)
                }
                return
            }

            for (id in ids) {
                updateWidget(context, manager, id)
            }
        }

        private fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val hasMedia = prefs.getBoolean(KEY_HAS_MEDIA, false)
            val title = if (hasMedia) {
                prefs.getString(KEY_TITLE, "Meloplay") ?: "Meloplay"
            } else {
                "Meloplay"
            }
            val artist = if (hasMedia) {
                prefs.getString(KEY_ARTIST, "") ?: ""
            } else {
                "Open Meloplay"
            }
            val isPlaying = hasMedia && prefs.getBoolean(KEY_PLAYING, false)
            val artPath = if (hasMedia) prefs.getString(KEY_ART_PATH, null) else null

            val views = RemoteViews(context.packageName, R.layout.meloplay_widget)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_artist, artist)
            views.setImageViewResource(
                R.id.widget_play_pause,
                if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
            )

            // Rounded-corner artwork bitmap (RemoteViews ignores clipToOutline)
            val rounded = loadRoundedArtwork(artPath)
            if (rounded != null) {
                views.setImageViewBitmap(R.id.widget_artwork, rounded)
            } else {
                views.setImageViewResource(R.id.widget_artwork, R.drawable.ic_splash_logo)
            }

            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val openPending = PendingIntent.getActivity(context, 100, launchIntent, flags)
            views.setOnClickPendingIntent(R.id.widget_root, openPending)
            views.setOnClickPendingIntent(R.id.widget_artwork, openPending)
            views.setOnClickPendingIntent(R.id.widget_text_container, openPending)

            if (hasMedia) {
                views.setViewVisibility(R.id.widget_prev, View.VISIBLE)
                views.setViewVisibility(R.id.widget_next, View.VISIBLE)
                views.setOnClickPendingIntent(
                    R.id.widget_prev,
                    mediaButtonPendingIntent(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS, 101, flags),
                )
                views.setOnClickPendingIntent(
                    R.id.widget_play_pause,
                    mediaButtonPendingIntent(context, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, 102, flags),
                )
                views.setOnClickPendingIntent(
                    R.id.widget_next,
                    mediaButtonPendingIntent(context, KeyEvent.KEYCODE_MEDIA_NEXT, 103, flags),
                )
            } else {
                // Idle state: hide skip arrows and make Play launch Meloplay directly.
                views.setViewVisibility(R.id.widget_prev, View.GONE)
                views.setViewVisibility(R.id.widget_next, View.GONE)
                views.setOnClickPendingIntent(R.id.widget_play_pause, openPending)
            }

            manager.updateAppWidget(appWidgetId, views)
        }

        private fun loadRoundedArtwork(artPath: String?): Bitmap? {
            if (artPath.isNullOrEmpty()) return null
            val file = File(artPath)
            if (!file.exists()) return null

            val key = "${file.absolutePath}:${file.lastModified()}"
            synchronized(artworkCacheLock) {
                val existing = cachedRoundedBitmap
                if (cachedArtKey == key && existing != null && !existing.isRecycled) {
                    return existing
                }
            }

            return try {
                val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(file.absolutePath, opts)
                val maxDim = maxOf(opts.outWidth, opts.outHeight)
                val sample = if (maxDim > 256) maxDim / 256 else 1
                val raw = BitmapFactory.decodeFile(
                    file.absolutePath,
                    BitmapFactory.Options().apply { inSampleSize = sample.coerceAtLeast(1) },
                ) ?: return null

                val targetSize = 180
                val rounded = try {
                    createRoundedCenterCrop(raw, targetSize, 36f)
                } finally {
                    if (!raw.isRecycled) raw.recycle()
                }
                synchronized(artworkCacheLock) {
                    val previous = cachedRoundedBitmap
                    cachedArtKey = key
                    cachedRoundedBitmap = rounded
                    if (previous != null && previous !== rounded && !previous.isRecycled) {
                        previous.recycle()
                    }
                }
                rounded
            } catch (_: Exception) {
                null
            }
        }

        private fun createRoundedCenterCrop(
            source: Bitmap,
            size: Int,
            radiusPx: Float,
        ): Bitmap {
            val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(out)
            val shader = BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
            val scale = maxOf(
                size.toFloat() / source.width.coerceAtLeast(1),
                size.toFloat() / source.height.coerceAtLeast(1),
            )
            val dx = (size - source.width * scale) / 2f
            val dy = (size - source.height * scale) / 2f
            val matrix = Matrix().apply {
                setScale(scale, scale)
                postTranslate(dx, dy)
            }
            shader.setLocalMatrix(matrix)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.shader = shader }
            canvas.drawRoundRect(
                RectF(0f, 0f, size.toFloat(), size.toFloat()),
                radiusPx,
                radiusPx,
                paint,
            )
            return out
        }

        private fun mediaButtonPendingIntent(
            context: Context,
            keyCode: Int,
            requestCode: Int,
            flags: Int,
        ): PendingIntent {
            val intent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                component = ComponentName(context, MediaButtonReceiver::class.java)
                putExtra(
                    Intent.EXTRA_KEY_EVENT,
                    KeyEvent(KeyEvent.ACTION_DOWN, keyCode),
                )
            }
            return PendingIntent.getBroadcast(context, requestCode, intent, flags)
        }
    }
}
