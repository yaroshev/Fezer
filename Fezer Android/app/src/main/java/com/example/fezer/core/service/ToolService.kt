package com.example.fezer.core.service

import android.content.Context
import com.example.fezer.auth.SupabaseClientManager
import com.example.fezer.core.model.Tool
import com.example.fezer.core.model.ToolStatus
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.json.Json
import java.time.Instant
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.UUID

class ToolService(context: Context) {
    private val client = SupabaseClientManager.getInstance(context).client
    private val isoFormatter = DateTimeFormatter.ISO_OFFSET_DATE_TIME
    private val fallbackFormatter = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss", Locale.US)
    private val json = Json { ignoreUnknownKeys = true }

    suspend fun fetchTools(): List<Tool> = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("tools")
                .select(columns = Columns.raw(SELECT_WITH_PROJECT)) {
                    order("created_at", Order.DESCENDING)
                }
        }.getOrElse { return@withContext emptyList() }

        val dtoList = decodeList<ToolWithProjectDto>(response.data)
        dtoList.mapNotNull { it.toDomain(::parseInstant) }
    }

    suspend fun fetchToolsForProject(projectId: UUID): List<Tool> = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("tools")
                .select(columns = Columns.raw(SELECT_WITH_PROJECT)) {
                    order("name", Order.ASCENDING)
                }
        }.getOrElse { return@withContext emptyList() }

        val dtoList = decodeList<ToolWithProjectDto>(response.data)
        dtoList.mapNotNull { it.toDomain(::parseInstant) }
            .filter { it.projectId == projectId }
    }

    suspend fun fetchAvailableTools(): List<Tool> = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("tools")
                .select(columns = Columns.raw(SELECT_WITH_PROJECT)) {
                    order("name", Order.ASCENDING)
                }
        }.getOrElse { return@withContext emptyList() }

        val dtoList = decodeList<ToolWithProjectDto>(response.data)
        dtoList.mapNotNull { it.toDomain(::parseInstant) }
            .filter { it.status == ToolStatus.AVAILABLE }
    }

    suspend fun fetchToolById(toolId: UUID): Tool? = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("tools")
                .select(columns = Columns.raw(SELECT_WITH_PROJECT))
        }.getOrElse { return@withContext null }

        decodeList<ToolWithProjectDto>(response.data).firstNotNullOfOrNull { dto ->
            val domain = dto.toDomain(::parseInstant)
            if (domain?.id == toolId) domain else null
        }
    }

    suspend fun fetchToolByQrCode(qrCode: String): Tool? = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("tools")
                .select(columns = Columns.raw(SELECT_WITH_PROJECT))
        }.getOrElse { return@withContext null }

        decodeList<ToolWithProjectDto>(response.data).firstNotNullOfOrNull { dto ->
            val domain = dto.toDomain(::parseInstant)
            val normalized = dto.qrCode?.trim()
            if (domain != null && normalized.equals(qrCode, ignoreCase = true)) domain else null
        }
    }

    private fun parseInstant(value: String?): Instant? {
        if (value.isNullOrBlank()) return null
        return runCatching { Instant.from(isoFormatter.parse(value)) }
            .recoverCatching { Instant.from(fallbackFormatter.parse(value)) }
            .getOrNull()
    }

    @Serializable
    private data class ToolWithProjectDto(
        val id: String,
        val name: String,
        @SerialName("qr_code") val qrCode: String? = null,
        val status: String? = null,
        @SerialName("assigned_to") val assignedTo: String? = null,
        val category: String? = null,
        @SerialName("purchase_price") val purchasePrice: Double? = null,
        @SerialName("serial_number") val serialNumber: String? = null,
        @SerialName("project_id") val projectId: String? = null,
        @SerialName("created_at") val createdAt: String,
        val projects: ProjectInfoDto? = null,
    ) {
        fun toDomain(parseInstant: (String?) -> Instant?): Tool? {
            val toolId = runCatching { UUID.fromString(id) }.getOrNull() ?: return null
            val projectUuid = projectId?.let { runCatching { UUID.fromString(it) }.getOrNull() }
            val createdInstant = parseInstant(createdAt) ?: Instant.now()

            return Tool(
                id = toolId,
                name = name,
                qrCode = qrCode,
                status = ToolStatus.from(status),
                assignedTo = assignedTo?.let { runCatching { UUID.fromString(it) }.getOrNull() },
                category = category,
                purchasePrice = purchasePrice,
                serialNumber = serialNumber,
                projectId = projectUuid,
                createdAt = createdInstant,
                projectName = projects?.name,
                projectLocation = projects?.location
            )
        }
    }

    @Serializable
    private data class ProjectInfoDto(
        val name: String? = null,
        val location: String? = null,
    )

    companion object {
        private val SELECT_WITH_PROJECT = """
            id, name, qr_code, status, assigned_to, category, purchase_price, serial_number, project_id, created_at,
            projects:project_id(name, location)
        """.trimIndent()
    }

    private inline fun <reified T> decodeList(data: String?): List<T> {
        if (data.isNullOrBlank()) return emptyList()
        return runCatching { json.decodeFromString<List<T>>(data) }.getOrElse { emptyList() }
    }
}

