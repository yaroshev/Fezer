package me.fezer.auth

import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException

class SupabaseService(
    private val supabaseUrl: String,
    private val anonKey: String,
    private val sessionStore: SecureSessionStore,
) {
    private val json = Json {
        ignoreUnknownKeys = true
        explicitNulls = false
    }

    private val http = OkHttpClient.Builder().build()

    private val mediaJson = "application/json; charset=utf-8".toMediaType()

    private fun requireConfigured() {
        if (supabaseUrl.isBlank() || anonKey.isBlank()) {
            throw AuthError.Network(
                "Supabase is not configured. Set SUPABASE_URL and SUPABASE_ANON_KEY in local.properties.",
            )
        }
    }

    suspend fun signIn(email: String, password: String): User {
        requireConfigured()
        val session = signInWithPassword(email, password)
        val userId = session.user?.id ?: throw AuthError.InvalidSession

        return try {
            fetchUserById(userId, session.accessToken)
        } catch (e: Exception) {
            // iOS parity: if api.users row is missing, run ensure_user_self then retry once.
            ensureUserRowExists(session.accessToken)
            fetchUserById(userId, session.accessToken)
        }
    }

    suspend fun signUp(email: String, password: String): SupabaseSession? {
        requireConfigured()

        val url = "${supabaseUrl.trimEnd('/')}/auth/v1/signup"
        val body = """{"email":${jsonString(email)},"password":${jsonString(password)}}"""
        val request = Request.Builder()
            .url(url)
            .post(body.toRequestBody(mediaJson))
            .addHeader("apikey", anonKey)
            .addHeader("Content-Type", "application/json")
            .build()

        val responseBody = executeOrThrow(request)
        val session = runCatching { json.decodeFromString(SupabaseSession.serializer(), responseBody) }.getOrNull()

        // Supabase may return an object without session depending on email confirmation settings.
        if (session?.accessToken?.isNotBlank() == true && session.refreshToken.isNotBlank()) {
            persistSession(session)
        }

        return session
    }

    suspend fun signOut() {
        // Best-effort logout. Clearing local tokens is what matters for client security.
        sessionStore.clear()
    }

    suspend fun getCurrentStoredSession(): SecureSessionStore.StoredSession? = withContext(Dispatchers.IO) {
        sessionStore.load()
    }

    suspend fun getValidSessionOrNull(): SecureSessionStore.StoredSession? {
        requireConfigured()
        val stored = getCurrentStoredSession() ?: return null
        val now = System.currentTimeMillis() / 1000L
        if (stored.expiresAtEpochSeconds > now + 30) return stored

        // Refresh the session if expired / near expiry.
        val refreshed = refreshSession(stored.refreshToken) ?: return null
        persistSession(refreshed)
        return sessionStore.load()
    }

    suspend fun fetchUserById(userId: String, accessToken: String): User {
        requireConfigured()
        val url =
            "${supabaseUrl.trimEnd('/')}/rest/v1/users?id=eq.${Uri.encode(userId)}&select=" +
                Uri.encode("id,email,first_name,last_name,role,phone_number,avatar_url,date_of_birth,bio,department,position,company_name,start_date")
        val request = Request.Builder()
            .url(url)
            .get()
            .addHeader("apikey", anonKey)
            .addHeader("Authorization", "Bearer $accessToken")
            .addHeader("Accept", "application/json")
            .build()

        val body = executeOrThrow(request)
        val list = try {
            json.decodeFromString(kotlinx.serialization.builtins.ListSerializer(User.serializer()), body)
        } catch (e: SerializationException) {
            throw AuthError.UserNotFound
        }
        return list.firstOrNull() ?: throw AuthError.UserNotFound
    }

    suspend fun ensureUserRowExists(accessToken: String) {
        requireConfigured()
        val url = "${supabaseUrl.trimEnd('/')}/rest/v1/rpc/ensure_user_self"
        val request = Request.Builder()
            .url(url)
            .post("{}".toRequestBody(mediaJson))
            .addHeader("apikey", anonKey)
            .addHeader("Authorization", "Bearer $accessToken")
            .addHeader("Content-Type", "application/json")
            .build()

        executeOrThrow(request)
    }

    suspend fun sendPasswordReset(email: String) {
        requireConfigured()
        val url = "${supabaseUrl.trimEnd('/')}/auth/v1/recover"
        val body = """{"email":${jsonString(email)}}"""
        val request = Request.Builder()
            .url(url)
            .post(body.toRequestBody(mediaJson))
            .addHeader("apikey", anonKey)
            .addHeader("Content-Type", "application/json")
            .build()

        executeOrThrow(request)
    }

    /**
     * Builds a Supabase OAuth URL using PKCE flow (recommended for native apps).
     * The callback will contain `?code=...&state=...` (query params).
     * Do NOT pass custom state: Supabase manages it internally; passing our own causes
     * "OAuth state parameter is invalid" (see supabase/auth#1548).
     */
    fun buildOAuthAuthorizeUri(
        provider: String,
        redirectUri: String,
        codeChallenge: String,
    ): Uri {
        requireConfigured()
        val base = "${supabaseUrl.trimEnd('/')}/auth/v1/authorize"
        val builder = Uri.parse(base).buildUpon()
            .appendQueryParameter("provider", provider)
            .appendQueryParameter("redirect_to", redirectUri)
            .appendQueryParameter("flow_type", "pkce")
            .appendQueryParameter("code_challenge", codeChallenge)
            .appendQueryParameter("code_challenge_method", "s256")
        // iOS parity: force Google account picker so user always chooses which account to use
        if (provider == "google") {
            builder.appendQueryParameter("prompt", "select_account")
        }
        return builder.build()
    }

    /**
     * Exchange PKCE auth code for a Supabase session.
     *
     * Endpoint: POST /auth/v1/token?grant_type=pkce
     * Body: { "auth_code": "...", "code_verifier": "..." }
     *
     * Some gateways accept "code" instead of "auth_code" — we retry once with that key.
     */
    suspend fun exchangeCodeForSession(authCode: String, codeVerifier: String): SupabaseSession {
        requireConfigured()
        val url = "${supabaseUrl.trimEnd('/')}/auth/v1/token?grant_type=pkce"

        suspend fun attempt(codeField: String): SupabaseSession {
            val body =
                """{${jsonString(codeField)}:${jsonString(authCode)},"code_verifier":${jsonString(codeVerifier)}}"""
            val request = Request.Builder()
                .url(url)
                .post(body.toRequestBody(mediaJson))
                .addHeader("apikey", anonKey)
                .addHeader("Content-Type", "application/json")
                .build()
            val responseBody = executeOrThrow(request)
            return json.decodeFromString(SupabaseSession.serializer(), responseBody)
        }

        val session = runCatching { attempt("auth_code") }.getOrElse { attempt("code") }
        persistSession(session)
        return session
    }

    /**
     * Legacy implicit-flow support. Prefer PKCE ([exchangeCodeForSession]).
     *
     * Extracts tokens from the OAuth callback URL fragment and persists them.
     * Returns the user id from the auth payload if present.
     */
    fun persistSessionFromOAuthCallback(uri: Uri): String? {
        val fragment = uri.fragment ?: return null
        val pairs = fragment.split("&")
            .mapNotNull {
                val idx = it.indexOf("=")
                if (idx <= 0) return@mapNotNull null
                Uri.decode(it.substring(0, idx)) to Uri.decode(it.substring(idx + 1))
            }
            .toMap()

        val access = pairs["access_token"] ?: return null
        val refresh = pairs["refresh_token"] ?: return null
        val expiresIn = pairs["expires_in"]?.toLongOrNull() ?: 0L

        val userId = pairs["user_id"]

        // We don't get the full user object in implicit callback; persist minimal session and let
        // AuthManager restore user data via PostgREST.
        val now = System.currentTimeMillis() / 1000L
        sessionStore.save(
            SecureSessionStore.StoredSession(
                accessToken = access,
                refreshToken = refresh,
                expiresAtEpochSeconds = now + expiresIn,
                userId = userId ?: "",
            ),
        )

        return userId
    }

    suspend fun fetchAuthUserId(accessToken: String): String {
        return fetchAuthUserWithMetadata(accessToken).id
    }

    suspend fun fetchAuthUserWithMetadata(accessToken: String): AuthUser {
        requireConfigured()
        val url = "${supabaseUrl.trimEnd('/')}/auth/v1/user"
        val request = Request.Builder()
            .url(url)
            .get()
            .addHeader("apikey", anonKey)
            .addHeader("Authorization", "Bearer $accessToken")
            .addHeader("Accept", "application/json")
            .build()

        val body = executeOrThrow(request)
        return try {
            json.decodeFromString(AuthUser.serializer(), body)
        } catch (e: Exception) {
            throw AuthError.InvalidSession
        }
    }

    suspend fun updateBasicProfile(
        accessToken: String,
        userId: String,
        firstName: String?,
        lastName: String?,
        phoneNumber: String?,
        avatarUrl: String? = null,
    ) {
        requireConfigured()
        val url = "${supabaseUrl.trimEnd('/')}/rest/v1/users?id=eq.${Uri.encode(userId)}"

        val patch = buildString {
            append("{")
            var first = true
            fun add(key: String, value: String?) {
                if (value == null) return
                if (!first) append(",") else first = false
                append(jsonString(key))
                append(":")
                append(jsonString(value))
            }
            add("first_name", firstName)
            add("last_name", lastName)
            add("phone_number", phoneNumber)
            add("avatar_url", avatarUrl)
            append("}")
        }

        val request = Request.Builder()
            .url(url)
            .patch(patch.toRequestBody(mediaJson))
            .addHeader("apikey", anonKey)
            .addHeader("Authorization", "Bearer $accessToken")
            .addHeader("Content-Type", "application/json")
            .addHeader("Prefer", "return=representation")
            .build()

        executeOrThrow(request)
    }

    /**
     * Syncs OAuth provider metadata (Google: name, avatar) into api.users.
     * Called after ensureUserRowExists for OAuth sign-ins.
     */
    suspend fun updateProfileFromOAuthMetadata(accessToken: String, userId: String, authUser: AuthUser) {
        val meta = authUser.userMetadata ?: return
        val firstName = meta.givenName ?: meta.fullName?.split(" ")?.firstOrNull()?.takeIf { it.isNotBlank() }
        val lastName = meta.familyName ?: meta.fullName?.split(" ")?.drop(1)?.joinToString(" ")?.takeIf { it.isNotBlank() }
        val avatarUrl = meta.avatarUrl ?: meta.picture
        if (firstName != null || lastName != null || avatarUrl != null) {
            runCatching {
                updateBasicProfile(
                    accessToken = accessToken,
                    userId = userId,
                    firstName = firstName,
                    lastName = lastName,
                    phoneNumber = null,
                    avatarUrl = avatarUrl,
                )
            }
        }
    }

    // ---- Internal helpers ----

    private suspend fun signInWithPassword(email: String, password: String): SupabaseSession {
        val url = "${supabaseUrl.trimEnd('/')}/auth/v1/token?grant_type=password"
        val body = """{"email":${jsonString(email)},"password":${jsonString(password)}}"""
        val request = Request.Builder()
            .url(url)
            .post(body.toRequestBody(mediaJson))
            .addHeader("apikey", anonKey)
            .addHeader("Content-Type", "application/json")
            .build()

        val responseBody = executeOrThrow(request)
        val session = try {
            json.decodeFromString(SupabaseSession.serializer(), responseBody)
        } catch (e: Exception) {
            throw AuthError.InvalidCredentials
        }

        persistSession(session)
        return session
    }

    private suspend fun refreshSession(refreshToken: String): SupabaseSession? {
        val url = "${supabaseUrl.trimEnd('/')}/auth/v1/token?grant_type=refresh_token"
        val body = """{"refresh_token":${jsonString(refreshToken)}}"""
        val request = Request.Builder()
            .url(url)
            .post(body.toRequestBody(mediaJson))
            .addHeader("apikey", anonKey)
            .addHeader("Content-Type", "application/json")
            .build()

        val responseBody = executeOrThrow(request)
        return runCatching { json.decodeFromString(SupabaseSession.serializer(), responseBody) }.getOrNull()
    }

    private fun persistSession(session: SupabaseSession) {
        val now = System.currentTimeMillis() / 1000L
        val userId = session.user?.id ?: ""
        sessionStore.save(
            SecureSessionStore.StoredSession(
                accessToken = session.accessToken,
                refreshToken = session.refreshToken,
                expiresAtEpochSeconds = session.expiresAtEpochSeconds(now),
                userId = userId,
            ),
        )
    }

    private suspend fun executeOrThrow(request: Request): String = withContext(Dispatchers.IO) {
        try {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) {
                    throw AuthError.Network("HTTP ${resp.code}: ${body.take(500)}")
                }
                body
            }
        } catch (e: AuthError) {
            throw e
        } catch (e: IOException) {
            throw AuthError.Network(e.message)
        }
    }

    private fun jsonString(value: String): String = buildString {
        append('"')
        value.forEach { ch ->
            when (ch) {
                '\\' -> append("\\\\")
                '"' -> append("\\\"")
                '\n' -> append("\\n")
                '\r' -> append("\\r")
                '\t' -> append("\\t")
                else -> append(ch)
            }
        }
        append('"')
    }
}

