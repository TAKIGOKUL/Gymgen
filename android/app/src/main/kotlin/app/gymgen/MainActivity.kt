package app.gymgen

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import java.io.ByteArrayOutputStream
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
                // The display's rounded corner radius in pixels, so animations can trace the real screen edge.
                "corner" -> {
                    var r = 0
                    if (android.os.Build.VERSION.SDK_INT >= 31) {
                        r = window.decorView.rootWindowInsets?.getRoundedCorner(android.view.RoundedCorner.POSITION_TOP_LEFT)?.radius ?: 0
                    }
                    result.success(r)
                }
                else -> result.notImplemented()
            }
        }
        // The member's own watch or health app: list the launchable apps once,
        // then open the chosen one. No data is read from those apps.
        MethodChannel(engine.dartExecutor.binaryMessenger, "gymgen/apps").setMethodCallHandler { call, result ->
            when (call.method) {
                "list" -> Thread {
                    val pm = packageManager
                    val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                    val apps = pm.queryIntentActivities(launcher, 0)
                        .filter { it.activityInfo.packageName != packageName }
                        .distinctBy { it.activityInfo.packageName }
                        .map {
                            mapOf(
                                "label" to it.loadLabel(pm).toString(),
                                "package" to it.activityInfo.packageName,
                                "icon" to png(it.loadIcon(pm)),
                            )
                        }
                        .sortedBy { (it["label"] as String).lowercase() }
                    runOnUiThread { result.success(apps) }
                }.start()
                "open" -> {
                    val pkg = call.arguments as? String
                    val intent = pkg?.let { packageManager.getLaunchIntentForPackage(it) }
                    if (intent == null) {
                        result.success(false)
                    } else {
                        startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun png(d: Drawable): ByteArray {
        val size = 96
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        d.setBounds(0, 0, size, size)
        d.draw(canvas)
        val out = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
        return out.toByteArray()
    }
}
