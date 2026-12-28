package tj.sakina

import android.Manifest
import android.app.UiModeManager
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.media.MediaMetadataRetriever
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import android.view.Display
import android.view.WindowManager
import androidx.core.content.FileProvider
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.UUID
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

    private var network: PhoneNetwork? = null
    private var voice: VoiceRecorder? = null
    private var codes: QrCamera? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sakina/phone")
            .setMethodCallHandler { call, result -> handle(call, result) }
        network = PhoneNetwork(this).also { it.attach(flutterEngine.dartExecutor.binaryMessenger) }
        voice = VoiceRecorder().also { it.attach(this, flutterEngine) }
        codes = QrCamera().also { it.attach(this, flutterEngine) }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        network?.detach()
        voice?.detach()
        codes?.detach()
        network = null
        voice = null
        codes = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onStop() {
        voice?.stopped()
        codes?.stopped()
        super.onStop()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val allowed = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        when (requestCode) {
            GALLERY_PERMISSION -> galleryAnswered(allowed)
            VoiceRecorder.PERMISSION -> voice?.answered(allowed)
            QrCamera.PERMISSION -> codes?.answered(allowed)
        }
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
            "smallerPicture" -> smallerPicture(call, result)
            "measure" -> measure(call, result)
            "saveToGallery" -> saveToGallery(call, result)
            "share" -> {
                share(call.argument<String>("text").orEmpty())
                result.success(null)
            }
            "openWeb" -> result.success(openWeb(call.argument<String>("address").orEmpty()))
            "openSettings" -> {
                openSettings()
                result.success(null)
            }
            "openAlertSettings" -> {
                openAlertSettings()
                result.success(null)
            }
            // The manifest already keeps everything out of backups.
            "keepOutOfBackups" -> result.success(null)
            "keepScreenOn" -> {
                if (call.argument<Boolean>("on") == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
                result.success(null)
            }
            "launchIn" -> {
                launchIn(call.argument<String>("brightness"))
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /**
     * The launch picture is drawn before the app runs. Android 12 and later keep
     * an app's own choice for it; an older one goes by the phone.
     */
    private fun launchIn(brightness: String?) {
        if (Build.VERSION.SDK_INT < 31) return
        getSystemService(UiModeManager::class.java).setApplicationNightMode(
            when (brightness) {
                "dark" -> UiModeManager.MODE_NIGHT_YES
                "light" -> UiModeManager.MODE_NIGHT_NO
                else -> UiModeManager.MODE_NIGHT_AUTO
            },
        )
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

    // ------------------------------------------------------- out of the app --

    /** The phone's own sheet. It takes a text and nothing else. */
    private fun share(text: String) {
        if (text.isEmpty()) return
        val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
        open(Intent.createChooser(send, null))
    }

    /** Only addresses of the web go out, and only to what opens web pages. */
    private fun openWeb(address: String): Boolean {
        val uri = Uri.parse(address)
        val scheme = uri.scheme?.lowercase()
        if ((scheme != "https" && scheme != "http") || uri.host.isNullOrEmpty()) return false
        return open(Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE))
    }

    private fun openSettings() = open(
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)),
    )

    private fun openAlertSettings() {
        // Android 7 has the page too, under a name that was not public yet.
        val page = if (Build.VERSION.SDK_INT >= 26) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent("android.settings.APP_NOTIFICATION_SETTINGS")
                .putExtra("app_package", packageName)
                .putExtra("app_uid", applicationInfo.uid)
        }
        if (!open(page)) openSettings()
    }

    private fun open(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: Exception) {
        false
    }

    // ------------------------------------------------- pictures and videos --

    /** Work on the worker, its answer on the main thread. */
    private fun <T> answer(result: MethodChannel.Result, code: String, work: () -> T) {
        worker.execute {
            val answer = runCatching(work)
            main.post {
                answer.fold(
                    onSuccess = { result.success(it) },
                    onFailure = { result.error(code, it.javaClass.simpleName, null) },
                )
            }
        }
    }

    private fun smallerPicture(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")
        val longestSide = call.argument<Int>("longestSide") ?: 0
        val quality = call.argument<Int>("quality") ?: 0
        if (path == null || longestSide <= 0 || quality !in 1..100) {
            result.error("unreadable", "smallerPicture needs a path, a side and a quality", null)
            return
        }
        answer(result, "unreadable") {
            // A picture that was made and never sent goes after a day.
            val folder = File(cacheDir, "ready").apply { mkdirs() }
            val old = System.currentTimeMillis() - 24 * 60 * 60 * 1000
            folder.listFiles()?.filter { it.lastModified() < old }?.forEach { it.delete() }
            val to = File(folder, "${UUID.randomUUID()}.jpg")
            val (width, height) = CleanJpeg.smaller(File(path), longestSide, quality, to)
            mapOf("path" to to.path, "width" to width, "height" to height)
        }
    }

    private fun measure(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")
        val video = call.argument<Boolean>("video") ?: false
        if (path == null) {
            result.success(null)
            return
        }
        answer(result, "unreadable") {
            if (video) {
                measureVideo(path)
            } else {
                CleanJpeg.size(File(path))?.let { mapOf("width" to it.first, "height" to it.second) }
            }
        }
    }

    private fun measureVideo(path: String): Map<String, Int> {
        val reader = MediaMetadataRetriever()
        try {
            reader.setDataSource(path)
            fun number(key: Int) = reader.extractMetadata(key)?.toIntOrNull() ?: 0
            val width = number(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
            val height = number(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
            val lying = number(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION) % 180 != 0
            return mapOf(
                "width" to if (lying) height else width,
                "height" to if (lying) width else height,
                "durationMs" to number(MediaMetadataRetriever.METADATA_KEY_DURATION),
            )
        } finally {
            reader.release()
        }
    }

    // ------------------------------------------------ the person's gallery --

    private class Saving(
        val file: File,
        val name: String,
        val mime: String,
        val result: MethodChannel.Result,
    )

    /** Waits for the answer of the phone's question. */
    private var saving: Saving? = null

    private fun saveToGallery(call: MethodCall, result: MethodChannel.Result) {
        val mime = call.argument<String>("mime").orEmpty()
        val file = ours(call.argument<String>("path"))
        if (file == null || !(mime.startsWith("image/") || mime.startsWith("video/"))) {
            result.error("failed", "not a picture or a video of this app", null)
            return
        }
        val name = call.argument<String>("name").orEmpty()
            .replace(Regex("[\\\\/:*?\"<>|\\p{Cntrl}]"), "_").trim('.', ' ').ifEmpty { file.name }
        val asked = Saving(file, name, mime, result)
        // From Android 10 on an app may add to the gallery without a question.
        val permission = Manifest.permission.WRITE_EXTERNAL_STORAGE
        if (Build.VERSION.SDK_INT >= 29 ||
            checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
        ) {
            save(asked)
        } else if (saving != null) {
            result.error("failed", "another one waits for the person's answer", null)
        } else {
            saving = asked
            requestPermissions(arrayOf(permission), GALLERY_PERMISSION)
        }
    }

    private fun galleryAnswered(allowed: Boolean) {
        val asked = saving ?: return
        saving = null
        if (allowed) save(asked) else asked.result.error("denied", "not allowed by the person", null)
    }

    /** A file in one of the app's own folders, or null. */
    private fun ours(path: String?): File? {
        if (path == null) return null
        val file = runCatching { File(path).canonicalFile }.getOrNull() ?: return null
        val folders = listOf(cacheDir, filesDir).map { it.canonicalPath + File.separator }
        return file.takeIf { it.isFile && folders.any { folder -> it.path.startsWith(folder) } }
    }

    private fun save(asked: Saving) = answer(asked.result, "failed") {
        val video = asked.mime.startsWith("video/")
        val folder = if (video) Environment.DIRECTORY_MOVIES else Environment.DIRECTORY_PICTURES
        if (Build.VERSION.SDK_INT >= 29) {
            val all = if (video) {
                MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            } else {
                MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            }
            val about = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, asked.name)
                put(MediaStore.MediaColumns.MIME_TYPE, asked.mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, "$folder/Sakina")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val entry = contentResolver.insert(all, about) ?: throw IOException("no place for it")
            try {
                val out = contentResolver.openOutputStream(entry) ?: throw IOException("no place for it")
                out.use { to -> asked.file.inputStream().use { it.copyTo(to) } }
                val done = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
                contentResolver.update(entry, done, null, null)
            } catch (err: Exception) {
                contentResolver.delete(entry, null, null)
                throw err
            }
        } else {
            @Suppress("DEPRECATION")
            val place = File(Environment.getExternalStoragePublicDirectory(folder), "Sakina")
            place.mkdirs()
            var to = File(place, asked.name)
            var number = 1
            while (to.exists()) {
                to = File(place, "${File(asked.name).nameWithoutExtension} (${number++}).${File(asked.name).extension}")
            }
            asked.file.copyTo(to)
            // The gallery shows it once it was told.
            MediaScannerConnection.scanFile(applicationContext, arrayOf(to.path), arrayOf(asked.mime), null)
        }
        null
    }

    private companion object {
        /** The question before a photo is saved on Android 9 and older. */
        const val GALLERY_PERMISSION = 7101
    }
}
