package com.lazeyka.app

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.VpnService
import android.os.Process
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/**
 * 1.0-TZ AN-1: VPN on/off from the quick settings. Turns on with the last session
 * the app sent; without one (or without the VPN permission) it opens the app.
 */
class VpnTileService : TileService() {

    companion object {
        /** Ask the system to redraw the tile (it is an active tile: no polling). */
        fun refresh(context: Context) {
            runCatching {
                requestListeningState(context, ComponentName(context, VpnTileService::class.java))
            }
        }
    }

    /**
     * The saved state, unless the service died without writing "disconnected"
     * (e.g. the process was killed): then our VPN network is gone.
     */
    private fun currentState(): String {
        val state = LazeykaVpnService.readState(this)
        if (state != LazeykaVpnService.STATE_CONNECTED && state != LazeykaVpnService.STATE_BLOCKED) return state
        val cm = getSystemService(ConnectivityManager::class.java)
        val ours = cm.allNetworks.any { network ->
            val caps = cm.getNetworkCapabilities(network) ?: return@any false
            caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN) &&
                (Build.VERSION.SDK_INT < 29 || caps.ownerUid == Process.myUid())
        }
        return if (ours) state else LazeykaVpnService.STATE_DISCONNECTED
    }

    private fun isOn(state: String) =
        state != LazeykaVpnService.STATE_DISCONNECTED && state != LazeykaVpnService.STATE_ERROR

    override fun onStartListening() {
        super.onStartListening()
        val tile = qsTile ?: return
        val state = currentState()
        val on = isOn(state)
        tile.state = if (on) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = getString(R.string.app_name)
        if (Build.VERSION.SDK_INT >= 29) {
            tile.subtitle = when (state) {
                LazeykaVpnService.STATE_CONNECTING -> getString(R.string.tile_connecting)
                LazeykaVpnService.STATE_CONNECTED -> LazeykaVpnService.lastLabel(this)
                LazeykaVpnService.STATE_BLOCKED -> getString(R.string.tile_blocked)
                else -> null
            }
        }
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        if (isOn(currentState())) {
            startService(Intent(this, LazeykaVpnService::class.java).setAction(LazeykaVpnService.ACTION_DISCONNECT))
            return
        }
        val ready = VpnService.prepare(this) == null && LazeykaVpnService.lastSessionFile(this).exists()
        if (!ready) {
            openApp()
            return
        }
        startForegroundService(
            Intent(this, LazeykaVpnService::class.java).setAction(LazeykaVpnService.ACTION_CONNECT_LAST)
        )
        qsTile?.let {
            it.state = Tile.STATE_ACTIVE
            it.updateTile()
        }
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun openApp() {
        val intent = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (Build.VERSION.SDK_INT >= 34) {
            startActivityAndCollapse(
                PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE)
            )
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
