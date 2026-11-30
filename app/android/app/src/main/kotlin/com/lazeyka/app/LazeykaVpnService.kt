package com.lazeyka.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.util.Log
import libXray.DialerController
import libXray.LibXray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors

/**
 * Runs in its own process (":vpn"): libXray refuses pingBatch while runXray is
 * active in the same process, so the UI process stays free for pings.
 *
 * Traffic path: apps -> TUN (this VpnService) -> Xray `tun` inbound -> outbounds.
 * Xray gets the TUN fd through the config root `env` ("xray.tun.fd").
 *
 * A session (Xray config + kill switch + per-app split) is saved to disk, so the
 * system can restart the service on its own: Android "Always-on VPN", or after
 * the process died (START_STICKY).
 */
class LazeykaVpnService : VpnService() {

    companion object {
        const val ACTION_CONNECT = "com.lazeyka.app.CONNECT"
        const val ACTION_DISCONNECT = "com.lazeyka.app.DISCONNECT"

        /** The quick settings tile: reconnect with the last session the app sent. */
        const val ACTION_CONNECT_LAST = "com.lazeyka.app.CONNECT_LAST"

        /** JSON: {"config": <xray json string>, "killSwitch": bool, "split": {"mode": off|exclude|include, "apps": [...]}} */
        const val EXTRA_SESSION = "session"

        const val BROADCAST_STATE = "com.lazeyka.app.VPN_STATE"
        const val EXTRA_STATE = "state"
        const val EXTRA_ERROR = "error"
        const val EXTRA_SINCE = "since"

        const val STATE_CONNECTING = "connecting"
        const val STATE_CONNECTED = "connected"
        const val STATE_DISCONNECTED = "disconnected"
        const val STATE_ERROR = "error"

        /** Kill switch holds the TUN with no core behind it: all traffic is dropped. */
        const val STATE_BLOCKED = "blocked"

        private const val TAG = "LazeykaVpn"
        private const val CHANNEL_ID = "vpn"
        private const val NOTIFICATION_ID = 1

        // TUN addressing; DNS_ADDR is answered by Xray's dns outbound (routing rule on port 53).
        // The subnets are mirrored in _tunSubnets (lib/core/xray_config.dart).
        private const val TUN_ADDR4 = "172.19.0.1"
        private const val TUN_ADDR6 = "fdfe:dcba:9876::1"
        private const val DNS_ADDR = "172.19.0.2"
        private const val MTU = 1500

        /** KS-4: attempts with growing pauses before giving up. */
        private val RETRY_DELAYS_MS = longArrayOf(0, 1_000, 2_000, 4_000, 8_000)
        private const val MAX_LOG_BYTES = 5L * 1024 * 1024

        /** Last state as "<state> <sinceMillis>", written here and read by the UI process on start. */
        fun stateFile(context: Context) = File(context.filesDir, "vpn_state")

        fun sessionFile(context: Context) = File(context.filesDir, "vpn_session.json")

        /** Kept after disconnecting (unlike [sessionFile]), for the tile. */
        fun lastSessionFile(context: Context) = File(context.filesDir, "vpn_last_session.json")

        /** `state since`, written on every change; the tile reads it. */
        fun readState(context: Context): String =
            runCatching { stateFile(context).readText().substringBefore(' ') }.getOrNull() ?: STATE_DISCONNECTED

        /** Server label of the last session, for the tile subtitle. */
        fun lastLabel(context: Context): String? = runCatching {
            JSONObject(Secure.decrypt(lastSessionFile(context).readText()))
                .optJSONObject("notify")?.optString("label")?.takeIf { it.isNotEmpty() }
        }.getOrNull()

        fun logDir(context: Context) = File(context.filesDir, "logs")
    }

    private val worker = Executors.newSingleThreadExecutor()
    private var tun: ParcelFileDescriptor? = null

    @Volatile
    private var generation = 0

    // AN-2: what the notification says while connected.
    private val main = Handler(Looper.getMainLooper())
    private val prober = Executors.newSingleThreadExecutor()
    private val probeSoon = Runnable { prober.execute { probe() } }
    private var networkCallback: ConnectivityManager.NetworkCallback? = null

    @Volatile
    private var notify: JSONObject? = null

    @Volatile
    private var netState: String? = null

