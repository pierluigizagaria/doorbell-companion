package nl.niek.doorbellcompanion

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Receives Home Assistant's OAuth redirect (`doorbell-companion://auth-callback`) from the
 * system browser and hands it to [MainActivity], which closes the browser tab above it.
 *
 * Another app could claim the same scheme, but the code it might receive is useless without the
 * PKCE verifier and state that only [MainActivity] holds (RFC 8252, section 8.1).
 */
class OAuthRedirectActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent?.data?.let { uri ->
            startActivity(
                Intent(this, MainActivity::class.java).setData(uri).addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP,
                ),
            )
        }
        finish()
    }
}
