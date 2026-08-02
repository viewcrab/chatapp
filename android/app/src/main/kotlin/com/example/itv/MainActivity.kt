package com.example.itv

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.os.Bundle
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import com.example.itv.R
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.itv.shortcut"
    private var pendingLaunch: Map<String, String>? = null
    private var methodChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingLaunch = extractLaunchParams(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val params = extractLaunchParams(intent) ?: return
        // 热启动：Flutter 已运行，主动推送
        methodChannel?.invokeMethod("onShortcutIntent", params)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getLaunchAppId" -> result.success(pendingLaunch)
                "addToDesktop" -> {
                    val appId = call.argument<String>("appId") ?: ""
                    val appName = call.argument<String>("appName") ?: ""
                    val iconPath = call.argument<String>("iconPath") ?: ""
                    val ok = pinShortcut(appId, appName, iconPath)
                    result.success(ok)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun extractLaunchParams(intent: Intent?): Map<String, String>? {
        val appId = intent?.getStringExtra("appId") ?: return null
        val appName = intent.getStringExtra("appName") ?: ""
        return mapOf("appId" to appId, "appName" to appName)
    }

    private fun pinShortcut(appId: String, appName: String, iconPath: String): Boolean {
        if (!ShortcutManagerCompat.isRequestPinShortcutSupported(this)) return false
        if (appId.isEmpty()) return false

        val shortcutIntent = Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            putExtra("appId", appId)
            putExtra("appName", appName)
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }

        val shortcut = ShortcutInfoCompat.Builder(this, "webapp_$appId")
            .setShortLabel(appName.ifEmpty { appId.take(10) })
            .setLongLabel(appName)
            .setIcon(buildIcon(iconPath))
            .setIntent(shortcutIntent)
            .build()

        // 第二个参数传 null：不需要用户确认后回调
        return ShortcutManagerCompat.requestPinShortcut(this, shortcut, null)
    }

    private fun buildIcon(iconPath: String): IconCompat {
        if (iconPath.isNotEmpty()) {
            try {
                val file = File(iconPath)
                if (file.exists()) {
                    val raw = BitmapFactory.decodeFile(file.path)
                    if (raw != null) {
                        return IconCompat.createWithAdaptiveBitmap(wrapToAdaptiveBitmap(raw))
                    }
                }
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }
        // fallback：用应用图标资源（编译期引用，避免资源缩减失效）
        return IconCompat.createWithResource(this, R.mipmap.ic_launcher)
    }

    /**
     * 把任意尺寸 bitmap 居中绘制到 108dp × 108dp 画布（按当前 density 转 px），
     * 让 createWithAdaptiveBitmap 走自适应渲染路径。
     * 内容居中放在 72dp 安全区内，背景白色。
     */
    private fun wrapToAdaptiveBitmap(src: Bitmap): Bitmap {
        val density = resources.displayMetrics.density
        val size = (108 * density).toInt()
        val safeSize = (72 * density).toInt()
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        canvas.drawColor(Color.WHITE)
        val ratio = safeSize.toFloat() / maxOf(src.width, src.height)
        val w = (src.width * ratio).toInt().coerceAtLeast(1)
        val h = (src.height * ratio).toInt().coerceAtLeast(1)
        val left = (size - w) / 2
        val top = (size - h) / 2
        val dst = Rect(left, top, left + w, top + h)
        val paint = Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG)
        canvas.drawBitmap(src, null, dst, paint)
        src.recycle()
        return out
    }
}
