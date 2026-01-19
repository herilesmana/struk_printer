package com.akademicoding.struk_printer

import android.content.Intent
import android.net.Uri
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.akademicoding.struk_printer/share"
    private var sharedImageUri: String? = null

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSharedImage" -> {
                    result.success(sharedImageUri)
                    sharedImageUri = null // Clear after reading
                }
                "readContentUri" -> {
                    val uri = call.argument<String>("uri")
                    if (uri != null) {
                        try {
                            val bytes = readBytesFromUri(uri)
                            result.success(bytes)
                        } catch (e: Exception) {
                            result.error("READ_ERROR", "Failed to read URI: ${e.message}", null)
                        }
                    } else {
                        result.error("INVALID_URI", "URI is null", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        
        // Handle initial intent
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        if (intent?.action == Intent.ACTION_SEND && intent.type?.startsWith("image/") == true) {
            val imageUri = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            sharedImageUri = imageUri?.toString()
        }
    }
    
    private fun readBytesFromUri(uriString: String): ByteArray? {
        return try {
            val uri = Uri.parse(uriString)
            val inputStream = contentResolver.openInputStream(uri) ?: return null
            val buffer = ByteArrayOutputStream()
            val data = ByteArray(1024)
            var count: Int
            
            while (inputStream.read(data, 0, data.size).also { count = it } != -1) {
                buffer.write(data, 0, count)
            }
            
            inputStream.close()
            buffer.toByteArray()
        } catch (e: Exception) {
            e.printStackTrace()
            null
        }
    }
}
