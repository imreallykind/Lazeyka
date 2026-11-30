package com.lazeyka.app

import java.net.HttpURLConnection
import java.net.InetSocketAddress
import java.net.Socket
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.Future

/**
 * 1.0-TZ AN-2: the "white lists" check of lib/core/whitelist.dart for the VPN service,
 * so the notification stays right while the app is closed. Runs outside the VPN:
 * this app is excluded from the TUN, so its sockets use the physical network.
 */
object NetProbe {
    const val OPEN = "open"
    const val WHITELIST = "whitelist"

    private val ruProbes = listOf("https://ya.ru/", "https://vk.com/", "https://www.gosuslugi.ru/")
    private val intlProbes = listOf(
        "https://www.gstatic.com/generate_204",
        "https://cp.cloudflare.com/generate_204",
        "https://example.com/",
    )
    private const val TIMEOUT_MS = 4000

    /** [OPEN], [WHITELIST], or null when not even Russian sites answer. */
    fun run(servers: List<Pair<String, Int>>): String? {
        val pool = Executors.newFixedThreadPool(9)
        try {
            val ru = ruProbes.map { url -> pool.submit<Boolean> { http(url) } }
            val intl = intlProbes.map { url -> pool.submit<Boolean> { http(url) } } +
                servers.take(3).map { (host, port) -> pool.submit<Boolean> { tcp(host, port) } }
            if (!ru.anyTrue()) return null
            return if (intl.anyTrue()) OPEN else WHITELIST
        } finally {
            pool.shutdownNow()
        }
    }

    private fun List<Future<Boolean>>.anyTrue() = any { runCatching { it.get() }.getOrDefault(false) }

    private fun http(url: String): Boolean = runCatching {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.requestMethod = "HEAD"
        connection.instanceFollowRedirects = false
        connection.connectTimeout = TIMEOUT_MS
        connection.readTimeout = TIMEOUT_MS
        connection.setRequestProperty("User-Agent", "Lazeyka")
        try {
            connection.responseCode
            true
        } finally {
            connection.disconnect()
        }
    }.getOrDefault(false)

    private fun tcp(host: String, port: Int): Boolean = runCatching {
        Socket().use { it.connect(InetSocketAddress(host, port), TIMEOUT_MS) }
        true
    }.getOrDefault(false)
}
