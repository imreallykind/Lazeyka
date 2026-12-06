package com.lazeyka.app

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.TrafficStats
import android.net.Uri
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.Settings
import androidx.core.content.FileProvider
import com.google.mlkit.common.MlKitException
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    companion object {
        private const val REQUEST_VPN = 1
        private const val PREFS = "lazeyka"
        private const val PING_URL = "http://www.gstatic.com/generate_204"
        private const val PING_TIMEOUT_SECONDS = 3
    }

    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var methods: MethodChannel? = null
    private var pendingConfig: String? = null
    private var pendingDeeplink: String? = null
    private var stateSink: EventChannel.EventSink? = null
    private var networkCallback: ConnectivityManager.NetworkCallback? = null

    private val stateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            stateSink?.success(
                mapOf(
                    "state" to intent.getStringExtra(LazeykaVpnService.EXTRA_STATE),
                    "error" to intent.getStringExtra(LazeykaVpnService.EXTRA_ERROR),
                    "since" to intent.getLongExtra(LazeykaVpnService.EXTRA_SINCE, 0L),
                )
            )
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        pendingDeeplink = deeplinkOf(intent)

        methods = MethodChannel(messenger, "lazeyka/vpn").also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "parseLinks" -> {
                        val text = call.argument<String>("text").orEmpty()
                        background(result) {
                            Core.invoke("convertShareLinksToXrayJson", JSONObject().put("text", text)).toString()
                        }
                    }
                    "ping" -> {
                        // Up to 5 outbound JSON objects per call (libXray limit).
                        val outbounds = call.argument<List<String>>("outbounds").orEmpty()
                        background(result) { ping(outbounds) }
                    }
                    "connect" -> {
                        connect(call.argument<String>("session").orEmpty())
                        result.success(null)
                    }
                    "apps" -> background(result) { launchableApps() }
                    "openVpnSettings" -> {
                        startActivity(Intent(Settings.ACTION_VPN_SETTINGS))
                        result.success(null)
                    }
                    "readLogs" -> background(result) { readLogs() }
                    "openUrl" -> {
                        val url = call.argument<String>("url").orEmpty()
                        runCatching {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        }
                        result.success(null)
                    }
                    "share" -> {
                        val text = call.argument<String>("text").orEmpty()
                        startActivity(
                            Intent.createChooser(
                                Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text),
                                null,
                            )
                        )
                        result.success(null)
                    }
                    "disconnect" -> {
                        startService(
                            Intent(this, LazeykaVpnService::class.java).setAction(LazeykaVpnService.ACTION_DISCONNECT)
                        )
                        result.success(null)
                    }
                    "state" -> result.success(currentState())
                    // Shared with the :vpn process (same app sandbox), e.g. for geo files.
                    "filesDir" -> result.success(filesDir.absolutePath)
                    "abi" -> result.success(Build.SUPPORTED_ABIS.firstOrNull())
                    "isTv" -> result.success(isTv())
                    "installApk" -> result.success(installApk(call.argument<String>("path").orEmpty()))
                    // Xray runs under this app's UID and the app is excluded from the TUN,
                    // so UID counters equal the tunnel's traffic.
                    "traffic" -> {
                        val uid = Process.myUid()
                        result.success(mapOf("rx" to TrafficStats.getUidRxBytes(uid), "tx" to TrafficStats.getUidTxBytes(uid)))
                    }
                    // null when the user closed the scanner.
                    "scanQr" -> {
                        val options = GmsBarcodeScannerOptions.Builder()
                            .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
                            .build()
                        GmsBarcodeScanning.getClient(this, options).startScan()
                            .addOnSuccessListener { result.success(it.rawValue) }
                            .addOnCanceledListener { result.success(null) }
                            .addOnFailureListener {
                                // Closing the scanner (Back or ✕) can come back as a failure instead of a
                                // cancel: CANCELLED, or INTERNAL "Failed to scan code" on some phones.
                                val code = (it as? MlKitException)?.errorCode
                                if (code == MlKitException.CANCELLED || code == MlKitException.INTERNAL) result.success(null)
                                else result.error("scan", "$code: ${it.message}", null)
                            }
                    }
                    "takeDeeplink" -> {
                        result.success(pendingDeeplink)
                        pendingDeeplink = null
                    }
                    // Keystore AES takes a few ms: fine on the main thread, and keeps the write order.
                    "getPref" -> {
                        val stored = getSharedPreferences(PREFS, MODE_PRIVATE)
                            .getString(call.argument<String>("key"), null)
                        result.success(stored?.let { runCatching { Secure.decrypt(it) }.getOrNull() })
                    }
                    "setPref" -> {
                        val key = call.argument<String>("key").orEmpty()
                        val value = call.argument<String>("value")
                        val stored = if (value != null && key in Secure.secretPrefs) Secure.encrypt(value) else value
                        getSharedPreferences(PREFS, MODE_PRIVATE).edit().putString(key, stored).apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        EventChannel(messenger, "lazeyka/vpn/state").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                stateSink = events
                val filter = IntentFilter(LazeykaVpnService.BROADCAST_STATE)
                if (Build.VERSION.SDK_INT >= 33) {
                    registerReceiver(stateReceiver, filter, RECEIVER_NOT_EXPORTED)
                } else {
                    registerReceiver(stateReceiver, filter)
                }
            }

            override fun onCancel(arguments: Any?) {
                runCatching { unregisterReceiver(stateReceiver) }
                stateSink = null
            }
        })

        // Default network of this app = the physical one (the app is excluded from the TUN).
        EventChannel(messenger, "lazeyka/network").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                val cm = getSystemService(ConnectivityManager::class.java)
                networkCallback = object : ConnectivityManager.NetworkCallback() {
                    override fun onCapabilitiesChanged(network: android.net.Network, caps: NetworkCapabilities) {
                        val type = when {
                            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
                            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
                            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
                            else -> "other"
                        }
                        main.post { events.success("$type:$network") }
                    }

                    override fun onLost(network: android.net.Network) {
                        main.post { events.success("none") }
                    }
                }.also { cm.registerDefaultNetworkCallback(it) }
            }

            override fun onCancel(arguments: Any?) = stopNetworkCallback()
        })

        EventChannel(messenger, "lazeyka/ping").setStreamHandler(object : EventChannel.StreamHandler {
            @Volatile
            private var active = false

            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                active = true
                val args = arguments as? Map<*, *>
                val outbounds = (args?.get("outbounds") as? List<*>)?.map { it.toString() }.orEmpty()
                val configs = JSONArray()
                outbounds.forEach { outbound ->
                    configs.put(
                        JSONObject().put(
                            "xrayJson",
                            JSONObject().put("outbounds", JSONArray().put(JSONObject(outbound))).toString()
                        )
                    )
                }
                val payload = JSONObject()
                    .put("configs", configs)
                    .put("timeout", PING_TIMEOUT_SECONDS)
                    .put("url", PING_URL)
                    .put("concurrency", 16)
                    .toString()
                worker.execute {
                    runCatching {
                        libXray.LibXray.pingStream(payload, object : libXray.PingCallback {
                            override fun onResult(line: String?) {
                                if (!active || line.isNullOrEmpty()) return
                                main.post {
                                    if (active) events.success(line)
                                }
                            }
                        })
                    }
                    main.post {
                        if (active) events.endOfStream()
                    }
                }
            }

            override fun onCancel(arguments: Any?) {
                active = false
            }
        })

        if (Build.VERSION.SDK_INT >= 33) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 0)
        }
    }

    // The activity (Back) goes away without the streams being cancelled.
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        stopListening()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun stopNetworkCallback() {
        networkCallback?.let { runCatching { getSystemService(ConnectivityManager::class.java).unregisterNetworkCallback(it) } }
        networkCallback = null
    }

    private fun stopListening() {
        stopNetworkCallback()
        runCatching { unregisterReceiver(stateReceiver) }
        stateSink = null
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        deeplinkOf(intent)?.let { methods?.invokeMethod("deeplink", it) }
    }

    /** TV-1. `adb shell am start -n com.lazeyka.app/.MainActivity --ez tv true` shows the TV UI on a phone. */
    private fun isTv(): Boolean =
        resources.configuration.uiMode and Configuration.UI_MODE_TYPE_MASK == Configuration.UI_MODE_TYPE_TELEVISION ||
            packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK) ||
            intent?.getBooleanExtra("tv", false) == true

    /** lazeyka://add?url=<subscription or share link> */
    private fun deeplinkOf(intent: Intent?): String? {
        val uri = intent?.data ?: return null
        if (uri.scheme != "lazeyka" || uri.host != "add") return null
        return uri.getQueryParameter("url")?.takeIf { it.isNotBlank() }
    }

    private fun background(result: MethodChannel.Result, block: () -> Any?) {
        worker.execute {
            val value = runCatching(block)
            main.post {
                value.fold({ result.success(it) }, { result.error("failed", it.message, null) })
            }
        }
    }

    private fun ping(outbounds: List<String>): List<Map<String, Any?>> {
        val configs = JSONArray()
        outbounds.forEach { outbound ->
            configs.put(JSONObject().put("xrayJson", JSONObject().put("outbounds", JSONArray().put(JSONObject(outbound))).toString()))
        }
        val response = Core.call(
            "pingBatch",
            JSONObject().put("configs", configs).put("timeout", PING_TIMEOUT_SECONDS).put("url", PING_URL)
        )
        val results = response.getJSONObject("data").optJSONArray("results") ?: JSONArray()
        return (0 until results.length()).map { i ->
            val r = results.getJSONObject(i)
            mapOf("success" to r.optBoolean("success"), "delay" to r.optLong("delay"), "error" to r.optString("error"))
        }
    }

    /** Apps with a launcher icon, for per-app split tunneling. */
    private fun launchableApps(): List<Map<String, String>> {
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return packageManager.queryIntentActivities(launcher, 0)
            .map { it.activityInfo.packageName to it.loadLabel(packageManager).toString() }
            .filter { it.first != packageName }
            .distinctBy { it.first }
            .sortedBy { it.second.lowercase() }
            .map { mapOf("package" to it.first, "label" to it.second) }
    }

    /** Last ~256 KB of the core log (current file, then the rotated one if short). */
    /** UPD-3: system installer for a downloaded APK (same signing key required by Android). */
    private fun installApk(path: String): Boolean {
        if (!packageManager.canRequestPackageInstalls()) {
            // Some TVs have no "install unknown apps" screen: open the general settings instead.
            runCatching {
                startActivity(
                    Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
                )
            }.recoverCatching { startActivity(Intent(Settings.ACTION_SETTINGS)) }
            return false
        }
        val uri = FileProvider.getUriForFile(this, "$packageName.update", File(path))
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        return true
    }

    private fun readLogs(): String {
        val dir = LazeykaVpnService.logDir(this)
        val text = listOf("xray.log.1", "xray.log")
            .map { java.io.File(dir, it) }
            .filter { it.exists() }
            .joinToString("") { it.readText() }
        return text.takeLast(256 * 1024)
    }

    private fun connect(session: String) {
        val consent = VpnService.prepare(this)
        if (consent != null) {
            pendingConfig = session
            startActivityForResult(consent, REQUEST_VPN)
        } else {
            startVpn(session)
        }
    }

    private fun startVpn(session: String) {
        startForegroundService(
            Intent(this, LazeykaVpnService::class.java)
                .setAction(LazeykaVpnService.ACTION_CONNECT)
                .putExtra(LazeykaVpnService.EXTRA_SESSION, session)
        )
    }

    @Deprecated("Activity result API is not available on FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_VPN) return
        val config = pendingConfig
        pendingConfig = null
        if (resultCode == RESULT_OK && config != null) {
            startVpn(config)
        } else {
            stateSink?.success(mapOf("state" to LazeykaVpnService.STATE_ERROR, "error" to "Нет разрешения на VPN"))
        }
    }

    /** The state file can be stale after a crash, so a "connected" claim is checked against the system. */
    private fun currentState(): Map<String, Any?> {
        val disconnected = mapOf("state" to LazeykaVpnService.STATE_DISCONNECTED, "since" to 0L)
        val saved = runCatching { LazeykaVpnService.stateFile(this).readText().trim() }.getOrNull()
            ?: return disconnected
        val state = saved.substringBefore(' ')
        val since = saved.substringAfter(' ', "0").toLongOrNull() ?: 0L
        if (state == LazeykaVpnService.STATE_CONNECTED) {
            val cm = getSystemService(ConnectivityManager::class.java)
            val vpnUp = cm.allNetworks.any {
                cm.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true
            }
            if (!vpnUp) return disconnected
        }
        return mapOf("state" to state, "since" to since)
    }
}
