package com.dillon.loopnotes

import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.FileNotFoundException
import java.util.concurrent.Executors

/**
 * Backup file link for Google Drive backup (docs/spec/07-google-drive-backup.md).
 *
 * The user picks or creates one file through the system file picker (Storage
 * Access Framework, with Google Drive as the document provider). We keep a
 * persistable read/write grant so the app can overwrite it later without
 * asking again. Nothing here is Drive specific: any document provider works.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "loopnotes/backup_file"
    private val reqCreate = 7101
    private val reqOpen = 7102
    private val linkFlags = Intent.FLAG_GRANT_READ_URI_PERMISSION or
        Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION

    private val io = Executors.newSingleThreadExecutor()
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "create" -> pick(result, reqCreate) {
                        Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = call.argument<String>("mime") ?: "application/json"
                            putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                        }
                    }
                    "open" -> pick(result, reqOpen) {
                        Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                        }
                    }
                    "write" -> background(result) {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        val text = call.argument<String>("text") ?: ""
                        contentResolver.openOutputStream(uri, "wt").use { out ->
                            if (out == null) throw FileNotFoundException("no stream")
                            out.write(text.toByteArray(Charsets.UTF_8))
                            out.flush()
                        }
                        null
                    }
                    "read" -> background(result) {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        contentResolver.openInputStream(uri).use { input ->
                            if (input == null) throw FileNotFoundException("no stream")
                            String(input.readBytes(), Charsets.UTF_8)
                        }
                    }
                    "release" -> {
                        try {
                            contentResolver.releasePersistableUriPermission(
                                Uri.parse(call.argument<String>("uri")),
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                            )
                        } catch (ignored: Exception) {
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun pick(result: MethodChannel.Result, code: Int, intent: () -> Intent) {
        pending?.error("EBUSY", "Another file picker is open", null)
        pending = result
        val i = intent()
        i.addFlags(linkFlags)
        startActivityForResult(i, code)
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        io.execute {
            try {
                val value = work()
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                val code = when (e) {
                    is SecurityException -> "EPERM"
                    is FileNotFoundException -> "ENOENT"
                    else -> "EIO"
                }
                runOnUiThread { result.error(code, e.message, null) }
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != reqCreate && requestCode != reqOpen) return
        val result = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null) // cancelled
            return
        }
        try {
            contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
            result.success(
                mapOf(
                    "uri" to uri.toString(),
                    "name" to displayName(uri),
                    "authority" to (uri.authority ?: "")
                )
            )
        } catch (e: Exception) {
            result.error("EPERM", e.message, null)
        }
    }

    private fun displayName(uri: Uri): String {
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { c -> if (c.moveToFirst()) return c.getString(0) }
        } catch (ignored: Exception) {
        }
        return uri.lastPathSegment ?: "Backup file"
    }
}
