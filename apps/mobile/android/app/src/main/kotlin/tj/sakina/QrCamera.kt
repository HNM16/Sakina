package tj.sakina

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.ImageFormat
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.media.ImageReader
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.SystemClock
import android.util.Size
import android.view.Surface
import android.view.WindowManager
import com.google.zxing.BinaryBitmap
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.ReaderException
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import kotlin.math.abs

/**
 * The Android half of the page that reads a code, on 'sakina/scan'.
 *
 * The camera draws into a Flutter texture, and a few of its frames a second are
 * read for a code on a thread of their own. Nothing leaves the phone and no
 * service of another company takes part.
 */
class QrCamera : MethodChannel.MethodCallHandler {
    private var activity: FlutterActivity? = null
    private var channel: MethodChannel? = null
    private var textures: TextureRegistry? = null
    private val main = Handler(Looper.getMainLooper())

    /** Waits for the answer of the phone's question. */
    private var asking: MethodChannel.Result? = null

    private var running: Run? = null

    fun attach(activity: FlutterActivity, engine: FlutterEngine) {
        this.activity = activity
        textures = engine.renderer
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "sakina/scan")
            .also { it.setMethodCallHandler(this) }
    }

    fun detach() {
        stopped()
        channel?.setMethodCallHandler(null)
        channel = null
        textures = null
        activity = null
    }

    /** The app left the screen: nothing of it goes on. */
    fun stopped() {
        running?.close()
        running = null
    }

    /** What the person answered to the question asked with [PERMISSION]. */
    fun answered(allowed: Boolean) {
        asking?.success(allowed)
        asking = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val activity = activity ?: return result.notImplemented()
        when (call.method) {
            "permission" -> result.success(
                when {
                    !activity.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY) -> "none"
                    allowed(activity) -> "granted"
                    else -> "no"
                },
            )
            "ask" -> when {
                allowed(activity) -> result.success(true)
                asking != null -> result.success(false)
                else -> {
                    asking = result
                    activity.requestPermissions(arrayOf(Manifest.permission.CAMERA), PERMISSION)
                }
            }
            "start" -> {
                stopped()
                val textures = textures
                if (textures == null || !allowed(activity)) {
                    result.error("camera", "not allowed", null)
                } else {
                    running = Run(activity, textures, result).also { it.open() }
                }
            }
            "stop" -> {
                stopped()
                result.success(null)
            }
            "turns" -> result.success(turns(activity))
            "bright" -> {
                val on = call.argument<Boolean>("on") == true
                val window = activity.window
                window.attributes = window.attributes.apply {
                    screenBrightness = if (on) {
                        WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_FULL
                    } else {
                        WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                    }
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun allowed(activity: FlutterActivity) =
        activity.checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED

    /** How far the picture is to be turned, as the phone is held now. */
    private fun turns(activity: FlutterActivity): Int {
        val rotation = if (Build.VERSION.SDK_INT >= 30) {
            activity.display?.rotation
        } else {
            @Suppress("DEPRECATION")
            activity.windowManager.defaultDisplay.rotation
        }
        return when (rotation) {
            Surface.ROTATION_90 -> 3
            Surface.ROTATION_180 -> 2
            Surface.ROTATION_270 -> 1
            else -> 0
        }
    }

    /**
     * One run of the camera, from [open] to [close]. The camera is only touched
     * on the run's own thread; the channel and the texture only on the main one.
     */
    private inner class Run(
        private val activity: FlutterActivity,
        private val textures: TextureRegistry,
        private val result: MethodChannel.Result,
    ) {
        private val thread = HandlerThread("sakina-codes").apply { start() }
        private val handler = Handler(thread.looper)

        private var texture: TextureRegistry.SurfaceTextureEntry? = null
        private var surface: Surface? = null
        private var answered = false

        private var opening = false
        private var device: CameraDevice? = null
        private var session: CameraCaptureSession? = null
        private var frames: ImageReader? = null
        private val reader = QRCodeReader()
        private var readAt = 0L

        @Volatile
        private var closed = false

        fun open() {
            try {
                val manager = activity.getSystemService(Context.CAMERA_SERVICE) as CameraManager
                val ids = manager.cameraIdList
                val id = ids.firstOrNull {
                    manager.getCameraCharacteristics(it).get(CameraCharacteristics.LENS_FACING) ==
                        CameraCharacteristics.LENS_FACING_BACK
                } ?: ids.firstOrNull() ?: return fail("no camera")
                val about = manager.getCameraCharacteristics(id)
                val sizes = about.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
                    ?: return fail("no sizes")
                val shown = nearest(sizes.getOutputSizes(SurfaceTexture::class.java))
                    ?: return fail("no size to show")
                val read = nearest(sizes.getOutputSizes(ImageFormat.YUV_420_888))
                    ?: return fail("no size to read")

                val entry = textures.createSurfaceTexture()
                texture = entry
                entry.surfaceTexture().setDefaultBufferSize(shown.width, shown.height)
                val to = Surface(entry.surfaceTexture())
                surface = to

                val lying = (about.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 90) % 180 != 0
                val picture = mapOf(
                    "texture" to entry.id(),
                    "width" to if (lying) shown.height else shown.width,
                    "height" to if (lying) shown.width else shown.height,
                    "turns" to turns(activity),
                )
                val focus = about.get(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES)
                    ?.contains(CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE) == true

                handler.post {
                    if (closed) return@post finish()
                    frames = ImageReader.newInstance(read.width, read.height, ImageFormat.YUV_420_888, 2)
                        .also { it.setOnImageAvailableListener(::look, handler) }
                    opening = true
                    try {
                        manager.openCamera(id, opened(to, focus, picture), handler)
                    } catch (err: Exception) {
                        // SecurityException or CameraAccessException.
                        opening = false
                        main.post { fail(err.javaClass.simpleName) }
                    }
                }
            } catch (err: Exception) {
                fail(err.javaClass.simpleName)
            }
        }

        private fun opened(
            to: Surface,
            focus: Boolean,
            picture: Map<String, Any>,
        ) = object : CameraDevice.StateCallback() {
            override fun onOpened(camera: CameraDevice) {
                opening = false
                device = camera
                if (closed) return finish()
                val read = frames?.surface ?: return
                try {
                    val request = camera.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply {
                        addTarget(to)
                        addTarget(read)
                        if (focus) {
                            set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
                        }
                    }
                    val configured = object : CameraCaptureSession.StateCallback() {
                        override fun onConfigured(made: CameraCaptureSession) {
                            if (closed) return
                            session = made
                            try {
                                made.setRepeatingRequest(request.build(), null, handler)
                                main.post { answer(picture) }
                            } catch (err: Exception) {
                                main.post { fail(err.javaClass.simpleName) }
                            }
                        }

                        override fun onConfigureFailed(made: CameraCaptureSession) {
                            main.post { fail("not configured") }
                        }
                    }
                    @Suppress("DEPRECATION")
                    camera.createCaptureSession(listOf(to, read), configured, handler)
                } catch (err: Exception) {
                    main.post { fail(err.javaClass.simpleName) }
                }
            }

            override fun onDisconnected(camera: CameraDevice) = lost(camera, "disconnected")

            override fun onError(camera: CameraDevice, error: Int) = lost(camera, "error $error")

            private fun lost(camera: CameraDevice, why: String) {
                opening = false
                device = camera
                if (closed) return finish()
                main.post { fail(why) }
            }
        }

        /** Reads one frame in a while: about eight a second. */
        private fun look(from: ImageReader) {
            val image = from.acquireLatestImage() ?: return
            try {
                val now = SystemClock.elapsedRealtime()
                if (closed || now - readAt < BETWEEN) return
                readAt = now
                // The first plane is the grey of the picture, one byte a pixel.
                val grey = image.planes[0]
                val stride = grey.rowStride
                val data = ByteArray(stride * image.height)
                grey.buffer.get(data, 0, minOf(data.size, grey.buffer.remaining()))
                val text = codeIn(data, stride, image.width, image.height) ?: return
                main.post { if (!closed) channel?.invokeMethod("code", text) }
            } finally {
                image.close()
            }
        }

        private fun codeIn(data: ByteArray, stride: Int, width: Int, height: Int): String? = try {
            val source = PlanarYUVLuminanceSource(data, stride, height, 0, 0, width, height, false)
            reader.decode(BinaryBitmap(HybridBinarizer(source))).text
        } catch (_: ReaderException) {
            null
        } finally {
            reader.reset()
        }

        private fun answer(picture: Map<String, Any>) {
            if (answered || closed) return
            answered = true
            result.success(picture)
        }

        private fun fail(why: String) {
            if (!answered) {
                answered = true
                result.error("camera", why, null)
            }
            close()
            if (running === this) running = null
        }

        /** Called on the main thread, any number of times. */
        fun close() {
            if (closed) return
            closed = true
            if (!answered) {
                answered = true
                result.error("camera", "closed", null)
            }
            // While the camera is opening, its answer finishes the run.
            handler.post { if (!opening) finish() }
        }

        /** On the run's thread: lets go of everything. */
        private fun finish() {
            session = null
            device?.close()
            device = null
            frames?.close()
            frames = null
            main.post {
                surface?.release()
                surface = null
                texture?.release()
                texture = null
            }
            thread.quitSafely()
        }
    }

    /** The size nearest to 1280 by 720, which is enough to read a code. */
    private fun nearest(sizes: Array<Size>?): Size? =
        sizes?.minByOrNull { abs(it.width * it.height - 1280 * 720) + abs(it.width * 9 - it.height * 16) }

    companion object {
        /** The request code of the phone's own question. */
        const val PERMISSION = 7103

        /** Milliseconds between two frames that are read. */
        private const val BETWEEN = 125L
    }
}
