package com.devparadise.spindle

import android.Manifest
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.graphics.Color
import android.media.AudioManager
import android.media.MediaMetadataRetriever
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.view.Display
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : AudioServiceFragmentActivity() {
    private val channelName = "com.devparadise.spindle/media_scanner"
    private val permissionRequestCode = 4102
    private val folderPickerRequestCode = 4103
    private val backupPickerRequestCode = 4104
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingFolderResult: MethodChannel.Result? = null
    private var pendingBackupPickerResult: MethodChannel.Result? = null
    private var mediaChannel: MethodChannel? = null
    private var becomingNoisyReceiver: BroadcastReceiver? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        mediaChannel = channel
        registerBecomingNoisyReceiver()
        channel
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestAudioPermission" -> handleRequestPermission(result)
                    "queryMediaStoreAudio" -> handleQueryMediaStore(result)
                    "pickMusicFolder" -> handlePickMusicFolder(result)
                    "pickBackupFile" -> handlePickBackupFile(result)
                    "savePosterPng" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "Spindle_Poster.png"
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("INVALID_ARGS", "Missing PNG bytes", null)
                        } else {
                            handleSavePosterPng(bytes, fileName, result)
                        }
                    }
                    "moveTaskToBack" -> {
                        moveTaskToBack(true)
                        result.success(null)
                    }
                    "ensureUpdateNotificationChannel" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val nm = getSystemService(NotificationManager::class.java)
                            val ch = NotificationChannel(
                                "spindle_updates",
                                "App Updates",
                                NotificationManager.IMPORTANCE_DEFAULT,
                            ).apply {
                                description = "Notifications when a new Spindle release is available."
                            }
                            nm?.createNotificationChannel(ch)
                        }
                        result.success(null)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing APK path", null)
                        } else {
                            try {
                                val file = File(path)
                                val uri: Uri = FileProvider.getUriForFile(
                                    this,
                                    "${applicationContext.packageName}.fileprovider",
                                    file,
                                )
                                val intent = Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(uri, "application/vnd.android.package-archive")
                                    addFlags(
                                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                            Intent.FLAG_ACTIVITY_NEW_TASK,
                                    )
                                }
                                startActivity(intent)
                                result.success(null)
                            } catch (e: Exception) {
                                result.error("INSTALL_FAILED", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun registerBecomingNoisyReceiver() {
        if (becomingNoisyReceiver != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) {
                    mediaChannel?.invokeMethod("onBecomingNoisy", null)
                }
            }
        }
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(receiver, filter)
        }
        becomingNoisyReceiver = receiver
    }

    override fun onDestroy() {
        becomingNoisyReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: IllegalArgumentException) {
            }
        }
        becomingNoisyReceiver = null
        super.onDestroy()
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        requestHighRefreshRate()
    }

    /// Best-effort request for a high refresh rate on capable displays so
    /// animations and the waveform seekbar render smoothly. Silent on older
    /// or fixed-rate devices; the app keeps running at the default rate.
    private fun requestHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        try {
            val modes = display.supportedModes ?: return
            val highRateMode = modes.maxByOrNull { it.refreshRate }
            if (highRateMode != null) {
                val params = window.attributes
                params.preferredDisplayModeId = highRateMode.modeId
                window.setAttributes(params)
            }
        } catch (_: Exception) {
            // best-effort; keep the default refresh rate
        }
    }

    private fun requiredAudioPermission(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }

    private fun handleRequestPermission(result: MethodChannel.Result) {
        val permission = requiredAudioPermission()
        if (ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.success(false)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(this, arrayOf(permission), permissionRequestCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == permissionRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    private fun handlePickMusicFolder(result: MethodChannel.Result) {
        if (pendingFolderResult != null) {
            result.success(null)
            return
        }
        pendingFolderResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        @Suppress("DEPRECATION")
        startActivityForResult(intent, folderPickerRequestCode)
    }

    private fun handlePickBackupFile(result: MethodChannel.Result) {
        if (pendingBackupPickerResult != null) {
            result.success(null)
            return
        }
        pendingBackupPickerResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, backupPickerRequestCode)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == backupPickerRequestCode) {
            val result = pendingBackupPickerResult
            pendingBackupPickerResult = null
            if (result == null) return
            val docUri = data?.data
            if (resultCode != Activity.RESULT_OK || docUri == null) {
                result.success(null)
                return
            }
            ioExecutor.execute {
                try {
                    val destFile = File(cacheDir, "import_backup.mplaybackup")
                    contentResolver.openInputStream(docUri)?.use { input ->
                        destFile.outputStream().use { output ->
                            input.copyTo(output)
                        }
                    } ?: run {
                        runOnUiThread { result.success(null) }
                        return@execute
                    }
                    runOnUiThread { result.success(destFile.absolutePath) }
                } catch (_: Exception) {
                    runOnUiThread { result.success(null) }
                }
            }
            return
        }
        if (requestCode != folderPickerRequestCode) return
        val result = pendingFolderResult
        pendingFolderResult = null
        if (result == null) return
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null)
            return
        }
        val treeUri = data.data!!
        try {
            val takeFlags = data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
            contentResolver.takePersistableUriPermission(
                treeUri,
                if (takeFlags != 0) takeFlags else Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        } catch (_: SecurityException) {
            // Best-effort persistable SAF permission; continue resolving path.
        }
        val docId = DocumentsContract.getTreeDocumentId(treeUri)
        val parts = docId.split(":", limit = 2)
        val resolvedPath = if (parts.size == 2 && parts[0] == "primary") {
            val root = Environment.getExternalStorageDirectory().absolutePath
            if (parts[1].isEmpty()) root else "$root/${parts[1]}"
        } else if (parts.size == 2) {
            "/storage/${parts[0]}/${parts[1]}"
        } else {
            null
        }
        result.success(resolvedPath)
    }

    private fun handleQueryMediaStore(result: MethodChannel.Result) {
        val permission = requiredAudioPermission()
        if (ContextCompat.checkSelfPermission(this, permission) != PackageManager.PERMISSION_GRANTED) {
            result.success(emptyList<Map<String, Any?>>())
            return
        }

        ioExecutor.execute {
            val items = mutableListOf<Map<String, Any?>>()
            val artCacheDir = File(cacheDir, "embedded_art").apply { mkdirs() }
            val projection = mutableListOf(
                MediaStore.Audio.Media._ID,
                MediaStore.Audio.Media.TITLE,
                MediaStore.Audio.Media.ARTIST,
                MediaStore.Audio.Media.ALBUM,
                MediaStore.Audio.Media.DURATION,
                MediaStore.Audio.Media.DATA,
                MediaStore.Audio.Media.SIZE,
                MediaStore.Audio.Media.DATE_MODIFIED,
                MediaStore.Audio.Media.MIME_TYPE,
                MediaStore.Audio.Media.COMPOSER,
                MediaStore.Audio.Media.YEAR,
                MediaStore.Audio.Media.TRACK,
                MediaStore.Audio.Media.ALBUM_ID,
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                projection.add(MediaStore.Audio.Media.BITRATE)
                projection.add(MediaStore.Audio.Media.GENRE)
            }
            val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 OR ${MediaStore.Audio.Media.DURATION} >= 15000"
            val sortOrder = "${MediaStore.Audio.Media.TITLE} ASC"

            try {
                contentResolver.query(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    projection.toTypedArray(),
                    selection,
                    null,
                    sortOrder,
                )?.use { cursor ->
                    val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                    val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                    val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                    val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
                    val durationCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
                    val dataCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
                    val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
                    val modifiedCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_MODIFIED)
                    val mimeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.MIME_TYPE)
                    val composerCol = cursor.getColumnIndex(MediaStore.Audio.Media.COMPOSER)
                    val yearCol = cursor.getColumnIndex(MediaStore.Audio.Media.YEAR)
                    val trackCol = cursor.getColumnIndex(MediaStore.Audio.Media.TRACK)
                    val bitrateCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        cursor.getColumnIndex(MediaStore.Audio.Media.BITRATE)
                    } else {
                        -1
                    }
                    val genreCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        cursor.getColumnIndex(MediaStore.Audio.Media.GENRE)
                    } else {
                        -1
                    }

                    while (cursor.moveToNext()) {
                        val path = cursor.getString(dataCol) ?: continue
                        if (path.isEmpty()) continue
                        val id = cursor.getLong(idCol)
                        val title = cursor.getString(titleCol)?.takeIf { it.isNotBlank() }
                            ?: path.substringAfterLast('/').substringBeforeLast('.')
                        val artist = cursor.getString(artistCol)
                            ?.takeIf { it.isNotBlank() && it != "<unknown>" }
                            ?: "Unknown Artist"
                        val album = cursor.getString(albumCol)
                            ?.takeIf { it.isNotBlank() && it != "<unknown>" }
                        var composer = if (composerCol >= 0) {
                            cursor.getString(composerCol)?.takeIf { it.isNotBlank() && it != "<unknown>" }
                        } else {
                            null
                        }
                        var year = if (yearCol >= 0) cursor.getInt(yearCol).takeIf { it > 0 } else null
                        val rawTrack = if (trackCol >= 0) cursor.getInt(trackCol) else 0
                        val discNumber = if (rawTrack >= 1000) rawTrack / 1000 else null
                        val trackNumber = (rawTrack % 1000).takeIf { it > 0 }
                        var bitrateKbps = if (bitrateCol >= 0) {
                            cursor.getInt(bitrateCol).takeIf { it > 0 }?.let { it / 1000 }
                        } else {
                            null
                        }
                        var genre = if (genreCol >= 0) {
                            cursor.getString(genreCol)?.takeIf { it.isNotBlank() }
                        } else {
                            null
                        }
                        var sampleRate: Int? = null
                        val durationMs = cursor.getLong(durationCol).coerceAtLeast(0L)
                        val byteSize = cursor.getLong(sizeCol).coerceAtLeast(0L)
                        val mtimeMs = cursor.getLong(modifiedCol).coerceAtLeast(0L) * 1000L
                        val mime = cursor.getString(mimeCol)
                        val format = path.substringAfterLast('.', "").uppercase()
                            .takeIf { it.isNotEmpty() } ?: mime

                        var artworkUri: String? = null
                        var dominantColor: Int? = null
                        val artFile = File(artCacheDir, "$id.jpg")
                        if (artFile.exists() && artFile.length() > 0) {
                            artworkUri = "file://${artFile.absolutePath}"
                        } else {
                            val mmr = MediaMetadataRetriever()
                            try {
                                mmr.setDataSource(path)
                                mmr.embeddedPicture?.let { bytes ->
                                    if (bytes.isNotEmpty()) {
                                        artFile.writeBytes(bytes)
                                        artworkUri = "file://${artFile.absolutePath}"
                                        dominantColor = extractDominantColor(bytes)
                                    }
                                }
                                if (composer == null) {
                                    composer = mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_COMPOSER)
                                        ?.takeIf { it.isNotBlank() }
                                }
                                if (genre == null) {
                                    genre = mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_GENRE)
                                        ?.takeIf { it.isNotBlank() }
                                }
                                if (year == null) {
                                    year = mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_YEAR)
                                        ?.take(4)?.toIntOrNull()
                                }
                                if (bitrateKbps == null) {
                                    bitrateKbps = mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_BITRATE)
                                        ?.toIntOrNull()?.let { it / 1000 }
                                }
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                    sampleRate = mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_SAMPLERATE)
                                        ?.toIntOrNull()
                                }
                            } catch (_: Exception) {
                            } finally {
                                try {
                                    mmr.release()
                                } catch (_: Exception) {
                                }
                            }
                        }

                        items.add(
                            mapOf(
                                "id" to "mediastore:$id",
                                "sourceId" to "local",
                                "title" to title,
                                "artist" to artist,
                                "album" to album,
                                "composer" to composer,
                                "genre" to genre,
                                "year" to year,
                                "trackNumber" to trackNumber,
                                "discNumber" to discNumber,
                                "bitrate" to bitrateKbps,
                                "sampleRate" to sampleRate,
                                "durationMs" to durationMs,
                                "byteSize" to byteSize,
                                "mtimeMs" to mtimeMs,
                                "format" to format,
                                "uri" to "file://$path",
                                "artworkUri" to artworkUri,
                                "dominantColor" to dominantColor,
                                "isExplicit" to false,
                            ),
                        )
                    }
                }
                runOnUiThread { result.success(items) }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("MEDIA_STORE_ERROR", e.message, null)
                }
            }
        }
    }

    private fun extractDominantColor(bytes: ByteArray): Int? {
        return try {
            val opts = BitmapFactory.Options().apply { inSampleSize = 16 }
            val bmp = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts) ?: return null
            var bestScore = -1f
            var bestColor = Color.rgb(245, 158, 11)
            val hsv = FloatArray(3)
            for (y in 0 until bmp.height step 2) {
                for (x in 0 until bmp.width step 2) {
                    val px = bmp.getPixel(x, y)
                    Color.colorToHSV(px, hsv)
                    val lumWeight = 1f - kotlin.math.abs(hsv[2] - 0.55f) * 1.4f
                    val score = hsv[1] * lumWeight.coerceAtLeast(0.1f)
                    if (score > bestScore) {
                        bestScore = score
                        bestColor = px
                    }
                }
            }
            bmp.recycle()
            if (bestScore > 0.15f) (0xFF000000.toInt() or (bestColor and 0x00FFFFFF)) else null
        } catch (_: Exception) {
            null
        }
    }

    private fun handleSavePosterPng(
        bytes: ByteArray,
        fileName: String,
        result: MethodChannel.Result,
    ) {
        ioExecutor.execute {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val values = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                        put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                        put(
                            MediaStore.Images.Media.RELATIVE_PATH,
                            "${Environment.DIRECTORY_PICTURES}/Spindle",
                        )
                        put(MediaStore.Images.Media.IS_PENDING, 1)
                    }
                    val uri = contentResolver.insert(
                        MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                        values,
                    ) ?: throw IllegalStateException("MediaStore insert returned null")
                    contentResolver.openOutputStream(uri)?.use { out ->
                        out.write(bytes)
                        out.flush()
                    } ?: throw IllegalStateException("Unable to open MediaStore output stream")
                    values.clear()
                    values.put(MediaStore.Images.Media.IS_PENDING, 0)
                    contentResolver.update(uri, values, null, null)
                    runOnUiThread { result.success("Pictures/Spindle/$fileName") }
                } else {
                    @Suppress("DEPRECATION")
                    val picsDir = Environment.getExternalStoragePublicDirectory(
                        Environment.DIRECTORY_PICTURES,
                    )
                    val outDir = File(picsDir, "Spindle").apply {
                        if (!exists()) mkdirs()
                    }
                    val outFile = File(outDir, fileName)
                    outFile.writeBytes(bytes)
                    MediaScannerConnection.scanFile(
                        applicationContext,
                        arrayOf(outFile.absolutePath),
                        arrayOf("image/png"),
                        null,
                    )
                    runOnUiThread { result.success("Pictures/Spindle/$fileName") }
                }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("SAVE_POSTER_FAILED", e.message, null)
                }
            }
        }
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }
}
