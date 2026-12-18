package app.gymgen

import android.content.Intent
import android.media.AudioManager
import android.view.KeyEvent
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
        MethodChannel(engine.dartExecutor.binaryMessenger, "gymgen/music").setMethodCallHandler { call, result ->
            when (call.method) {
                "musicState" -> {
                    val audio = getSystemService(AUDIO_SERVICE) as AudioManager
                    val max = audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                    val cur = audio.getStreamVolume(AudioManager.STREAM_MUSIC).coerceIn(0, max)
                    result.success(mapOf("playing" to audio.isMusicActive, "volume" to cur.toDouble() / max.toDouble()))
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "gymgen/system").setMethodCallHandler { call, result ->
            if (call.method == "updateWidgets") {
                GymWidget.refreshAll(applicationContext)
                result.success(true)
                return@setMethodCallHandler
            }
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
                "pin" -> {
                    try {
                        if (call.arguments as? Boolean == true) startLockTask() else stopLockTask()
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                // Android's own notification settings for this app, after a "Don't allow".
                "notifySettings" -> {
                    val i = Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(i)
                    result.success(true)
                }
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
                // Play, pause or skip in whatever app is playing music.
                "media" -> {
                    val code = when (call.arguments as? String) {
                        "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
                        "prev" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
                        else -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
                    }
                    val audio = getSystemService(AUDIO_SERVICE) as AudioManager
                    audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, code))
                    audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, code))
                    result.success(null)
                }
                "playing" -> result.success((getSystemService(AUDIO_SERVICE) as AudioManager).isMusicActive)
                "musicState" -> {
                    val audio = getSystemService(AUDIO_SERVICE) as AudioManager
                    val max = audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                    val cur = audio.getStreamVolume(AudioManager.STREAM_MUSIC).coerceIn(0, max)
                    result.success(mapOf("playing" to audio.isMusicActive, "volume" to cur.toDouble() / max.toDouble()))
                }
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
