package me.fezer.core.service

import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import me.fezer.AppSecrets
import me.fezer.auth.SecureSessionStore
import me.fezer.core.model.Credential
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.IOException

/**
 * Fetches user credentials (documents) from Supabase user_credentials table.
 * Downloads credential files from Supabase Storage for preview/thumbnails.
 */
class CredentialsRepository(
    private val sessionStore: SecureSessionStore,
) {
    private val json = Json {
        ignoreUnknownKeys = true
        explicitNulls = false
    }

    private val http = OkHttpClient.Builder().build()

    private val baseUrl = "${AppSecrets.supabaseUrl.trimEnd('/')}/rest/v1"

    private val selectFields = Uri.encode(
        "id,user_id,title,description,file_path,file_name,file_type,file_size,issue_date,expiry_date,issuing_organization,created_at,updated_at",
    )

    suspend fun fetchUserCredentials(userId: String): Result<List<Credential>> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val url = "$baseUrl/user_credentials?user_id=eq.${Uri.encode(userId)}&select=$selectFields&order=created_at.desc"
        val request = Request.Builder()
            .url(url)
            .get()
            .addHeader("apikey", AppSecrets.supabaseAnonKey)
            .addHeader("Authorization", "Bearer ${session.accessToken}")
            .addHeader("Accept", "application/json")
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${body.take(300)}")
                json.decodeFromString<List<Credential>>(body)
            }
        }
    }

    /**
     * Downloads credential file from Supabase Storage.
     * Uses authenticated request for private bucket.
     */
    suspend fun downloadCredentialFile(filePath: String): Result<ByteArray> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val encodedPath = Uri.encode(filePath, "/")
        val url = "${AppSecrets.supabaseUrl.trimEnd('/')}/storage/v1/object/credentials/$encodedPath"
        val request = Request.Builder()
            .url(url)
            .get()
            .addHeader("apikey", AppSecrets.supabaseAnonKey)
            .addHeader("Authorization", "Bearer ${session.accessToken}")
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.bytes() ?: throw IOException("Empty response")
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${String(body).take(300)}")
                body
            }
        }
    }
}
