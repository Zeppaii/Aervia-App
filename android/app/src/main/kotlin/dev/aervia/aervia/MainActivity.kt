package dev.aervia.aervia

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.content.ActivityNotFoundException

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.aervia/itinerary")
            .setMethodCallHandler { call, result ->
                val text = call.arguments as? String
                if (call.method != "share" || text == null) {
                    result.notImplemented()
                } else {
                    val intent = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    try {
                        startActivity(Intent.createChooser(intent, null))
                        result.success(null)
                    } catch (_: ActivityNotFoundException) {
                        result.error("unavailable", "Share sheet unavailable", null)
                    }
                }
            }
    }
}
