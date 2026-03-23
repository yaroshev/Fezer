package me.fezer.core.service

import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import me.fezer.AppSecrets
import me.fezer.auth.SecureSessionStore
import me.fezer.core.model.Supply
import me.fezer.core.model.SupplyLog
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException
import java.util.UUID

class SupplyRepository(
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

    suspend fun fetchPage(limit: Int = PAGE_SIZE, offset: Int = 0): Result<List<Supply>> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val url = "$baseUrl/supplies?select=${Uri.encode(SELECT_QUERY)}&order=created_at.desc&offset=$offset&limit=$limit"
        val request = Request.Builder()
            .url(url)
            .get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${body.take(300)}")
                json.decodeFromString<List<Supply>>(body)
            }
        }
    }

    suspend fun fetchById(supplyId: String): Result<Supply?> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val url = "$baseUrl/supplies?id=eq.$supplyId&select=${Uri.encode(SELECT_QUERY)}&limit=1"
        val request = Request.Builder()
            .url(url)
            .get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${body.take(300)}")
                val list = json.decodeFromString<List<Supply>>(body)
                list.firstOrNull()
            }
        }
    }

    suspend fun fetchByQRCode(qrCode: String): Result<Supply?> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val url = "$baseUrl/supplies?select=${Uri.encode(SELECT_QUERY)}&qr_code=eq.${Uri.encode(qrCode)}&limit=1"
        val request = Request.Builder()
            .url(url)
            .get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${body.take(300)}")
                val list = json.decodeFromString<List<Supply>>(body)
                list.firstOrNull()
            }
        }
    }

    suspend fun add(supply: Supply, createdBy: String?): Result<Supply> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val qrCode = supply.qrCode?.takeIf { it.isNotBlank() }
            ?: "SPLY-${supply.id.take(8).uppercase()}"
        var maxQty = supply.maxQuantity
        if (maxQty == null && supply.quantity > 0) {
            maxQty = supply.quantity
        }
        val body = buildJsonObject {
            put("id", supply.id.ifEmpty { UUID.randomUUID().toString() })
            put("name", supply.name)
            put("qr_code", qrCode)
            put("status", supply.status ?: "available")
            supply.assignedTo?.let { put("assigned_to", it) }
            supply.category?.let { put("category", it) }
            supply.purchasePrice?.let { put("purchase_price", it) }
            supply.serialNumber?.let { put("serial_number", it) }
            supply.projectId?.let { put("project_id", it) }
            put("quantity", supply.quantity)
            supply.unit?.let { put("unit", it) }
            maxQty?.let { put("max_quantity", it) }
            supply.companyId?.let { put("company_id", it) }
            createdBy?.let { put("created_by", it) }
            supply.imageUrl?.let { put("image_url", it) }
        }.toString()
        val headers = authHeaders(session.accessToken).toMutableList()
        headers.add("Prefer" to "return=representation")
        val request = Request.Builder()
            .url("$baseUrl/supplies")
            .post(body.toRequestBody(jsonMedia))
            .apply { headers.forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val bodyStr = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: $bodyStr")
                val list = json.decodeFromString<List<Supply>>(bodyStr)
                val newSupply = list.firstOrNull() ?: throw IOException("No supply returned")
                logSupply(session.accessToken, newSupply.id, createdBy ?: "", "created", null, null)
                newSupply
            }
        }
    }

    suspend fun update(supply: Supply): Result<Supply> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val body = buildJsonObject {
            put("name", supply.name)
            supply.qrCode?.let { put("qr_code", it) }
            put("status", supply.status ?: "available")
            supply.assignedTo?.let { put("assigned_to", it) } ?: put("assigned_to", JsonNull)
            supply.category?.let { put("category", it) } ?: put("category", JsonNull)
            supply.purchasePrice?.let { put("purchase_price", it) } ?: put("purchase_price", JsonNull)
            supply.serialNumber?.let { put("serial_number", it) } ?: put("serial_number", JsonNull)
            supply.projectId?.let { put("project_id", it) } ?: put("project_id", JsonNull)
            put("quantity", supply.quantity)
            supply.unit?.let { put("unit", it) } ?: put("unit", JsonNull)
            supply.maxQuantity?.let { put("max_quantity", it) } ?: put("max_quantity", JsonNull)
            supply.imageUrl?.let { put("image_url", it) }
        }.toString()
        val headers = authHeaders(session.accessToken).toMutableList()
        headers.add("Prefer" to "return=representation")
        val request = Request.Builder()
            .url("$baseUrl/supplies?id=eq.${supply.id}")
            .patch(body.toRequestBody(jsonMedia))
            .apply { headers.forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val bodyStr = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: $bodyStr")
                val list = json.decodeFromString<List<Supply>>(bodyStr)
                list.firstOrNull() ?: fetchById(supply.id).getOrNull() ?: supply
            }
        }
    }

    suspend fun delete(supplyId: String): Result<Unit> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val deleteLogsReq = Request.Builder()
            .url("$baseUrl/supply_logs?supply_id=eq.$supplyId")
            .delete()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()
        http.newCall(deleteLogsReq).execute().use { }

        val deleteReq = Request.Builder()
            .url("$baseUrl/supplies?id=eq.$supplyId")
            .delete()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(deleteReq).execute().use { resp ->
                if (!resp.isSuccessful) {
                    val err = resp.body?.string().orEmpty()
                    throw IOException("Delete failed: ${resp.code} $err")
                }
            }
        }
    }

    suspend fun consume(supply: Supply, amount: Int, notes: String?, userId: String): Result<Supply> = withContext(Dispatchers.IO) {
        if (amount <= 0) return@withContext Result.failure(IllegalArgumentException("Amount must be positive"))
        val newQty = (supply.quantity - amount).coerceAtLeast(0)
        val updated = supply.copy(quantity = newQty)
        val result = update(updated)
        result.onSuccess {
            sessionStore.load()?.let { logSupply(it.accessToken, supply.id, userId, "consume", -amount, notes) }
        }
        result
    }

    suspend fun restock(supply: Supply, amount: Int, notes: String?, userId: String): Result<Supply> = withContext(Dispatchers.IO) {
        if (amount <= 0) return@withContext Result.failure(IllegalArgumentException("Amount must be positive"))
        val currentMax = supply.maxQuantity ?: 0
        val newQty = supply.quantity + amount
        val newMax = if (newQty > currentMax) newQty else currentMax
        val updated = supply.copy(
            quantity = newQty,
            maxQuantity = if (supply.maxQuantity != null) newMax else supply.maxQuantity
        )
        val result = update(updated)
        result.onSuccess {
            sessionStore.load()?.let { logSupply(it.accessToken, supply.id, userId, "restock", amount, notes) }
        }
        result
    }

    private fun logSupply(token: String, supplyId: String, userId: String, action: String, quantityDelta: Int?, notes: String?) {
        val logBody = buildJsonObject {
            put("supply_id", supplyId)
            put("user_id", userId)
            put("action", action)
            quantityDelta?.let { put("quantity_delta", it) }
            notes?.let { put("notes", it) }
        }.toString()
        val request = Request.Builder()
            .url("$baseUrl/supply_logs")
            .post(logBody.toRequestBody(jsonMedia))
            .apply { authHeaders(token).forEach { addHeader(it.first, it.second) } }
            .build()
        http.newCall(request).execute().use { }
    }

    suspend fun fetchLogs(supplyId: String, limit: Int = 100): Result<List<SupplyLog>> = withContext(Dispatchers.IO) {
        val session = sessionStore.load() ?: return@withContext Result.failure(SecurityException("Not authenticated"))
        val select = "id,supply_id,user_id,action,quantity_delta,notes,timestamp,project_id,projects:project_id(name)"
        val url = "$baseUrl/supply_logs?select=${Uri.encode(select)}&supply_id=eq.$supplyId&order=timestamp.desc&limit=$limit"
        val request = Request.Builder()
            .url(url)
            .get()
            .apply { authHeaders(session.accessToken).forEach { addHeader(it.first, it.second) } }
            .build()

        runCatching {
            http.newCall(request).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) throw IOException("HTTP ${resp.code}: ${body.take(300)}")
                json.decodeFromString<List<SupplyLog>>(body)
            }
        }
    }

    companion object {
        const val PAGE_SIZE = 50
        private const val SELECT_QUERY =
            "id,name,qr_code,status,assigned_to,category,purchase_price,serial_number,project_id,created_at,quantity,unit,max_quantity,company_id,created_by,image_url,projects:project_id(name,location)"
    }
}
