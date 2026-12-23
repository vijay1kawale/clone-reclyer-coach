package com.eprbox.recyclecoach

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.eprbox.recyclecoach/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "share" -> {
                        val share = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                        }
                        startActivity(Intent.createChooser(share, null))
                        result.success(null)
                    }
                    "notificationSettings" -> {
                        startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        result.success(null)
                    }
                    "openMap" -> {
                        try {
                            val query = call.arguments as? String
                                ?: throw IllegalArgumentException("A map search needs an address.")
                            startActivity(Intent(Intent.ACTION_VIEW,
                                Uri.parse("geo:0,0?q=${Uri.encode(query)}")))
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("maps", error.message, null)
                        }
                    }
                    "openActivityPacket" -> {
                        try {
                            val url = call.arguments as? String
                                ?: throw IllegalArgumentException("An activity packet needs a URL.")
                            val uri = Uri.parse(url)
                            if (uri.scheme != "https" || uri.host != "cdn.recyclecoach.com") {
                                throw IllegalArgumentException("This activity packet URL is not allowed.")
                            }
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("activity_packet", error.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

}
