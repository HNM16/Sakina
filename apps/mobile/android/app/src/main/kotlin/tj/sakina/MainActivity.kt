package tj.sakina

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.Display
import androidx.core.content.FileProvider
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * The one screen Android sees, and the Android half of lib/src/phone.dart.
 */
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Edge to edge on every version; Flutter reads the insets and keeps
        // its content clear of the bars.
        WindowCompat.setDecorFitsSystemWindows(window, false)
        preferHighestRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        preferHighestRefreshRate()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        preferHighestRefreshRate()
    }

    /**
     * The display mode with the same resolution and the most frames. Asked
     * again when the app comes back and when the screen changes: the person may
     * have set another resolution meanwhile, or unfolded the phone, and a mode
     * belongs to one screen at one resolution.
     */
    private fun preferHighestRefreshRate() {
        val screen: Display = if (Build.VERSION.SDK_INT >= 30) {
            display ?: return
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        }
        val current = screen.mode
        val fastest = screen.supportedModes
            .filter {
                it.physicalWidth == current.physicalWidth &&
                    it.physicalHeight == current.physicalHeight
            }
            .maxByOrNull { it.refreshRate } ?: return
        if (window.attributes.preferredDisplayModeId == fastest.modeId) return
        window.attributes = window.attributes.apply { preferredDisplayModeId = fastest.modeId }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sakina/phone")
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "about" -> result.success(
                mapOf("name" to phoneName(), "attestation" to androidId()),
            )
            "openFile" -> result.success(
                openFile(call.argument<String>("path"), call.argument<String>("mime")),
            )
            "cleanJpeg" -> cleanJpeg(call, result)
            // The manifest already keeps everything out of backups.
            "keepOutOfBackups" -> result.success(null)
            else -> result.notImplemented()
        }
    }

    /** Maker and model, the maker not said twice. Dart trims to 40. */
    private fun phoneName(): String {
        val maker = Build.MANUFACTURER.orEmpty().trim()
        val model = Build.MODEL.orEmpty().trim()
        if (maker.isEmpty() || model.startsWith(maker, ignoreCase = true)) return model
        return "${maker.replaceFirstChar { it.uppercase() }} $model".trim()
    }

    private fun androidId(): String? =
        Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)

    /** Only files of the media cache are handed on. */
    private fun openFile(path: String?, mime: String?): Boolean {
        if (path == null) return false
        return try {
            val file = File(path).canonicalFile
            val media = File(cacheDir, "media").canonicalFile
            if (!file.isFile || !file.path.startsWith(media.path + File.separator)) return false
            val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
            val intent = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, if (mime.isNullOrBlank()) "*/*" else mime)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: Exception) {
            false
        }
    }

    private fun cleanJpeg(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")
        val longestSide = call.argument<Int>("longestSide")
        val maxBytes = call.argument<Int>("maxBytes")
        if (path == null || longestSide == null || maxBytes == null ||
            longestSide <= 0 || maxBytes <= 0
        ) {
            result.error("unreadable", "cleanJpeg needs a path, a side and a size", null)
            return
        }
        worker.execute {
            val answer: Result<ByteArray?> = runCatching {
                CleanJpeg.make(File(path), longestSide, maxBytes)
            }
            main.post {
                answer.fold(
                    onSuccess = { bytes ->
                        if (bytes == null) {
                            result.error("too_large", "cannot be made small enough", null)
                        } else {
                            result.success(bytes)
                        }
                    },
                    onFailure = { result.error("unreadable", it.message, null) },
                )
            }
        }
    }
}
