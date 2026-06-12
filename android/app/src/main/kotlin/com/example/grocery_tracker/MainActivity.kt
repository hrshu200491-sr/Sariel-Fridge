package com.example.grocery_tracker

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingFileResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val prefs = getSharedPreferences("fridge_keeper_storage", MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fridge_keeper/storage")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "read" -> {
                        val key = call.argument<String>("key")
                        result.success(if (key == null) null else prefs.getString(key, null))
                    }
                    "write" -> {
                        val key = call.argument<String>("key")
                        val value = call.argument<String>("value")
                        if (key == null || value == null) {
                            result.error("bad_args", "key and value are required", null)
                        } else {
                            prefs.edit().putString(key, value).apply()
                            result.success(null)
                        }
                    }
                    "pickExcelFile" -> {
                        if (pendingFileResult != null) {
                            result.error("busy", "file picker is already open", null)
                            return@setMethodCallHandler
                        }
                        pendingFileResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf(
                                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                                    "application/vnd.ms-excel"
                                )
                            )
                        }
                        startActivityForResult(intent, 3001)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 3001) return
        val result = pendingFileResult ?: return
        pendingFileResult = null
        if (resultCode != Activity.RESULT_OK) {
            result.success(null)
            return
        }
        val uri: Uri? = data?.data
        if (uri == null) {
            result.success(null)
            return
        }
        try {
            contentResolver.openInputStream(uri).use { input ->
                if (input == null) {
                    result.success(null)
                } else {
                    result.success(input.readBytes())
                }
            }
        } catch (error: Exception) {
            result.error("read_failed", error.message, null)
        }
    }
}
