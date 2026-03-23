package me.fezer.auth

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class SupabaseSession(
    @SerialName("access_token") val accessToken: String,
    @SerialName("refresh_token") val refreshToken: String,
    @SerialName("expires_in") val expiresIn: Long,
    @SerialName("token_type") val tokenType: String? = null,
    val user: AuthUser? = null,
) {
    /**
     * Absolute expiry timestamp in epoch seconds, computed at receipt time.
     */
    fun expiresAtEpochSeconds(nowEpochSeconds: Long): Long = nowEpochSeconds + expiresIn
}

@Serializable
data class AuthUser(
    val id: String,
    val email: String? = null,
    @SerialName("user_metadata") val userMetadata: UserMetadata? = null,
)

@Serializable
data class UserMetadata(
    @SerialName("full_name") val fullName: String? = null,
    val name: String? = null,
    @SerialName("given_name") val givenName: String? = null,
    @SerialName("family_name") val familyName: String? = null,
    @SerialName("avatar_url") val avatarUrl: String? = null,
    val picture: String? = null,
)

