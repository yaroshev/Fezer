package me.fezer.auth

import android.content.Context
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey

/**
 * Stores Supabase session tokens encrypted at rest.
 *
 * This is deliberately small/single-purpose: AuthManager owns the auth state machine and
 * SupabaseService owns network calls. This store just persists tokens between launches.
 */
class SecureSessionStore(context: Context) {
    private val prefs = EncryptedSharedPreferences.create(
        context,
        "fezer_secure_session",
        MasterKey.Builder(context).setKeyScheme(MasterKey.KeyScheme.AES256_GCM).build(),
        EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
        EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM,
    )

    fun save(session: StoredSession) {
        prefs.edit()
            .putString(KEY_ACCESS, session.accessToken)
            .putString(KEY_REFRESH, session.refreshToken)
            .putLong(KEY_EXPIRES_AT, session.expiresAtEpochSeconds)
            .putString(KEY_USER_ID, session.userId)
            .apply()
    }

    fun load(): StoredSession? {
        val access = prefs.getString(KEY_ACCESS, null) ?: return null
        val refresh = prefs.getString(KEY_REFRESH, null) ?: return null
        val expiresAt = prefs.getLong(KEY_EXPIRES_AT, 0L)
        val userId = prefs.getString(KEY_USER_ID, null) ?: return null
        return StoredSession(
            accessToken = access,
            refreshToken = refresh,
            expiresAtEpochSeconds = expiresAt,
            userId = userId,
        )
    }

    fun clear() {
        prefs.edit().clear().apply()
    }

    /**
     * Saves pending OAuth state. Uses commit() for synchronous persistence so the data
     * is on disk before the browser opens. Critical on Android: when Custom Tabs opens,
     * the app may be killed; apply() is async and can lose data before the redirect returns.
     */
    fun savePendingOAuth(
        provider: String,
        state: String,
        codeVerifier: String,
        createdAtEpochSeconds: Long,
    ) {
        prefs.edit()
            .putString(KEY_OAUTH_PROVIDER, provider)
            .putString(KEY_OAUTH_STATE, state)
            .putString(KEY_OAUTH_VERIFIER, codeVerifier)
            .putLong(KEY_OAUTH_CREATED_AT, createdAtEpochSeconds)
            .commit()
    }

    fun loadPendingOAuth(): PendingOAuth? {
        val provider = prefs.getString(KEY_OAUTH_PROVIDER, null) ?: return null
        val state = prefs.getString(KEY_OAUTH_STATE, null) ?: return null
        val verifier = prefs.getString(KEY_OAUTH_VERIFIER, null) ?: return null
        val createdAt = prefs.getLong(KEY_OAUTH_CREATED_AT, 0L)
        return PendingOAuth(
            provider = provider,
            state = state,
            codeVerifier = verifier,
            createdAtEpochSeconds = createdAt,
        )
    }

    fun clearPendingOAuth() {
        prefs.edit()
            .remove(KEY_OAUTH_PROVIDER)
            .remove(KEY_OAUTH_STATE)
            .remove(KEY_OAUTH_VERIFIER)
            .remove(KEY_OAUTH_CREATED_AT)
            .apply()
    }

    data class StoredSession(
        val accessToken: String,
        val refreshToken: String,
        val expiresAtEpochSeconds: Long,
        val userId: String,
    )

    data class PendingOAuth(
        val provider: String,
        val state: String,
        val codeVerifier: String,
        val createdAtEpochSeconds: Long,
    )

    private companion object {
        private const val KEY_ACCESS = "access_token"
        private const val KEY_REFRESH = "refresh_token"
        private const val KEY_EXPIRES_AT = "expires_at"
        private const val KEY_USER_ID = "user_id"

        private const val KEY_OAUTH_PROVIDER = "oauth_provider"
        private const val KEY_OAUTH_STATE = "oauth_state"
        private const val KEY_OAUTH_VERIFIER = "oauth_code_verifier"
        private const val KEY_OAUTH_CREATED_AT = "oauth_created_at"
    }
}

