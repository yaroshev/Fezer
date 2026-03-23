package me.fezer.auth

import android.util.Base64
import java.security.MessageDigest
import java.security.SecureRandom

/**
 * Minimal PKCE utilities for native OAuth.
 *
 * - code_verifier: random URL-safe string (43-128 chars recommended)
 * - code_challenge: BASE64URL(SHA256(code_verifier)) (S256)
 */
object Pkce {
    private val random = SecureRandom()

    fun generateCodeVerifier(byteCount: Int = 32): String {
        val bytes = ByteArray(byteCount)
        random.nextBytes(bytes)
        return base64Url(bytes)
    }

    fun codeChallengeS256(codeVerifier: String): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val hash = digest.digest(codeVerifier.toByteArray(Charsets.US_ASCII))
        return base64Url(hash)
    }

    fun generateState(byteCount: Int = 16): String {
        val bytes = ByteArray(byteCount)
        random.nextBytes(bytes)
        return base64Url(bytes)
    }

    private fun base64Url(bytes: ByteArray): String =
        Base64.encodeToString(bytes, Base64.NO_WRAP)
            .replace("+", "-")
            .replace("/", "_")
            .replace("=", "")
}

