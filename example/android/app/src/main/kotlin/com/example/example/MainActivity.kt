package com.example.example

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val channel = MethodChannel(
            messenger, "el/android_process_text_icons", io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        )
        val context = applicationContext
        channel.setMethodCallHandler { call, result ->
            if (call.method != "queryIcons") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            // 与 Flutter 的 ProcessTextPlugin 使用相同的活动标识，在后台解码应用图标。
            val requested = (call.arguments as? List<*>)?.toSet().orEmpty()
            val manager = context.packageManager
            val intent = Intent(Intent.ACTION_PROCESS_TEXT).setType("text/plain")
            val icons = mutableMapOf<String, ByteArray>()
            @Suppress("DEPRECATION")
            for (activity in manager.queryIntentActivities(intent, 0)) {
                val id = activity.activityInfo.name
                if (id !in requested) continue
                runCatching {
                    val icon = activity.loadIcon(manager)
                    val bitmap = Bitmap.createBitmap(64, 64, Bitmap.Config.ARGB_8888)
                    icon.setBounds(0, 0, 64, 64)
                    icon.draw(Canvas(bitmap))
                    val bytes = ByteArrayOutputStream()
                    if (bitmap.compress(Bitmap.CompressFormat.PNG, 100, bytes)) icons[id] = bytes.toByteArray()
                    bitmap.recycle()
                }
            }
            result.success(icons)
        }
    }
}
