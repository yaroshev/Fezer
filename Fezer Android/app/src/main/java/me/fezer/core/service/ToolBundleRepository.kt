package me.fezer.core.service

import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import me.fezer.AppSecrets
import me.fezer.auth.SecureSessionStore
import me.fezer.core.model.Tool
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.IOException

@Serializable
data class ToolBundleResponse(
    val id: String,
    val name: String,
    @SerialName("qr_code") val qrCode: String? = null,
)

/**
 * Fetches tool bundles and bundle tools from Supabase api schema.
 */
class ToolBundleRepository(
    private val sessionStore: SecureSessionStore,
) {
    private val json = Json { ignoreUnknownKeys = true; explicitNulls = false }
    private val http = OkHttpClient.Builder().build()
    private val baseUrl = "${AppSecrets.supabaseUrl.trimEnd('/')}/rest/v1"
    private val toolSelect = ToolRepository.SELECT_QUERY

    private fun authHeaders(token: String) = listOf(
        "apikey" to AppSecrets.supabaseAnonKey,
        "Authorization" to "Bearer $token",
        "Accept" to "application/json",
        "Accept-Profile" to "api",
        "Content-Profile" to "api",
    )

    suspend fun fetchByQRCode(qrCode: String): Result<ToolBundleResponse?> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val url = "$baseUrl/tool_bundles?select=id,name,qr_code&qr_code=eq.${Uri.encode(qrCode)}&limit=1"
        val request = Request.Builder().url(url).get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: $body")
                val list = json.decodeFromString<List<ToolBundleResponse>>(body)
                list.firstOrNull()
            }
        }
    }

    suspend fun fetchToolsInBundle(bundleId: String): Result<List<Tool>> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val url = "$baseUrl/tools?select=${Uri.encode(toolSelect)}&bundle_id=eq.$bundleId&order=name.asc"
        val request = Request.Builder().url(url).get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: $body")
                json.decodeFromString<List<Tool>>(body)
            }
        }
    }
}
