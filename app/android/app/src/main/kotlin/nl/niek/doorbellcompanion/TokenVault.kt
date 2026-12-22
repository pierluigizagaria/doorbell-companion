package nl.niek.doorbellcompanion

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyStore
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Seals Home Assistant session tokens and the Mobile App webhook key with an AES-GCM key that
 * never leaves the Android Keystore, so a copy of the app's preferences alone does not reveal them.
 *
 * Sealed values start with [PREFIX]. Values stored before this existed are plain text: [read]
 * returns them as they are and [HomeAssistantAuth] seals them again, so upgrading keeps the user
 * signed in.
 */
internal object TokenVault {
    private const val ALIAS = "doorbell_companion.ha_session"
    private const val AES = "AES/GCM/NoPadding"
    private const val PREFIX = "v1:"

    @Synchronized private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build(),
        )
        return generator.generateKey()
    }

    fun isSealed(value: String): Boolean = value.startsWith(PREFIX)

    fun seal(value: String): String {
        val cipher = Cipher.getInstance(AES)
        cipher.init(Cipher.ENCRYPT_MODE, key())
        return PREFIX + Base64.getEncoder().encodeToString(cipher.iv + cipher.doFinal(value.toByteArray()))
    }

    fun read(value: String): String {
        if (!isSealed(value)) return value
        val bytes = Base64.getDecoder().decode(value.removePrefix(PREFIX))
        val cipher = Cipher.getInstance(AES)
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, 12))
        return String(cipher.doFinal(bytes, 12, bytes.size - 12), Charsets.UTF_8)
    }
}
