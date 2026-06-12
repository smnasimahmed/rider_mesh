package com.example.rider_mesh

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {

    companion object {
        const val NETWORK_CHANNEL      = "com.ridermesh/network"
        const val AUDIO_CHANNEL        = "com.ridermesh/audio"
        const val PEER_EVENT_CHANNEL   = "com.ridermesh/peer_events"
        const val AUDIO_EVENT_CHANNEL  = "com.ridermesh/audio_events"
    }

    private lateinit var networkHandler : NetworkChannelHandler
    private lateinit var audioHandler   : AudioChannelHandler
    private lateinit var peerEventSink  : PeerEventStreamHandler
    private lateinit var audioEventSink : AudioEventStreamHandler

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // ── Event stream handlers ─────────────────────────────────────────
        peerEventSink  = PeerEventStreamHandler()
        audioEventSink = AudioEventStreamHandler()

        EventChannel(messenger, PEER_EVENT_CHANNEL)
            .setStreamHandler(peerEventSink)

        EventChannel(messenger, AUDIO_EVENT_CHANNEL)
            .setStreamHandler(audioEventSink)

        // ── Method channel handlers ───────────────────────────────────────
        networkHandler = NetworkChannelHandler(this, peerEventSink)
        audioHandler   = AudioChannelHandler(this, audioEventSink)

        MethodChannel(messenger, NETWORK_CHANNEL)
            .setMethodCallHandler(networkHandler)

        MethodChannel(messenger, AUDIO_CHANNEL)
            .setMethodCallHandler(audioHandler)
    }

    override fun onDestroy() {
        audioHandler.release()
        networkHandler.release()
        super.onDestroy()
    }
}
