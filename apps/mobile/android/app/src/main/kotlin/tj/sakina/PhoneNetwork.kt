package tj.sakina

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel

/**
 * The Android half of lib/src/network.dart: says 'none', 'wifi' or 'mobile'
 * whenever the network the phone uses is another one, also when it goes from one
 * Wi-Fi to the next.
 */
class PhoneNetwork(private val context: Context) : EventChannel.StreamHandler {
    private val main = Handler(Looper.getMainLooper())
    private var channel: EventChannel? = null
    private var listening: ConnectivityManager.NetworkCallback? = null

    /** What was said last: the network and its word. */
    private var said: Pair<Network?, String>? = null

    fun attach(messenger: BinaryMessenger) {
        channel = EventChannel(messenger, "sakina/network").also { it.setStreamHandler(this) }
    }

    fun detach() {
        onCancel(null)
        channel?.setStreamHandler(null)
        channel = null
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        val phone = context.getSystemService(ConnectivityManager::class.java) ?: return

        val callback = object : ConnectivityManager.NetworkCallback() {
            // Follows every onAvailable, and says what kind it is.
            override fun onCapabilitiesChanged(network: Network, can: NetworkCapabilities) =
                say(this, events, network, word(can))

            override fun onLost(network: Network) = say(this, events, null, "none")
        }
        listening = callback
        // A phone without a network calls nobody back.
        if (phone.activeNetwork == null) say(callback, events, null, "none")
        try {
            phone.registerDefaultNetworkCallback(callback)
        } catch (_: RuntimeException) {
            // Some phones allow an app only so many. Then nobody says anything.
            listening = null
        }
    }

    override fun onCancel(arguments: Any?) {
        val callback = listening ?: return
        listening = null
        said = null
        try {
            context.getSystemService(ConnectivityManager::class.java)
                ?.unregisterNetworkCallback(callback)
        } catch (_: RuntimeException) {
            // It was gone already.
        }
    }

    /** Called on a thread of the system. */
    private fun say(
        by: ConnectivityManager.NetworkCallback,
        events: EventChannel.EventSink,
        network: Network?,
        word: String,
    ) {
        main.post {
            if (listening !== by || said == network to word) return@post
            said = network to word
            events.success(word)
        }
    }

    private fun word(can: NetworkCapabilities) = when {
        can.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "mobile"
        can.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
            can.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "wifi"
        // A VPN that does not say what it runs over, or Bluetooth: the app
        // counts what it does not know as a mobile one.
        else -> "unknown"
    }
}
