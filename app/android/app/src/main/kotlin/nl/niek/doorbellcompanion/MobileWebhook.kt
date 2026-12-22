package nl.niek.doorbellcompanion

import com.iwebpp.crypto.TweetNaclFast
import org.json.JSONObject
import java.security.SecureRandom
import java.util.Base64

/**
 * Encrypts Mobile App webhook messages the way Home Assistant expects once a registration
 * supports encryption: a NaCl secretbox keyed with the registration's `secret`, sent as a
 * 24-byte nonce followed by the box, in Base64.
 */
internal class MobileWebhook(secret: String) {
    private val random = SecureRandom()
    private val box: TweetNaclFast.SecretBox

    init {
        require(secret.matches(Regex("[a-fA-F0-9]{64}"))) { "Unexpected Mobile App key" }
        box = TweetNaclFast.SecretBox(ByteArray(32) { secret.substring(it * 2, it * 2 + 2).toInt(16).toByte() })
    }

    fun encode(type: String, data: JSONObject): JSONObject {
        val nonce = ByteArray(24).also(random::nextBytes)
        val encrypted = box.box(data.toString().toByteArray(), nonce)
        return JSONObject().put("type", type).put("encrypted", true)
            .put("encrypted_data", Base64.getEncoder().encodeToString(nonce + encrypted))
    }

    fun decode(response: JSONObject): JSONObject {
        require(response.optBoolean("encrypted"))
        val bytes = Base64.getDecoder().decode(response.getString("encrypted_data"))
        require(bytes.size >= 40)
        val plain = checkNotNull(box.open(bytes.copyOfRange(24, bytes.size), bytes.copyOfRange(0, 24)))
        return JSONObject(String(plain, Charsets.UTF_8))
    }
}
