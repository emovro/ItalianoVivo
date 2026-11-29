package com.ren.italianovivo

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import android.util.Base64
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * One string kept encrypted (AES-GCM, its key in the Android Keystore) in a
 * file outside Auto Backup: the AI settings, API key included. The format is
 * the one the app has always written, so settings saved before still read.
 */
class SecretFile(private val file: File) {
    private val atomic = AtomicFile(file)

    /** The string written last; null when there is none, or it cannot be read. */
    fun read(): String? = runCatching {
        val raw = atomic.openRead().bufferedReader().use { it.readText() }
        if (raw.startsWith(PREFIX)) {
            decrypt(raw)
        } else {
            // Written in the clear by an early version: encrypted from now on.
            runCatching { write(raw) }
            raw
        }
    }.getOrNull()

    fun write(plain: String) {
        file.parentFile?.mkdirs()
        val output = atomic.startWrite()
        try {
            output.write(encrypt(plain).toByteArray(Charsets.UTF_8))
            atomic.finishWrite(output)
        } catch (error: Throwable) {
            atomic.failWrite(output)
            throw error
        }
    }

    private fun encrypt(plain: String): String {
        val cipher = Cipher.getInstance(TRANSFORM)
        cipher.init(Cipher.ENCRYPT_MODE, secretKey())
        val iv = cipher.iv
        val body = cipher.doFinal(plain.toByteArray(Charsets.UTF_8))
        val payload = ByteArray(1 + iv.size + body.size)
        payload[0] = iv.size.toByte()
        iv.copyInto(payload, 1)
        body.copyInto(payload, 1 + iv.size)
        return PREFIX + Base64.encodeToString(payload, Base64.NO_WRAP)
    }

    private fun decrypt(raw: String): String {
        val payload = Base64.decode(raw.removePrefix(PREFIX), Base64.NO_WRAP)
        val ivSize = payload[0].toInt() and 0xff
        val iv = payload.copyOfRange(1, 1 + ivSize)
        val body = payload.copyOfRange(1 + ivSize, payload.size)
        val cipher = Cipher.getInstance(TRANSFORM)
        cipher.init(Cipher.DECRYPT_MODE, secretKey(), GCMParameterSpec(128, iv))
        return String(cipher.doFinal(body), Charsets.UTF_8)
    }

    private fun secretKey(): SecretKey {
        val keyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (keyStore.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return generator.generateKey()
    }

    private companion object {
        const val PREFIX = "enc1:"
        const val KEYSTORE = "AndroidKeyStore"
        const val KEY_ALIAS = "italiano_vivo_ai_settings_v1"
        const val TRANSFORM = "AES/GCM/NoPadding"
    }
}
