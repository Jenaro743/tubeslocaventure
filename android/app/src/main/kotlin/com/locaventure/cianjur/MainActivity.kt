package com.locaventure.cianjur

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.ContentValues
import android.content.Intent
import android.os.Environment
import android.provider.MediaStore
import android.net.Uri
import org.json.JSONArray

class MainActivity : FlutterActivity() {
    private val channelName = "com.locaventure.cianjur/local"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            val prefs = getSharedPreferences("locaventure_local", MODE_PRIVATE)
            val key = call.argument<String>("key") ?: ""
            when (call.method) {
                "read" -> {
                    val stored = prefs.getString(key, "[]") ?: "[]"
                    val values = JSONArray(stored)
                    result.success((0 until values.length()).map { values.getString(it) })
                }
                "write" -> {
                    val values = call.argument<List<String>>("value") ?: emptyList()
                    prefs.edit().putString(key, JSONArray(values).toString()).apply()
                    result.success(null)
                }
                "readString" -> result.success(prefs.getString(key, null))
                "writeString" -> {
                    prefs.edit().putString(key, call.argument<String>("value") ?: "").apply()
                    result.success(null)
                }
                "saveTicketPdf" -> {
                    val filename = call.argument<String>("filename")
                    val bytes = call.argument<ByteArray>("bytes")
                    if (filename.isNullOrBlank() || bytes == null || bytes.isEmpty()) {
                        result.error("INVALID_PDF", "Data e-tiket tidak valid", null)
                    } else {
                        var uri: Uri? = null
                        try {
                            val values = ContentValues().apply {
                                put(MediaStore.MediaColumns.DISPLAY_NAME, filename)
                                put(MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
                                put(
                                    MediaStore.MediaColumns.RELATIVE_PATH,
                                    "${Environment.DIRECTORY_DOWNLOADS}/Locaventure",
                                )
                                put(MediaStore.MediaColumns.IS_PENDING, 1)
                            }
                            val outputUri = contentResolver.insert(
                                MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                                values,
                            ) ?: throw IllegalStateException("Tidak dapat membuat file e-tiket")
                            uri = outputUri
                            val output = contentResolver.openOutputStream(outputUri)
                                ?: throw IllegalStateException("Tidak dapat membuka file unduhan")
                            output.use { it.write(bytes) }
                            val completed = ContentValues().apply {
                                put(MediaStore.MediaColumns.IS_PENDING, 0)
                            }
                            if (contentResolver.update(outputUri, completed, null, null) == 0) {
                                throw IllegalStateException("Tidak dapat menyelesaikan penyimpanan e-tiket")
                            }
                            result.success(outputUri.toString())
                        } catch (error: Exception) {
                            uri?.let { contentResolver.delete(it, null, null) }
                            result.error(
                                "SAVE_PDF_FAILED",
                                error.message ?: "Gagal menyimpan e-tiket",
                                null,
                            )
                        }
                    }
                }
                "share" -> {
                    val name = call.argument<String>("name") ?: "Destinasi Cianjur"
                    val description = call.argument<String>("description") ?: ""
                    val intent = Intent(Intent.ACTION_SEND).setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, "$name\n$description\n\nDibagikan melalui Locaventure")
                    startActivity(Intent.createChooser(intent, "Bagikan destinasi"))
                    result.success(null)
                }
                "maps" -> {
                    val latitude = call.argument<Double>("latitude")
                    val longitude = call.argument<Double>("longitude")
                    if (latitude == null || longitude == null) {
                        result.error("LOCATION_UNAVAILABLE", "Koordinat destinasi belum tersedia", null)
                    } else {
                        val uri = Uri.parse("https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude")
                        startActivity(Intent(Intent.ACTION_VIEW, uri))
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
