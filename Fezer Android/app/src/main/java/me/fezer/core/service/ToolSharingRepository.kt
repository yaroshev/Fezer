package me.fezer.core.service

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import me.fezer.AppSecrets
import me.fezer.auth.SecureSessionStore
import me.fezer.core.model.ResolvedScannedTool
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException

/**
 * RPC calls for tool sharing. resolve_scanned_tool bypasses RLS to show
 * public metadata for tools the user can't normally see.
 */
class ToolSharingRepository(
    private val sessionStore: SecureSessionStore,
) {
    private val json = Json { ignoreUnknownKeys = true; explicitNulls = false }
    private val http = OkHttpClient.Builder().build()
    private val baseUrl = "${AppSecrets.supabaseUrl.trimEnd('/')}/rest/v1/rpc/resolve_scanned_tool"
    private val jsonMedia = "application/json".toMediaType()

    suspend fun resolveScannedTool(qrCode: String): Result<ResolvedScannedTool> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val body = buildJsonObject { put("p_qr_code", qrCode) }.toString()
        val request = Request.Builder()
            .url(baseUrl)
            .post(body.toRequestBody(jsonMedia))
            .addHeader("apikey", AppSecrets.supabaseAnonKey)
            .addHeader("Authorization", "Bearer ${session.accessToken}")
            .addHeader("Accept", "application/json")
            .addHeader("Content-Type", "application/json")
            .addHeader("Accept-Profile", "api")
            .addHeader("Content-Profile", "api")
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val bodyStr = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: $bodyStr")
                json.decodeFromString<ResolvedScannedTool>(bodyStr)
            }
        }
    }
}
