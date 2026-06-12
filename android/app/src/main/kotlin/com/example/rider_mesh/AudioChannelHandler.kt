package com.example.rider_mesh

import android.content.Context
import android.media.*
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import kotlin.math.abs
import kotlin.math.sqrt
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.NoiseSuppressor
import android.media.audiofx.AutomaticGainControl

/**
 * Handles real-time audio capture, encoding, streaming, mixing, and playback.
 *
 * Architecture:
 *   Sender:   Mic → AudioRecord → PCM → UDP → Group Owner
 *   Mixer:    Receives UDP streams from all peers → mix PCM → send back
 *   Receiver: Receive mixed UDP → PCM → AudioTrack → Speaker
 *
 * NOTE: In production, replace raw PCM with Opus codec for compression.
 * Raw PCM is used here for clarity. See comments for where to add Opus.
 */
class AudioChannelHandler(
    private val context: Context,
    private val audioEventSink: AudioEventStreamHandler
) : MethodChannel.MethodCallHandler {

    companion object {
        private const val TAG          = "AudioHandler"
        private const val SAMPLE_RATE  = 16000        // 16kHz voice
        private const val CHANNEL_IN   = AudioFormat.CHANNEL_IN_MONO
        private const val CHANNEL_OUT  = AudioFormat.CHANNEL_OUT_MONO
        private const val ENCODING     = AudioFormat.ENCODING_PCM_16BIT
        private const val AUDIO_PORT   = 5004          // UDP port for audio
        private const val BUFFER_MS    = 20            // 20ms frames

        // PCM bytes per 20ms frame at 16kHz mono 16-bit
        private val FRAME_SIZE = (SAMPLE_RATE * BUFFER_MS / 1000) * 2
    }

    // ── State ─────────────────────────────────────────────────────────────
    private var audioRecord  : AudioRecord?      = null
    private var audioTrack   : AudioTrack?       = null
    private var udpSocket    : DatagramSocket?   = null
    private var mixerSocket  : DatagramSocket?   = null

    private var isMuted         = false
    private var isStreaming     = false
    private var isMixerActive   = false

    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())

    // ── Method Channel Handler ────────────────────────────────────────────

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startStream" -> {
                val goIp = call.argument<String>("groupOwnerIp") ?: ""
                startStream(goIp, result)
            }
            "stopStream"  -> { stopStream(); result.success(null) }
            "setMuted"    -> {
                isMuted = call.argument<Boolean>("muted") ?: false
                result.success(null)
            }
            "startMixer"  -> {
                val peerIps = call.argument<List<String>>("peerIps") ?: emptyList()
                startMixer(peerIps, result)
            }
            "stopMixer"   -> { stopMixer(); result.success(null) }
            else          -> result.notImplemented()
        }
    }

    // ── Audio Sender (all devices → Group Owner) ──────────────────────────

    /**
     * Start capturing mic audio and streaming it as UDP packets to the GO.
     *
     * Each 20ms frame:
     *   1. Capture PCM from mic
     *   2. [TODO: Encode with Opus for production — reduces 640 bytes to ~40 bytes]
     *   3. Send as UDP datagram to GO
     *   4. Calculate audio level for speaking indicator
     */
    private fun startStream(groupOwnerIp: String, result: MethodChannel.Result) {
        if (isStreaming) {
            result.success(true)
            return
        }

        val minBuf = AudioRecord.getMinBufferSize(SAMPLE_RATE, CHANNEL_IN, ENCODING)
        val bufSize = maxOf(minBuf, FRAME_SIZE * 4)

        audioRecord = AudioRecord(
            MediaRecorder.AudioSource.VOICE_COMMUNICATION,  // Enables AEC on device
            SAMPLE_RATE,
            CHANNEL_IN,
            ENCODING,
            bufSize
        )

        // Apply Acoustic Echo Cancellation if available
        val sessionId = audioRecord!!.audioSessionId
        if (AcousticEchoCanceler.isAvailable()) {
            AcousticEchoCanceler.create(sessionId)?.enabled = true
            Log.i(TAG, "AEC enabled on session $sessionId")
        }
        if (NoiseSuppressor.isAvailable()) {
            NoiseSuppressor.create(sessionId)?.enabled = true
            Log.i(TAG, "Noise suppressor enabled")
        }
        if (AutomaticGainControl.isAvailable()) {
            AutomaticGainControl.create(sessionId)?.enabled = true
            Log.i(TAG, "AGC enabled")
        }

        audioRecord!!.startRecording()
        isStreaming = true

        // Start playback track for receiving mixed audio
        startPlayback()

        val goAddress = InetAddress.getByName(groupOwnerIp)
        udpSocket = DatagramSocket()

        scope.launch {
            val buffer = ByteArray(FRAME_SIZE)
            Log.i(TAG, "Audio stream started → $groupOwnerIp:$AUDIO_PORT")

            while (isStreaming) {
                val read = audioRecord?.read(buffer, 0, FRAME_SIZE) ?: break
                if (read <= 0) continue

                // Calculate RMS audio level for speaking indicator
                val level = calculateRmsLevel(buffer, read)
                audioEventSink.sendEvent(mapOf(
                    "peerId" to "local",
                    "level"  to level
                ))

                // Send audio to Group Owner (or silence if muted)
                val sendBuffer = if (isMuted) ByteArray(FRAME_SIZE) else buffer
                val packet = DatagramPacket(sendBuffer, read, goAddress, AUDIO_PORT)
                udpSocket?.send(packet)
            }
        }

        result.success(true)
    }

    private fun startPlayback() {
        val minBuf = AudioTrack.getMinBufferSize(SAMPLE_RATE, CHANNEL_OUT, ENCODING)
        audioTrack = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(ENCODING)
                    .setSampleRate(SAMPLE_RATE)
                    .setChannelMask(CHANNEL_OUT)
                    .build()
            )
            .setBufferSizeInBytes(minBuf * 4)
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()

        audioTrack?.play()

        // Listen for incoming mixed audio from GO
        scope.launch {
            val receiveSocket = DatagramSocket(AUDIO_PORT + 1)  // Separate receive port
            val recvBuffer = ByteArray(FRAME_SIZE * 2)
            Log.i(TAG, "Listening for mixed audio on port ${AUDIO_PORT + 1}")

            while (isStreaming) {
                val packet = DatagramPacket(recvBuffer, recvBuffer.size)
                receiveSocket.receive(packet)
                audioTrack?.write(packet.data, 0, packet.length)
            }
            receiveSocket.close()
        }
    }

    private fun stopStream() {
        isStreaming = false
        audioRecord?.stop()
        audioRecord?.release()
        audioRecord = null
        audioTrack?.stop()
        audioTrack?.release()
        audioTrack = null
        udpSocket?.close()
        udpSocket = null
        Log.i(TAG, "Audio stream stopped")
    }

    // ── Audio Mixer (Group Owner only) ────────────────────────────────────

    /**
     * Start the audio mixer on the Group Owner device.
     *
     * For each 20ms frame:
     *   1. Receive UDP packets from all peers simultaneously
     *   2. Mix PCM buffers: sum samples, normalize to prevent clipping
     *   3. Send the mixed stream back to each peer (excluding their own audio)
     *
     * This is the "conference call server" running on the host phone.
     */
    private fun startMixer(peerIps: List<String>, result: MethodChannel.Result) {
        if (isMixerActive) {
            result.success(true)
            return
        }

        isMixerActive = true
        mixerSocket = DatagramSocket(AUDIO_PORT)

        // Buffer per peer: peerId → latest audio frame
        val peerBuffers = mutableMapOf<String, ByteArray>()
        val peerAddresses = peerIps.associateWith { InetAddress.getByName(it) }

        scope.launch {
            val recvBuffer = ByteArray(FRAME_SIZE + 32) // +32 for sender ID header
            Log.i(TAG, "Audio mixer started for ${peerIps.size} peers")

            while (isMixerActive) {
                val packet = DatagramPacket(recvBuffer, recvBuffer.size)
                mixerSocket?.receive(packet) ?: break

                val senderIp = packet.address.hostAddress ?: continue
                val audioData = packet.data.copyOf(FRAME_SIZE)
                peerBuffers[senderIp] = audioData

                // Report audio levels back to Flutter for speaking indicators
                val level = calculateRmsLevel(audioData, FRAME_SIZE)
                audioEventSink.sendEvent(mapOf(
                    "peerId" to senderIp,
                    "level"  to level
                ))

                // Mix all streams and send back (each peer gets mix without their own voice)
                for ((receiverIp, receiverAddr) in peerAddresses) {
                    val mixedAudio = mixStreams(
                        peerBuffers,
                        excludeIp = receiverIp  // Don't send peer their own voice
                    )
                    val outPacket = DatagramPacket(
                        mixedAudio, mixedAudio.size,
                        receiverAddr, AUDIO_PORT + 1
                    )
                    mixerSocket?.send(outPacket)
                }
            }
        }

        result.success(true)
    }

    /**
     * Mix multiple PCM audio streams into one.
     *
     * Algorithm: Sum all 16-bit samples, then normalize.
     * This is the same technique used by all conference call systems.
     *
     * @param streams Map of peer IP → PCM buffer
     * @param excludeIp Peer whose audio to exclude (they hear everyone else)
     */
    private fun mixStreams(
        streams: Map<String, ByteArray>,
        excludeIp: String
    ): ByteArray {
        val mixed = ByteArray(FRAME_SIZE)
        val sampleCount = FRAME_SIZE / 2  // 16-bit = 2 bytes per sample

        val activeStreams = streams.filter { it.key != excludeIp }
        if (activeStreams.isEmpty()) return mixed

        for (i in 0 until sampleCount) {
            var sum = 0L
            for ((_, buffer) in activeStreams) {
                if (buffer.size >= (i + 1) * 2) {
                    // Read 16-bit sample (little-endian)
                    val sample = (buffer[i * 2].toInt() and 0xFF) or
                                 (buffer[i * 2 + 1].toInt() shl 8)
                    sum += sample.toShort()
                }
            }

            // Normalize to prevent clipping
            val normalized = (sum / activeStreams.size).toInt()
                .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())

            // Write back as little-endian 16-bit
            mixed[i * 2]     = (normalized and 0xFF).toByte()
            mixed[i * 2 + 1] = ((normalized shr 8) and 0xFF).toByte()
        }

        return mixed
    }

    private fun stopMixer() {
        isMixerActive = false
        mixerSocket?.close()
        mixerSocket = null
        Log.i(TAG, "Audio mixer stopped")
    }

    // ── Utilities ─────────────────────────────────────────────────────────

    /**
     * Calculate RMS audio level from PCM buffer.
     * Returns 0.0 (silence) to 1.0 (maximum).
     */
    private fun calculateRmsLevel(buffer: ByteArray, length: Int): Double {
        var sum = 0.0
        val sampleCount = length / 2
        for (i in 0 until sampleCount) {
            val sample = (buffer[i * 2].toInt() and 0xFF) or
                         (buffer[i * 2 + 1].toInt() shl 8)
            val s = sample.toShort().toDouble()
            sum += s * s
        }
        val rms = sqrt(sum / sampleCount)
        return (rms / Short.MAX_VALUE).coerceIn(0.0, 1.0)
    }

    fun release() {
        stopStream()
        stopMixer()
        scope.cancel()
    }
}
