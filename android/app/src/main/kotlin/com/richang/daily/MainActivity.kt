package com.richang.daily

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

/**
 * 日尝's only native bridge: a SAF photo picker that needs no storage permission.
 * The chosen picture is streamed into the app cache and then imported into the
 * private documents directory by Dart; nothing is uploaded anywhere.
 */
class MainActivity : FlutterActivity() {
    private var pendingResult: MethodChannel.Result? = null
    private var surfaceCallbackAdded = false
    private val refreshBeatHandler = Handler(Looper.getMainLooper())
    private val refreshBeat = object : Runnable {
        override fun run() {
            if (isFinishing || isDestroyed) return
            val power = getSystemService(PowerManager::class.java)
            if (power == null || power.isInteractive) {
                requestSelfHighRefreshGrant()
            }
            refreshBeatHandler.postDelayed(this, OEM_REFRESH_BEAT_MS)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestHighestRefreshRate()
    }

    override fun onPostResume() {
        super.onPostResume()
        applySurfaceFrameRate()
    }

    override fun onResume() {
        super.onResume()
        // HyperOS may forget a transient high-refresh grant while an app or its
        // task is being cycled. Re-ask on every foreground entry and keep a
        // lightweight beat only while this activity is actually resumed.
        requestHighestRefreshRate()
        refreshBeatHandler.removeCallbacks(refreshBeat)
        refreshBeat.run()
    }

    override fun onPause() {
        refreshBeatHandler.removeCallbacks(refreshBeat)
        super.onPause()
    }

    /**
     * Some Xiaomi builds put unrecognised Flutter apps in their "follow app"
     * high-refresh bucket, where the best Surface vote can still be clamped to
     * 60 Hz. PowerKeeper accepts a package-scoped refresh override from the
     * ordinary app UID; we only ever name ourselves. This is a best-effort OEM
     * bridge, not a public Android API: other vendors ignore it, and Xiaomi may
     * change it in a future update. The public Window/Surface requests above
     * remain the primary path.
     */
    private fun requestSelfHighRefreshGrant() {
        if (!Build.MANUFACTURER.equals("Xiaomi", ignoreCase = true)) return
        val rate = highestRefreshRate()?.refreshRate?.toInt() ?: return
        if (rate <= 60) return
        try {
            val request = Intent(ACTION_OEM_REFRESH_OVERRIDE).apply {
                setPackage(OEM_POWERKEEPER_PACKAGE)
                putExtra(EXTRA_OVERRIDE_PACKAGE, packageName)
                putExtra(EXTRA_OVERRIDE_RATE, rate)
            }
            sendBroadcast(request)
            Log.i(TAG, "oem self high-refresh request $rate Hz")
        } catch (error: Exception) {
            Log.w(TAG, "oem self high-refresh request failed: $error")
        }
    }

    /**
     * 日尝 is built for fluid motion. Ask the display for its highest supported
     * mode (120 Hz on the Xiaomi test device) instead of settling for 60 Hz.
     * The system may still lower the rate for battery saver or thermal limits.
     */
    private fun requestHighestRefreshRate() {
        try {
            val display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return
            val best = display.supportedModes.maxByOrNull { it.refreshRate } ?: return
            val attrs = window.attributes
            attrs.preferredDisplayModeId = best.modeId
            window.attributes = attrs
            Log.i(TAG, "window prefers ${best.refreshRate} Hz (mode ${best.modeId})")
        } catch (error: Exception) {
            Log.w(TAG, "refresh request failed: $error")
            // Refresh rate hints are best-effort; rendering still works at the system rate.
        }
    }

    /**
     * Surface.setFrameRate is the per-surface API honoured by SurfaceFlinger
     * and HyperOS. Apply it to the FlutterView's surface as soon as it exists.
     */
    private fun applySurfaceFrameRate() {
        try {
            val best = highestRefreshRate() ?: return
            val surfaceView = findSurfaceView(window.decorView.findViewById(android.R.id.content)) ?: return
            val surface = surfaceView.holder.surface
            if (surface.isValid) {
                applyFrameRate(surface, best.refreshRate)
                Log.i(TAG, "surface requested ${best.refreshRate} Hz (valid)")
                return
            }
            if (!surfaceCallbackAdded) {
                surfaceCallbackAdded = true
                surfaceView.holder.addCallback(object : SurfaceHolder.Callback {
                    override fun surfaceCreated(holder: SurfaceHolder) {
                        try {
                            applyFrameRate(holder.surface, best.refreshRate)
                            Log.i(TAG, "surface requested ${best.refreshRate} Hz (callback)")
                        } catch (error: Exception) {
                            Log.w(TAG, "surface frame rate failed: $error")
                        }
                    }

                    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) = Unit
                    override fun surfaceDestroyed(holder: SurfaceHolder) = Unit
                })
            }
        } catch (error: Exception) {
            Log.w(TAG, "surface refresh request failed: $error")
        }
    }

