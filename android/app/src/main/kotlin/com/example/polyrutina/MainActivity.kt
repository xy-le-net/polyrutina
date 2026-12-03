package com.example.polyrutina

import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.IOException
import java.util.UUID

class MainActivity : FlutterActivity() {
    private var archiveEventSink: EventChannel.EventSink? = null
    private val pendingArchiveUris = mutableListOf<Uri>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "polyrutina/incoming_archives",
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    archiveEventSink = events
                    val pending = pendingArchiveUris.toList()
                    pendingArchiveUris.clear()
                    pending.forEach(::copyArchiveAndSend)
                }

                override fun onCancel(arguments: Any?) {
                    archiveEventSink = null
                }
            },
        )
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "polyrutina/downloads",
        ).setMethodCallHandler { call, result ->
            if (call.method != "saveFile") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val sourcePath = call.argument<String>("sourcePath")
            val fileName = call.argument<String>("fileName")
            if (sourcePath.isNullOrBlank() || fileName.isNullOrBlank()) {
                result.error("invalid_arguments", "A source path and file name are required", null)
                return@setMethodCallHandler
            }

            try {
                result.success(saveToDownloads(File(sourcePath), fileName))
            } catch (error: Exception) {
                result.error("save_failed", error.message, null)
            }
        }
        val identityStore = InstallationIdentityStore(noBackupFilesDir)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "polyrutina/installation_identity",
        ).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "getOrCreateOriginKey" ->
                        result.success(identityStore.getOrCreateOriginKey())
                    "replaceOriginKey" ->
                        result.success(identityStore.replaceOriginKey())
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                result.error("identity_store_failed", error.message, null)
            }
        }
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        handleArchiveIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleArchiveIntent(intent)
    }

    private fun handleArchiveIntent(intent: Intent?) {
        if (intent == null) return
        val uris = when (intent.action) {
            Intent.ACTION_VIEW -> listOfNotNull(intent.data)
            Intent.ACTION_SEND -> listOfNotNull(readSingleUri(intent))
            Intent.ACTION_SEND_MULTIPLE -> readMultipleUris(intent)
            else -> emptyList()
        }
        if (uris.isEmpty()) return

        if (archiveEventSink == null) {
            pendingArchiveUris.addAll(uris)
        } else {
            uris.forEach(::copyArchiveAndSend)
        }
    }

    @Suppress("DEPRECATION")
    private fun readSingleUri(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }

    @Suppress("DEPRECATION")
    private fun readMultipleUris(intent: Intent): List<Uri> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                ?: emptyList()
        } else {
            intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
                ?: emptyList()
        }

    private fun copyArchiveAndSend(uri: Uri) {
        Thread {
            try {
                val archiveDirectory = File(
                    cacheDir,
                    "incoming_archives/${UUID.randomUUID()}",
                )
                if (!archiveDirectory.mkdirs() && !archiveDirectory.isDirectory) {
                    throw IOException("Could not create an archive cache directory")
                }
                val destination = File(archiveDirectory, archiveDisplayName(uri))
                val input = contentResolver.openInputStream(uri)
                    ?: throw IOException("Could not open the selected archive")
                input.use { source ->
                    destination.outputStream().use { output -> source.copyTo(output) }
                }
                runOnUiThread {
                    val sink = archiveEventSink
                    if (sink == null) {
                        pendingArchiveUris.add(uri)
                    } else {
                        sink.success(destination.absolutePath)
                    }
                }
            } catch (error: Exception) {
                runOnUiThread {
                    archiveEventSink?.error(
                        "archive_open_failed",
                        error.message ?: "Could not read the selected archive",
                        null,
                    )
                }
            }
        }.start()
    }

    private fun archiveDisplayName(uri: Uri): String {
        val sourceName = contentResolver.query(
            uri,
            arrayOf(OpenableColumns.DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                cursor.getString(cursor.getColumnIndexOrThrow(OpenableColumns.DISPLAY_NAME))
            } else {
                null
            }
        }
        val safeName = sourceName
            ?.substringAfterLast('/')
            ?.replace(Regex("""[\\:*?"<>|]"""), "_")
            ?.take(120)
            ?.takeIf { it.isNotBlank() }
            ?: "archive.zip"
        return if (safeName.endsWith(".zip", ignoreCase = true)) {
            safeName
        } else {
            "$safeName.zip"
        }
    }

    @Suppress("DEPRECATION")
    private fun saveToDownloads(source: File, requestedName: String): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw IOException("Public Downloads saving requires Android 10 or later")
        }
        if (!source.isFile || !source.canRead()) {
            throw IOException("The source file cannot be read")
        }

        val resolver = applicationContext.contentResolver
        val collection = MediaStore.Downloads.EXTERNAL_CONTENT_URI
        val relativePath = "${Environment.DIRECTORY_DOWNLOADS}/polyrutina/"
        val extension = requestedName.substringAfterLast('.', "")
        val stem = requestedName.substringBeforeLast('.', requestedName)
        var name = requestedName
        var suffix = 1
        while (downloadExists(collection, relativePath, name)) {
            name = if (extension.isEmpty()) {
                "${stem}_$suffix"
            } else {
                "${stem}_$suffix.$extension"
            }
            suffix++
        }

        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(
                MediaStore.MediaColumns.MIME_TYPE,
                if (extension.equals("zip", ignoreCase = true)) {
                    "application/zip"
                } else {
                    "application/octet-stream"
                },
            )
            put(MediaStore.MediaColumns.RELATIVE_PATH, relativePath)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(collection, values)
            ?: throw IOException("Could not create a file in Downloads")

        try {
            FileInputStream(source).use { input ->
                resolver.openOutputStream(uri)?.use { output ->
                    input.copyTo(output)
                } ?: throw IOException("Could not open the Downloads file")
            }
            val publishedValues = ContentValues().apply {
                put(MediaStore.MediaColumns.IS_PENDING, 0)
            }
            resolver.update(uri, publishedValues, null, null)
            return name
        } catch (error: Exception) {
            resolver.delete(uri, null, null)
            throw error
        }
    }

    private fun downloadExists(
        collection: Uri,
        relativePath: String,
        name: String,
    ): Boolean {
        val projection = arrayOf(MediaStore.MediaColumns._ID)
        val selection =
            "${MediaStore.MediaColumns.RELATIVE_PATH} = ? AND " +
                "${MediaStore.MediaColumns.DISPLAY_NAME} = ?"
        return contentResolver.query(
            collection,
            projection,
            selection,
            arrayOf(relativePath, name),
            null,
        )?.use { it.moveToFirst() } ?: false
    }
}
