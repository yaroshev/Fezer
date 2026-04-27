package me.fezer.core.service

import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import me.fezer.AppSecrets
import me.fezer.auth.SecureSessionStore
import me.fezer.core.model.Tool
import me.fezer.core.model.ToolArchiveReason
import me.fezer.core.model.ToolLog
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException
import java.util.UUID

/**
 * Fetches tools from Supabase api.tools.
 * Uses session from SecureSessionStore for auth.
 */
class ToolRepository(
    private val sessionStore: SecureSessionStore,
) {
    private val json = Json {
        ignoreUnknownKeys = true
        explicitNulls = false
    }

    private val http = OkHttpClient.Builder().build()

    private val baseUrl = "${AppSecrets.supabaseUrl.trimEnd('/')}/rest/v1"
    private val jsonMedia = "application/json".toMediaType()

    private fun authHeaders(token: String) = listOf(
        "apikey" to AppSecrets.supabaseAnonKey,
        "Authorization" to "Bearer $token",
        "Accept" to "application/json",
        "Content-Type" to "application/json",
        "Accept-Profile" to "api",
        "Content-Profile" to "api",
    )

    suspend fun fetchTools(limit: Int = 50, offset: Int = 0, archivedOnly: Boolean = false): Result<List<Tool>> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val isArchived = if (archivedOnly) "true" else "false"
        val url = "$baseUrl/tools?select=${Uri.encode(SELECT_QUERY)}&is_archived=eq.$isArchived&order=created_at.desc&offset=$offset&limit=$limit"
        val request = Request.Builder()
            .url(url)
            .get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${body.take(300)}")
                json.decodeFromString<List<Tool>>(body)
            }
        }
    }

    suspend fun fetchByQRCode(qrCode: String): Result<Tool?> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val url = "$baseUrl/tools?select=${Uri.encode(SELECT_QUERY)}&qr_code=eq.${Uri.encode(qrCode)}&limit=1"
        val request = Request.Builder()
            .url(url)
            .get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${body.take(300)}")
                val list = json.decodeFromString<List<Tool>>(body)
                list.firstOrNull()
            }
        }
    }

    suspend fun fetchById(toolId: String): Result<Tool?> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val url = "$baseUrl/tools?id=eq.$toolId&select=${Uri.encode(SELECT_QUERY)}&limit=1"
        val request = Request.Builder()
            .url(url)
            .get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${body.take(300)}")
                val list = json.decodeFromString<List<Tool>>(body)
                list.firstOrNull()
            }
        }
    }

    suspend fun batchCheckOut(toolIds: List<String>, toUserId: String, notes: String): Result<String> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val token = session.accessToken

        for (toolId in toolIds) {
            val body = buildJsonObject {
                put("status", "checked-out")
                put("assigned_to", toUserId)
            }.toString()
            val request = Request.Builder()
                .url("$baseUrl/tools?id=eq.$toolId&status=eq.available")
                .patch(body.toRequestBody(jsonMedia))
                .apply { authHeaders(token).forEach { addHeader(it.first, it.second) } }
                .build()
            http.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    val err = resp.body?.string().orEmpty()
                    return@withContext Result.failure(IOException("Checkout failed: ${resp.code} $err"))
                }
            }
        }

        // Log each checkout
        for (toolId in toolIds) {
            val logBody = buildJsonObject {
                put("tool_id", toolId)
                put("user_id", toUserId)
                put("action", "check_out")
                put("notes", notes)
            }.toString()
            val request = Request.Builder()
                .url("$baseUrl/tool_logs")
                .post(logBody.toRequestBody(jsonMedia))
                .apply { authHeaders(token).forEach { addHeader(it.first, it.second) } }
                .build()
            http.newCall(request).execute().use { } // best-effort log
        }

        Result.success("Checked out ${toolIds.size} tools.")
    }

    suspend fun batchCheckIn(toolIds: List<String>, byUserId: String, notes: String): Result<String> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val token = session.accessToken

        for (toolId in toolIds) {
            val body = """{"status":"available","assigned_to":null}"""
            val request = Request.Builder()
                .url("$baseUrl/tools?id=eq.$toolId")
                .patch(body.toRequestBody(jsonMedia))
                .apply { authHeaders(token).forEach { addHeader(it.first, it.second) } }
                .build()
            http.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    val err = resp.body?.string().orEmpty()
                    return@withContext Result.failure(IOException("Check-in failed: ${resp.code} $err"))
                }
            }
        }

        for (toolId in toolIds) {
            val logBody = buildJsonObject {
                put("tool_id", toolId)
                put("user_id", byUserId)
                put("action", "check_in")
                put("notes", notes)
            }.toString()
            val request = Request.Builder()
                .url("$baseUrl/tool_logs")
                .post(logBody.toRequestBody(jsonMedia))
                .apply { authHeaders(token).forEach { addHeader(it.first, it.second) } }
                .build()
            http.newCall(request).execute().use { }
        }

        Result.success("Returned ${toolIds.size} tools.")
    }

    suspend fun duplicate(source: Tool): Result<Tool> = withContext(Dispatchers.IO) {
        val copy = source.copy(
            id = UUID.randomUUID().toString(),
            qrCode = null,
            status = "available",
            assignedTo = null,
            projectId = null,
            archivedAt = null,
            archiveReason = null,
        )
        create(copy)
    }

    suspend fun create(tool: Tool): Result<Tool> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val body = buildJsonObject {
            put("id", tool.id.ifEmpty { UUID.randomUUID().toString() })
            put("name", tool.name)
            tool.qrCode?.let { put("qr_code", it) }
            put("status", tool.status ?: "available")
            tool.assignedTo?.let { put("assigned_to", it) }
            tool.categoryId?.let { put("category_id", it) }
            tool.tagNames?.takeIf { it.isNotEmpty() }?.let { put("tag_names", JsonArray(it.map { JsonPrimitive(it) })) }
            tool.purchasePrice?.let { put("purchase_price", it) }
            tool.serialNumber?.let { put("serial_number", it) }
            tool.projectId?.let { put("project_id", it) }
            tool.imageUrl?.let { put("image_url", it) }
            tool.bundleId?.let { put("bundle_id", it) }
            tool.companyId?.let { put("company_id", it) }
            tool.createdBy?.let { put("created_by", it) }
        }.toString()
        val headers = authHeaders(session.accessToken).toMutableList()
        headers.add("Prefer" to "return=representation")
        val request = Request.Builder()
            .url("$baseUrl/tools")
            .post(body.toRequestBody(jsonMedia))
            .apply { headers.forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val bodyStr = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: $bodyStr")
                val list = json.decodeFromString<List<Tool>>(bodyStr)
                list.firstOrNull() ?: throw IOException("No tool returned")
            }
        }
    }

    suspend fun update(tool: Tool): Result<Tool> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val body = buildJsonObject {
            put("name", tool.name)
            tool.qrCode?.let { put("qr_code", it) }
            put("status", tool.status ?: "available")
            tool.assignedTo?.let { put("assigned_to", it) } ?: put("assigned_to", JsonNull)
            tool.categoryId?.let { put("category_id", it) } ?: put("category_id", JsonNull)
            tool.tagNames?.takeIf { it.isNotEmpty() }?.let { put("tag_names", JsonArray(it.map { JsonPrimitive(it) })) } ?: put("tag_names", JsonNull)
            tool.purchasePrice?.let { put("purchase_price", it) } ?: put("purchase_price", JsonNull)
            tool.serialNumber?.let { put("serial_number", it) } ?: put("serial_number", JsonNull)
            tool.projectId?.let { put("project_id", it) } ?: put("project_id", JsonNull)
            tool.imageUrl?.let { put("image_url", it) }
            tool.bundleId?.let { put("bundle_id", it) } ?: put("bundle_id", JsonNull)
            tool.companyId?.let { put("company_id", it) } ?: put("company_id", JsonNull)
        }.toString()
        val headers = authHeaders(session.accessToken).toMutableList()
        headers.add("Prefer" to "return=representation")
        val request = Request.Builder()
            .url("$baseUrl/tools?id=eq.${tool.id}")
            .patch(body.toRequestBody(jsonMedia))
            .apply { headers.forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val bodyStr = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: $bodyStr")
                val list = json.decodeFromString<List<Tool>>(bodyStr)
                list.firstOrNull() ?: fetchById(tool.id).getOrNull() ?: tool
            }
        }
    }

    suspend fun delete(toolId: String): Result<Unit> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val token = session.accessToken

        // Delete tool_logs first (FK constraint)
        val deleteLogsReq = Request.Builder()
            .url("$baseUrl/tool_logs?tool_id=eq.$toolId")
            .delete()
            .apply { authHeaders(token).forEach { addHeader(it.first, it.second) } }
            .build()
        http.newCall(deleteLogsReq).execute().use { }

        val deleteToolReq = Request.Builder()
            .url("$baseUrl/tools?id=eq.$toolId")
            .delete()
            .apply { authHeaders(token).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(deleteToolReq).execute().use { resp ->
                if (!resp.isSuccessful) {
                    val err = resp.body?.string().orEmpty()
                    throw IOException("Delete failed: ${resp.code} $err")
                }
            }
        }
    }

    suspend fun updateStatus(toolId: String, status: String): Result<Tool?> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val body = buildJsonObject {
            put("status", status)
            if (status == "available") put("assigned_to", JsonNull)
        }.toString()
        val request = Request.Builder()
            .url("$baseUrl/tools?id=eq.$toolId")
            .patch(body.toRequestBody(jsonMedia))
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val bodyStr = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: $bodyStr")
                val list = json.decodeFromString<List<Tool>>(bodyStr)
                list.firstOrNull()
            }
        }
    }

    suspend fun archive(toolId: String, reason: ToolArchiveReason, userId: String): Result<Unit> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val now = java.time.Instant.now().toString()
        val body = buildJsonObject {
            put("archived_at", now)
            put("archived_reason", reason.raw)
        }.toString()
        val request = Request.Builder()
            .url("$baseUrl/tools?id=eq.$toolId")
            .patch(body.toRequestBody(jsonMedia))
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    val err = resp.body?.string().orEmpty()
                    throw IOException("Archive failed: ${resp.code} $err")
                }
            }
        }.onSuccess {
            val logBody = buildJsonObject {
                put("tool_id", toolId)
                put("user_id", userId)
                put("action", "lost")
                put("notes", "Archived: ${reason.displayName}")
            }.toString()
            val logReq = Request.Builder()
                .url("$baseUrl/tool_logs")
                .post(logBody.toRequestBody(jsonMedia))
                .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
                .build()
            http.newCall(logReq).execute().use { }
        }
    }

    suspend fun unarchive(toolId: String, userId: String): Result<Tool?> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val body = buildJsonObject {
            put("archived_at", JsonNull)
            put("archived_reason", JsonNull)
        }.toString()
        val request = Request.Builder()
            .url("$baseUrl/tools?id=eq.$toolId")
            .patch(body.toRequestBody(jsonMedia))
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    val err = resp.body?.string().orEmpty()
                    throw IOException("Unarchive failed: ${resp.code} $err")
                }
            }
            val logBody = buildJsonObject {
                put("tool_id", toolId)
                put("user_id", userId)
                put("action", "found")
                put("notes", "Restored from archive")
            }.toString()
            val logReq = Request.Builder()
                .url("$baseUrl/tool_logs")
                .post(logBody.toRequestBody(jsonMedia))
                .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
                .build()
            http.newCall(logReq).execute().use { }
            fetchById(toolId).getOrNull()
        }
    }

    suspend fun addBatch(tools: List<Tool>, createdBy: String?): Result<List<Tool>> = withContext(Dispatchers.IO) {
        if (tools.isEmpty()) return@withContext Result.success(emptyList())
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val body = buildJsonArray {
            tools.forEach { tool ->
                add(buildJsonObject {
                    put("id", tool.id.ifEmpty { UUID.randomUUID().toString() })
                    put("name", tool.name)
                    tool.qrCode?.let { put("qr_code", it) }
                    put("status", tool.status ?: "available")
                    tool.assignedTo?.let { put("assigned_to", it) }
                    tool.categoryId?.let { put("category_id", it) }
                    tool.tagNames?.takeIf { it.isNotEmpty() }?.let { put("tag_names", JsonArray(it.map { JsonPrimitive(it) })) }
                    tool.purchasePrice?.let { put("purchase_price", it) }
                    tool.serialNumber?.let { put("serial_number", it) }
                    tool.projectId?.let { put("project_id", it) }
                    tool.imageUrl?.let { put("image_url", it) }
                    tool.bundleId?.let { put("bundle_id", it) }
                    tool.companyId?.let { put("company_id", it) }
                    createdBy?.let { put("created_by", it) }
                })
            }
        }.toString()
        val headers = authHeaders(session.accessToken).toMutableList()
        headers.add("Prefer" to "return=representation")
        val request = Request.Builder()
            .url("$baseUrl/tools")
            .post(body.toRequestBody(jsonMedia))
            .apply { headers.forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val bodyStr = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: $bodyStr")
                val list = json.decodeFromString<List<Tool>>(bodyStr)
                list.forEach { tool ->
                    val logBody = buildJsonObject {
                        put("tool_id", tool.id)
                        put("user_id", createdBy ?: "")
                        put("action", "created")
                        put("notes", "Added to inventory (batch)")
                    }.toString()
                    val logReq = Request.Builder()
                        .url("$baseUrl/tool_logs")
                        .post(logBody.toRequestBody(jsonMedia))
                        .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
                        .build()
                    http.newCall(logReq).execute().use { }
                }
                list
            }
        }
    }

    suspend fun fetchToolLogs(toolId: String, limit: Int = 100): Result<List<ToolLog>> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val select = "id,tool_id,user_id,action,notes,location,timestamp,project_id,projects:project_id(name)"
        val url = "$baseUrl/tool_logs?select=${Uri.encode(select)}&tool_id=eq.$toolId&order=timestamp.desc&limit=$limit"
        val request = Request.Builder()
            .url(url)
            .get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${body.take(300)}")
                json.decodeFromString<List<ToolLog>>(body)
            }
        }
    }

    companion object {
        const val SELECT_QUERY =
            "id,name,qr_code,status,assigned_to,category_id,tag_names,purchase_price,serial_number,project_id,created_at,image_url,bundle_id,company_id,created_by,archived_at,archived_reason,projects:project_id(name,location),tool_categories:category_id(name),tool_bundles:bundle_id(name),companies:company_id(name)"
    }
}
