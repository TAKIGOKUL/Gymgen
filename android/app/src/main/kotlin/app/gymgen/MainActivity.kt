package app.gymgen

import android.content.Intent
import android.net.Uri
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "gymgen/system").setMethodCallHandler { call, result ->
            when (call.method) {
                // Blocks screenshots and screen recording while gym photos are open.
                "secure" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                }
                // Opens the dialler with the number filled in. Nothing is called without a tap.
                "dial" -> {
                    val number = (call.arguments as? String).orEmpty().filter { it.isDigit() || it == '+' }
                    if (number.isEmpty()) {
                        result.success(false)
                    } else {
                        startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$number")))
                        result.success(true)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