    @Volatile
    private var state = STATE_DISCONNECTED

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_CONNECT -> {
                val session = intent.getStringExtra(EXTRA_SESSION) ?: return START_NOT_STICKY
                val sealed = Secure.encrypt(session)
                runCatching { sessionFile(this).writeText(sealed) }
                runCatching { lastSessionFile(this).writeText(sealed) }
                start(session)
            }
            ACTION_CONNECT_LAST -> {
                val sealed = runCatching { lastSessionFile(this).readText() }.getOrNull()
                val session = sealed?.let { runCatching { Secure.decrypt(it) }.getOrNull() }
                if (session == null) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                runCatching { sessionFile(this).writeText(sealed) }
                start(session)
            }
            ACTION_DISCONNECT -> {
                generation++
                runCatching { sessionFile(this).delete() }
                worker.execute { shutDown(STATE_DISCONNECTED) }
                return START_NOT_STICKY
            }
            // Always-on VPN (SERVICE_INTERFACE) or a sticky restart (null intent): resume the saved session.
            else -> {
                val session = runCatching { Secure.decrypt(sessionFile(this).readText()) }.getOrNull()
                if (session == null) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                start(session)
            }
        }
        return START_STICKY
    }

    /** The user revoked the VPN in system settings or another VPN took over. */
    override fun onRevoke() {
        generation++
        runCatching { sessionFile(this).delete() }
        worker.execute { shutDown(STATE_DISCONNECTED) }
    }

    override fun onDestroy() {
        unwatchNetwork()
        prober.shutdownNow()
        worker.execute { stopCore(); closeTun() }
        worker.shutdown()
        super.onDestroy()
    }

    private fun start(session: String) {
        notify = runCatching { JSONObject(session).optJSONObject("notify") }.getOrNull()
        netState = null
        startInForeground(getString(R.string.vpn_on))
        val gen = ++generation
        worker.execute { connect(JSONObject(session), gen) }
    }

    private fun connect(session: JSONObject, gen: Int) {
        val killSwitch = session.optBoolean("killSwitch")
        var lastError: String? = null
        for ((attempt, delay) in RETRY_DELAYS_MS.withIndex()) {
            if (gen != generation) return
            if (delay > 0) Thread.sleep(delay)
            if (gen != generation) return
            publish(STATE_CONNECTING, if (attempt > 0) "попытка ${attempt + 1}" else null)
            try {
                stopCore()
                // The new TUN replaces the old one atomically: no moment without a VPN interface.
                val fresh = establish(session.optJSONObject("split"))
                closeTun()
                tun = fresh
                runCore(session.getString("config"), fresh)
                publish(STATE_CONNECTED)
                startInForeground(connectedText())
                main.post { watchNetwork() }
                return
            } catch (e: NoPermission) {
                lastError = e.message
                break
            } catch (e: Exception) {
                Log.e(TAG, "connect attempt ${attempt + 1} failed", e)
                lastError = e.message
            }
        }
        if (gen != generation) return
        main.post { unwatchNetwork() }
        if (killSwitch && tun != null) {
            // KS-2/KS-3: hold the TUN with no core; the UI offers "Переподключить" / "Выключить защиту".
            stopCore()
            publish(STATE_BLOCKED, lastError)
            startInForeground(getString(R.string.vpn_blocked))
        } else {
            shutDown(STATE_ERROR, lastError)
        }
    }

    private class NoPermission(message: String) : Exception(message)

    private fun establish(split: JSONObject?): ParcelFileDescriptor {
        val builder = Builder()
            .setSession(getString(R.string.app_name))
            .setMtu(MTU)
            .addAddress(TUN_ADDR4, 30)
            .addAddress(TUN_ADDR6, 126)
            .addRoute("0.0.0.0", 0)
            .addRoute("::", 0)
            .addDnsServer(DNS_ADDR)
        if (Build.VERSION.SDK_INT >= 29) builder.setMetered(false)

        val apps = split?.optJSONArray("apps")
        val packages = (0 until (apps?.length() ?: 0)).map { apps!!.getString(it) }
        when (split?.optString("mode")) {
            // Only the chosen apps use the VPN; this app is never among them.
            "include" -> packages.filter { it != packageName }.forEach { runCatching { builder.addAllowedApplication(it) } }
            "exclude" -> (packages + packageName).distinct().forEach { runCatching { builder.addDisallowedApplication(it) } }
            // Xray's own sockets must not loop back into the TUN.
            else -> builder.addDisallowedApplication(packageName)
        }
        return builder.establish() ?: throw NoPermission("Нет разрешения на VPN")
    }

    private fun runCore(config: String, pfd: ParcelFileDescriptor) {
        LibXray.registerDialerController(object : DialerController {
            override fun protectFd(fd: Long): Boolean = protect(fd.toInt())
        })
        rotateLogs()
        val json = JSONObject(config)
        json.put("env", (json.optJSONObject("env") ?: JSONObject()).put("xray.tun.fd", pfd.fd.toString()))
        Core.call("runXray", JSONObject().put("xrayJson", json.toString()))
    }

    /** LOG-1: keep the core log under ~5 MB (current + one previous file). */
    private fun rotateLogs() {
        val dir = logDir(this).apply { mkdirs() }
        val log = File(dir, "xray.log")
        if (log.length() > MAX_LOG_BYTES) {
            log.renameTo(File(dir, "xray.log.1"))
        }
    }

    private fun stopCore() {
        runCatching { Core.invoke("stopXray") }
    }

    private fun closeTun() {
        runCatching { tun?.close() }
        tun = null
    }

    private fun shutDown(state: String, error: String? = null) {
        main.post { unwatchNetwork() }
        stopCore()
        closeTun()
        stopForeground(STOP_FOREGROUND_REMOVE)
        publish(state, error)
        stopSelf()
    }

    private fun publish(state: String, error: String? = null) {
        this.state = state
        val since = System.currentTimeMillis()
        runCatching { stateFile(this).writeText("$state $since") }
        sendBroadcast(
            Intent(BROADCAST_STATE)
                .setPackage(packageName)
                .putExtra(EXTRA_STATE, state)
                .putExtra(EXTRA_ERROR, error)
                .putExtra(EXTRA_SINCE, since)
        )
        VpnTileService.refresh(this)
    }

    /** "Подключено · 🇫🇷 Франция · Интернет без ограничений"; texts come from the app, in its language. */
    private fun connectedText(): String {
        val n = notify ?: return getString(R.string.vpn_on)
        val status = when (netState) {
            NetProbe.OPEN -> n.optString("open")
            NetProbe.WHITELIST -> n.optString("whitelist")
            else -> ""
        }
        return listOf(n.optString("on").ifEmpty { getString(R.string.vpn_on) }, n.optString("label"), status)
            .filter { it.isNotEmpty() }
            .joinToString(" · ")
    }

    /** Re-check the network when the physical one changes (the VPN itself is not watched). */
    private fun watchNetwork() {
        if (notify?.optBoolean("probe") != true) return
        // Reconnect (another server): already watching, but the status is reset.
        if (networkCallback != null) {
            probeLater()
            return
        }
        val cm = getSystemService(ConnectivityManager::class.java)
        val request = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
            .build()
        networkCallback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) = probeLater()
            override fun onLost(network: Network) = probeLater()
        }.also { runCatching { cm.registerNetworkCallback(request, it) } }
        probeLater()
    }

    private fun unwatchNetwork() {
        main.removeCallbacks(probeSoon)
        networkCallback?.let { cb ->
            runCatching { getSystemService(ConnectivityManager::class.java).unregisterNetworkCallback(cb) }
        }
        networkCallback = null
    }

    /** Networks flap while switching: wait for them to settle. */
    private fun probeLater() {
        main.removeCallbacks(probeSoon)
        main.postDelayed(probeSoon, 2000)
    }

    private fun probe() {
        val servers = notify?.optJSONArray("servers") ?: return
        val endpoints = (0 until servers.length()).mapNotNull { i ->
            servers.optJSONArray(i)?.let { it.optString(0) to it.optInt(1) }
        }
        val result = NetProbe.run(endpoints)
        if (state != STATE_CONNECTED) return
        netState = result
        main.post { if (state == STATE_CONNECTED) updateNotification(connectedText()) }
    }

    private fun updateNotification(text: String) {
        getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, buildNotification(text))
    }

    private fun startInForeground(text: String) {
        val notification = buildNotification(text)
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun buildNotification(text: String): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, getString(R.string.vpn_channel), NotificationManager.IMPORTANCE_LOW)
        )
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE
        )
        val stop = PendingIntent.getService(
            this, 1, Intent(this, LazeykaVpnService::class.java).setAction(ACTION_DISCONNECT),
            PendingIntent.FLAG_IMMUTABLE
        )
        return Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_lazeyka)
            .setContentTitle(getString(R.string.app_name))
            .setContentText(text)
            .setContentIntent(open)
            .addAction(Notification.Action.Builder(null, getString(R.string.vpn_stop), stop).build())
            .setOngoing(true)
            .build()
    }
}
