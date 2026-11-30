package com.lazeyka.app

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * AES-GCM with a key that never leaves Android Keystore: subscriptions and the
 * saved VPN session (they hold server keys) are stored encrypted (MVP-TZ section 5).
 */
object Secure {
    private const val ALIAS = "lazeyka-data"
    private const val PREFIX = "enc1:"
    private const val IV_BYTES = 12

    /** Prefs keys stored encrypted. */
    val secretPrefs = setOf("subs")

    @Synchronized
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as SecretKey?)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .build()
            )
            generateKey()
        }
    }

    fun encrypt(plain: String): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key()) }
        val data = cipher.iv + cipher.doFinal(plain.toByteArray())
        return PREFIX + Base64.encodeToString(data, Base64.NO_WRAP)
    }

    /** Values written before encryption existed are returned as they are. */
    fun decrypt(stored: String): String {
        if (!stored.startsWith(PREFIX)) return stored
        val data = Base64.decode(stored.substring(PREFIX.length), Base64.NO_WRAP)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, data, 0, IV_BYTES))
        }
        return String(cipher.doFinal(data, IV_BYTES, data.size - IV_BYTES))
    }
}
