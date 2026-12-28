package tj.sakina

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.AudioRecordingConfiguration
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * The Android half of recording and playing voice messages, on 'sakina/voice'.
 * lib/src/voice/voice_channel.dart says what is asked and what is told.
 *
 * A recording is AAC in .m4a, one channel, 16 kHz, 16 kbit/s. Both halves of
 * the app's phone code keep to that.
 */
class VoiceRecorder : MethodChannel.MethodCallHandler {
    private var activity: FlutterActivity? = null
    private var channel: MethodChannel? = null
    private val main = Handler(Looper.getMainLooper())

    private var asking: MethodChannel.Result? = null

    private var recorder: MediaRecorder? = null
    private var file: File? = null
    private var since = 0L
    private var recordFocus: Any? = null
    private var recordingWatch: AudioManager.AudioRecordingCallback? = null

    /** The length of a recording the phone ended by itself, until Dart asks. */
    private var ended: Int? = null

    private var player: MediaPlayer? = null
    private var playing = 0
    private var playFocus: Any? = null
    private var listensForNoise = false

    fun attach(activity: FlutterActivity, engine: FlutterEngine) {
        this.activity = activity
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "sakina/voice")
            .also { it.setMethodCallHandler(this) }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        endRecording(keep = true)
        endPlaying()
        activity = null
    }

    /** The app left the screen: nothing of it goes on. */
    fun stopped() {
        if (recorder != null) interrupted()
        pauseAndSay()
    }

    /** The person has answered the system's question about the microphone. */
    fun answered(allowed: Boolean) {
        asking?.success(allowed)
        asking = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "permission" -> result.success(permitted())
                "askPermission" -> ask(result)
                "start" -> {
                    start(File(call.argument<String>("path")!!))
                    result.success(null)
                }
                "stop" -> result.success(stop())
                "throwAway" -> {
                    endRecording(keep = false)
                    ended = null
                    result.success(null)
                }
                "play" -> result.success(
                    play(
                        call.argument<Int>("id")!!,
                        call.argument<String>("path")!!,
                        call.argument<Int>("ms") ?: 0,
                    ),
                )
                "pause" -> {
                    endPlaying()
                    result.success(null)
                }
                "seek" -> {
                    seek(call.argument<Int>("ms") ?: 0)
                    result.success(null)
                }
                "stopPlaying" -> {
                    endPlaying()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (err: Exception) {
            Log.w(TAG, "${call.method} did not work: ${err.javaClass.simpleName}")
            result.error("voice", err.javaClass.simpleName, null)
        }
    }

    // ------------------------------------------------------------ permission --

    private fun permitted(): Boolean =
        activity?.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

    private fun ask(result: MethodChannel.Result) {
        val host = activity
        if (host == null || asking != null) {
            result.success(false)
        } else if (permitted()) {
            result.success(true)
        } else {
            asking = result
            host.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), PERMISSION)
        }
    }

    // ------------------------------------------------------------- recording --

    private fun audio(): AudioManager =
        activity!!.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private fun start(to: File) {
        val host = activity!!
        endRecording(keep = false)
        endPlaying()
        ended = null
        // Music waits while a voice is taken, and a call takes the microphone.
        recordFocus = focus(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE) { change ->
            if (change == AudioManager.AUDIOFOCUS_LOSS ||
                change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT
            ) {
                if (recorder != null) interrupted()
            }
        }

        @Suppress("DEPRECATION")
        val next = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(host) else MediaRecorder()
        try {
            next.setAudioSource(MediaRecorder.AudioSource.MIC)
            next.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            next.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            next.setAudioChannels(1)
            next.setAudioSamplingRate(SAMPLE_RATE)
            next.setAudioEncodingBitRate(BIT_RATE)
            next.setOutputFile(to.path)
            next.setOnErrorListener { _, _, _ -> interrupted() }
            next.prepare()
            next.start()
        } catch (err: Exception) {
            next.release()
            abandon(recordFocus)
            recordFocus = null
            throw err
        }
        recorder = next
        file = to
        since = SystemClock.elapsedRealtime()
        keepAwake(true)
        watchForSilencing(next)
        // The first answer is about the time before the recording and says nothing.
        next.maxAmplitude
        main.postDelayed(levels, EVERY)
    }

    /** Another app that takes the microphone without asking for the sound. */
    private fun watchForSilencing(recorder: MediaRecorder) {
        if (Build.VERSION.SDK_INT < 29) return
        val watch = object : AudioManager.AudioRecordingCallback() {
            override fun onRecordingConfigChanged(configs: List<AudioRecordingConfiguration>) {
                if (configs.any { it.isClientSilenced }) interrupted()
            }
        }
        recorder.registerAudioRecordingCallback(activity!!.mainExecutor, watch)
        recordingWatch = watch
    }

    private val levels = object : Runnable {
        override fun run() {
            val running = recorder ?: return
            val loudest = runCatching { running.maxAmplitude }.getOrDefault(0)
            channel?.invokeMethod("level", mapOf("peak" to loudest / 32767.0))
            main.postDelayed(this, EVERY)
        }
    }

    /** What was said is kept in its file, and Dart is told. */
    private fun interrupted() {
        if (recorder == null) return
        ended = endRecording(keep = true)
        channel?.invokeMethod("interrupted", null)
    }

    private fun stop(): Int? {
        if (recorder == null) return ended.also { ended = null }
        return endRecording(keep = true)
    }

    /** Ends what is being recorded. Its length when it is kept and whole. */
    private fun endRecording(keep: Boolean): Int? {
        val running = recorder ?: return null
        recorder = null
        main.removeCallbacks(levels)
        val length = (SystemClock.elapsedRealtime() - since).toInt()
        val watch = recordingWatch
        if (Build.VERSION.SDK_INT >= 29 && watch != null) {
            running.unregisterAudioRecordingCallback(watch)
        }
        recordingWatch = null
        // Stopping at once after starting throws: there is nothing in the file.
        val whole = runCatching { running.stop() }.isSuccess
        running.release()
        abandon(recordFocus)
        recordFocus = null
        keepAwake(false)
        val written = file
        file = null
        if (!keep || !whole) {
            written?.delete()
            return null
        }
        return written?.let(::lengthOf) ?: length
    }

    /** What the file holds: an encoder starts a moment after it is asked to. */
    private fun lengthOf(written: File): Int? = runCatching {
        val reader = MediaMetadataRetriever()
        try {
            reader.setDataSource(written.path)
            reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toInt()
        } finally {
            reader.release()
        }
    }.getOrNull()

    // --------------------------------------------------------------- playing --

    private fun play(id: Int, path: String, from: Int): Int {
        endPlaying()
        val next = MediaPlayer()
        try {
            next.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            next.setDataSource(path)
            next.prepare()
        } catch (err: Exception) {
            next.release()
            throw err
        }
        player = next
        playing = id
        next.setOnCompletionListener {
            if (player === next) {
                endPlaying()
                channel?.invokeMethod("finished", mapOf("id" to id))
            }
        }
        next.setOnErrorListener { _, _, _ ->
            if (player === next) {
                endPlaying()
                channel?.invokeMethod("failed", mapOf("id" to id))
            }
            true
        }
        // Music of other apps stops and goes on when the voice is over.
        playFocus = focus(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT) { change ->
            if (change == AudioManager.AUDIOFOCUS_LOSS ||
                change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT
            ) {
                pauseAndSay()
            }
        }
        if (from > 0) seek(from)
        next.start()
        listenForNoise(true)
        keepAwake(true)
        main.postDelayed(places, EVERY)
        return next.duration
    }

    private fun seek(ms: Int) {
        val running = player ?: return
        if (Build.VERSION.SDK_INT >= 26) {
            running.seekTo(ms.toLong(), MediaPlayer.SEEK_CLOSEST)
        } else {
            running.seekTo(ms)
        }
    }

    private val places = object : Runnable {
        override fun run() {
            val running = player ?: return
            channel?.invokeMethod(
                "position",
                mapOf("id" to playing, "ms" to running.currentPosition),
            )
            main.postDelayed(this, EVERY)
        }
    }

    /** The phone stops the sound; Dart is told where it stood. */
    private fun pauseAndSay() {
        val running = player ?: return
        val at = running.currentPosition
        val id = playing
        endPlaying()
        channel?.invokeMethod("paused", mapOf("id" to id, "ms" to at))
    }

    /** Pausing lets the player go: Dart says from where to go on. */
    private fun endPlaying() {
        val running = player ?: return
        player = null
        main.removeCallbacks(places)
        listenForNoise(false)
        running.release()
        abandon(playFocus)
        playFocus = null
        if (recorder == null) keepAwake(false)
    }

    /** Headphones taken out: the voice does not go on aloud. */
    private val noise = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = pauseAndSay()
    }

    private fun listenForNoise(wanted: Boolean) {
        val host = activity ?: return
        if (wanted == listensForNoise) return
        listensForNoise = wanted
        if (!wanted) {
            host.unregisterReceiver(noise)
            return
        }
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= 33) {
            host.registerReceiver(noise, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            host.registerReceiver(noise, filter)
        }
    }

    // ----------------------------------------------------------------- shared --

    private fun focus(gain: Int, changed: (Int) -> Unit): Any {
        val listener = AudioManager.OnAudioFocusChangeListener { changed(it) }
        if (Build.VERSION.SDK_INT >= 26) {
            val request = AudioFocusRequest.Builder(gain)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                .setOnAudioFocusChangeListener(listener, main)
                .build()
            audio().requestAudioFocus(request)
            return request
        }
        @Suppress("DEPRECATION")
        audio().requestAudioFocus(listener, AudioManager.STREAM_MUSIC, gain)
        return listener
    }

    private fun abandon(focus: Any?) {
        if (focus == null || activity == null) return
        if (Build.VERSION.SDK_INT >= 26 && focus is AudioFocusRequest) {
            audio().abandonAudioFocusRequest(focus)
        } else if (focus is AudioManager.OnAudioFocusChangeListener) {
            @Suppress("DEPRECATION")
            audio().abandonAudioFocus(focus)
        }
    }

    /** While a voice is taken or played, the screen stays on and nothing locks. */
    private fun keepAwake(wanted: Boolean) {
        val window = activity?.window ?: return
        if (wanted) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    companion object {
        const val PERMISSION = 7102

        private const val TAG = "SakinaVoice"
        private const val SAMPLE_RATE = 16_000
        private const val BIT_RATE = 16_000

        /** Twenty times a second. */
        private const val EVERY = 50L
    }
}
