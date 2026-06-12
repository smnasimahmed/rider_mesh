package com.example.rider_mesh

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import android.util.Log

/**
 * Streams peer connection/disconnection events from native to Flutter.
 *
 * Events sent as Map with keys:
 *   type      → "peer_connected" | "peer_disconnected" | "group_created" | "group_owner_changed"
 *   peerId    → endpoint/IP identifier
 *   peerIp    → IP address
 *   peerName  → display name
 */
class PeerEventStreamHandler : EventChannel.StreamHandler {

    companion object {
        private const val TAG = "PeerEventStream"
    }

    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        eventSink = sink
        Log.i(TAG, "Peer event stream listening")
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
        Log.i(TAG, "Peer event stream cancelled")
    }

    /**
     * Send a peer event to Flutter.
     * Always dispatches on main thread (Flutter requirement).
     */
    fun sendEvent(event: Map<String, Any?>) {
        mainHandler.post {
            eventSink?.success(event)
        }
    }

    fun sendError(code: String, message: String) {
        mainHandler.post {
            eventSink?.error(code, message, null)
        }
    }
}

/**
 * Streams audio level events from native to Flutter.
 *
 * Events sent as Map with keys:
 *   peerId → peer identifier (IP address or "local")
 *   level  → Double 0.0 to 1.0 (RMS audio level)
 *
 * Fires ~50 times per second per peer (every 20ms audio frame).
 * Riverpod's .family provider ensures only the specific rider's
 * widget rebuilds, keeping UI performant.
 */
class AudioEventStreamHandler : EventChannel.StreamHandler {

    companion object {
        private const val TAG = "AudioEventStream"
    }

    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        eventSink = sink
        Log.i(TAG, "Audio event stream listening")
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
        Log.i(TAG, "Audio event stream cancelled")
    }

    fun sendEvent(event: Map<String, Any?>) {
        mainHandler.post {
            eventSink?.success(event)
        }
    }
}
