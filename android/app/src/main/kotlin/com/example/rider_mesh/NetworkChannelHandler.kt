package com.example.rider_mesh

import android.content.Context
import android.net.wifi.p2p.*
import android.net.wifi.p2p.WifiP2pManager.*
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import android.os.Looper
import android.util.Log

/**
 * Handles all Wi-Fi Direct (P2P) network operations.
 *
 * Flow:
 *   startGroup()  → this device becomes Group Owner (GO)
 *   joinGroup()   → this device connects to an existing GO
 *   The GO assigns IP addresses like a mini router (192.168.49.x)
 */
class NetworkChannelHandler(
    private val context: Context,
    private val peerEventSink: PeerEventStreamHandler
) : MethodChannel.MethodCallHandler {

    companion object {
        private const val TAG = "NetworkHandler"
    }

    private val wifiP2pManager: WifiP2pManager =
        context.getSystemService(Context.WIFI_P2P_SERVICE) as WifiP2pManager

    private val channel: WifiP2pManager.Channel =
        wifiP2pManager.initialize(context, Looper.getMainLooper(), null)

    // ── Method Channel Handler ────────────────────────────────────────────

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startGroup"      -> startGroup(result)
            "joinGroup"       -> {
                val address = call.argument<String>("address") ?: ""
                joinGroup(address, result)
            }
            "disconnectGroup" -> disconnectGroup(result)
            "getLocalIp"      -> getLocalIp(result)
            else              -> result.notImplemented()
        }
    }

    // ── Wi-Fi Direct Operations ───────────────────────────────────────────

    /**
     * Create a new Wi-Fi Direct group.
     * This device becomes the Group Owner (GO) — acts like a Wi-Fi hotspot.
     * Other devices connect to us. GO IP is always 192.168.49.1.
     */
    private fun startGroup(result: MethodChannel.Result) {
        wifiP2pManager.createGroup(channel, object : ActionListener {
            override fun onSuccess() {
                Log.i(TAG, "Wi-Fi Direct group created. I am the Group Owner.")
                // Notify Flutter of group creation
                peerEventSink.sendEvent(mapOf(
                    "type" to "group_created",
                    "goIp" to "192.168.49.1"  // Standard GO IP
                ))
                result.success(true)
            }

            override fun onFailure(reason: Int) {
                Log.e(TAG, "createGroup failed. Reason: $reason")
                result.success(false)
            }
        })
    }

    /**
     * Connect to an existing Wi-Fi Direct group as a peer.
     * @param address The MAC address or IP of the Group Owner.
     */
    private fun joinGroup(address: String, result: MethodChannel.Result) {
        val config = WifiP2pConfig().apply {
            deviceAddress = address
            wps.setup = android.net.wifi.WpsInfo.PBC
        }

        wifiP2pManager.connect(channel, config, object : ActionListener {
            override fun onSuccess() {
                Log.i(TAG, "Connecting to group at $address")
                result.success(true)
            }

            override fun onFailure(reason: Int) {
                Log.e(TAG, "connect failed. Reason: $reason")
                result.success(false)
            }
        })
    }

    /**
     * Disconnect and remove the current Wi-Fi Direct group.
     */
    private fun disconnectGroup(result: MethodChannel.Result) {
        wifiP2pManager.removeGroup(channel, object : ActionListener {
            override fun onSuccess() {
                Log.i(TAG, "Group removed")
                result.success(null)
            }

            override fun onFailure(reason: Int) {
                Log.e(TAG, "removeGroup failed. Reason: $reason")
                result.success(null)
            }
        })
    }

    /**
     * Get the local IP address within the current Wi-Fi Direct group.
     * GO is always 192.168.49.1. Peers are 192.168.49.x.
     */
    private fun getLocalIp(result: MethodChannel.Result) {
        try {
            val interfaces = java.net.NetworkInterface.getNetworkInterfaces()
            for (iface in interfaces) {
                if (iface.name.startsWith("p2p")) {
                    for (addr in iface.inetAddresses) {
                        if (!addr.isLoopbackAddress && addr is java.net.Inet4Address) {
                            Log.i(TAG, "Local P2P IP: ${addr.hostAddress}")
                            result.success(addr.hostAddress)
                            return
                        }
                    }
                }
            }
            result.success(null)
        } catch (e: Exception) {
            Log.e(TAG, "getLocalIp error", e)
            result.success(null)
        }
    }

    fun release() {
        try {
            wifiP2pManager.removeGroup(channel, null)
        } catch (e: Exception) {
            Log.e(TAG, "release error", e)
        }
    }
}