    private fun applyFrameRate(surface: android.view.Surface, refreshRate: Float) {
        // DEFAULT compatibility lets the display mode director keep the whole
        // window at its highest mode. This is the same public Surface request
        // used by DSH Go's native RefreshRate bridge.
        surface.setFrameRate(refreshRate, 0)
    }

    private fun highestRefreshRate(): android.view.Display.Mode? {
        val display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        } ?: return null
        return display.supportedModes.maxByOrNull { it.refreshRate }
    }

    private fun findSurfaceView(view: View?): SurfaceView? {
        if (view is SurfaceView) return view
        if (view is ViewGroup) {
            for (i in 0 until view.childCount) {
                val found = findSurfaceView(view.getChildAt(i))
                if (found != null) return found
            }
        }
        return null
    }

    private fun deliverPickedImage(uri: Uri?) {
        val result = pendingResult ?: return
        pendingResult = null
        if (uri == null) {
            result.success(null)
            return
        }
        var target: File? = null
        try {
            val extension = when (contentResolver.getType(uri)) {
                "image/png" -> "png"
                "image/webp" -> "webp"
                "image/gif" -> "gif"
                else -> "jpg"
            }
            target = File(cacheDir, "daily_pick_${System.currentTimeMillis()}.$extension")
            val input = contentResolver.openInputStream(uri) ?: throw IOException("无法读取所选照片")
            input.use { source ->
                target.outputStream().use { sink ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val count = source.read(buffer)
                        if (count < 0) break
                        total += count
                        if (total > MAX_BYTES) throw IOException("这张照片超过 40 MB，请换一张小一些的")
                        sink.write(buffer, 0, count)
                    }
                }
            }
            result.success(target.absolutePath)
        } catch (error: Exception) {
            target?.delete()
            result.error("PICK_FAILED", error.message ?: "读取照片失败", null)
        }
    }

    @Deprecated("FlutterActivity uses the platform Activity result callback for its SAF picker.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_PICK_IMAGE) {
            val uri = if (resultCode == RESULT_OK) data?.data else null
            deliverPickedImage(uri)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "pickImage") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (pendingResult != null) {
                result.error("BUSY", "相册选择器已经打开了", null)
                return@setMethodCallHandler
            }
            pendingResult = result
            try {
                val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                    type = "image/*"
                    addCategory(Intent.CATEGORY_OPENABLE)
                    putExtra(Intent.EXTRA_ALLOW_MULTIPLE, false)
                }
                @Suppress("DEPRECATION")
                startActivityForResult(Intent.createChooser(intent, "选择一张底图"), REQUEST_PICK_IMAGE)
            } catch (error: Exception) {
                pendingResult = null
                result.error("UNAVAILABLE", error.message ?: "当前设备没有可用的相册", null)
            }
        }
    }

    override fun onDestroy() {
        pendingResult?.success(null)
        pendingResult = null
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "daily/image_picker"
        private const val MAX_BYTES = 40L * 1024L * 1024L
        private const val REQUEST_PICK_IMAGE = 4831
        private const val TAG = "DailyRefresh"
        private const val ACTION_OEM_REFRESH_OVERRIDE = "com.xiaomi.joyose.OVERRIDE_GAME_FRESHRATE"
        private const val OEM_POWERKEEPER_PACKAGE = "com.miui.powerkeeper"
        private const val EXTRA_OVERRIDE_PACKAGE = "override_pkg_name"
        private const val EXTRA_OVERRIDE_RATE = "override_freshrate"
        private const val OEM_REFRESH_BEAT_MS = 15_000L
    }
}
