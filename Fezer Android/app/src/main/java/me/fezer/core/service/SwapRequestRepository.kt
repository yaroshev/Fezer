package me.fezer.core.service

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import me.fezer.AppSecrets
import me.fezer.auth.SecureSessionStore
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException

/**
 * Creates swap requests for tools held by others.
 */
class SwapRequestRepository(
    private val sessionStore: SecureSessionStore,
) {
    private val http = OkHttpClient.Builder().build()
    private val baseUrl = "${AppSecrets.supabaseUrl.trimEnd('/')}/rest/v1/swap_requests"
    private val jsonMedia = "application/json".toMediaType()

    private fun authHeaders(token: String) = listOf(
        "apikey" to AppSecrets.supabaseAnonKey,
        "Authorization" to "Bearer $token",
        "Accept" to "application/json",
        "Content-Type" to "application/json",
        "Accept-Profile" to "api",
        "Content-Profile" to "api",
    )

    suspend fun createSwapRequest(
        requesterId: String,
        currentHolderId: String,
        toolIds: List<String>,
        message: String,
    ): Result<Unit> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val body = buildJsonObject {
            put("requester_id", requesterId)
            put("current_holder_id", currentHolderId)
            put("tool_ids", JsonArray(toolIds.map { JsonPrimitive(it) }))
            put("status", "pending")
            put("message", message)
        }.toString()

        val request = Request.Builder()
            .url(baseUrl)
            .post(body.toRequestBody(jsonMedia))
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    val err = resp.body?.string().orEmpty()
                    throw IOException("Swap request failed: ${resp.code} $err")
                }
            }
        }
    }
}
