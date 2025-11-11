package com.example.fezer.core.service

import android.content.Context
import com.example.fezer.auth.SupabaseClientManager
import com.example.fezer.core.model.Project
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.json.Json
import java.util.UUID

class ProjectService(context: Context) {
    private val client = SupabaseClientManager.getInstance(context).client
    private val json = Json { ignoreUnknownKeys = true }

    suspend fun fetchProjects(includeInactive: Boolean = false): List<Project> = withContext(Dispatchers.IO) {
        val columns = """
            id, name, description, location, assigned_manager_id, is_active, created_at, updated_at,
            manager:assigned_manager_id(first_name, last_name)
        """.trimIndent()

        val response = runCatching {
            client.from("projects")
                .select(columns = Columns.raw(columns)) {
                    order("created_at", Order.DESCENDING)
                }
        }.getOrElse { return@withContext emptyList() }

        val dtoList = decodeList<ProjectWithManagerDto>(response.data)
        dtoList.mapNotNull { it.toDomain() }
            .filter { includeInactive || it.isActive }
    }

    suspend fun fetchProject(projectId: UUID): Project? = withContext(Dispatchers.IO) {
        val columns = """
            id, name, description, location, assigned_manager_id, is_active, created_at, updated_at,
            manager:assigned_manager_id(first_name, last_name)
        """.trimIndent()

        val response = runCatching {
            client.from("projects")
                .select(columns = Columns.raw(columns))
        }.getOrElse { return@withContext null }

        decodeList<ProjectWithManagerDto>(response.data).firstNotNullOfOrNull { dto ->
            val domain = dto.toDomain()
            if (domain?.id == projectId) domain else null
        }
    }

    @Serializable
    private data class ProjectWithManagerDto(
        val id: String,
        val name: String,
        val description: String? = null,
        val location: String? = null,
        @SerialName("assigned_manager_id") val assignedManagerId: String? = null,
        @SerialName("is_active") val isActive: Boolean = true,
        @SerialName("created_at") val createdAt: String,
        @SerialName("updated_at") val updatedAt: String? = null,
        val manager: ManagerDto? = null,
    ) {
        fun toDomain(): Project? {
            val projectId = runCatching { UUID.fromString(id) }.getOrNull() ?: return null
            val assignedId = assignedManagerId?.let { runCatching { UUID.fromString(it) }.getOrNull() }
            val createdInstant = Project.parseInstant(createdAt) ?: return null
            val updatedInstant = Project.parseInstant(updatedAt)
            val managerName = manager?.let { listOfNotNull(it.firstName, it.lastName).joinToString(" ").trim() }
                ?.takeIf { it.isNotBlank() }

            return Project(
                id = projectId,
                name = name,
                description = description,
                location = location,
                assignedManagerId = assignedId,
                isActive = isActive,
                createdAt = createdInstant,
                updatedAt = updatedInstant,
                managerName = managerName
            )
        }
    }

    @Serializable
    private data class ManagerDto(
        @SerialName("first_name") val firstName: String? = null,
        @SerialName("last_name") val lastName: String? = null,
    )

    private inline fun <reified T> decodeList(data: String?): List<T> {
        if (data.isNullOrBlank()) return emptyList()
        return runCatching { json.decodeFromString<List<T>>(data) }.getOrElse { emptyList() }
    }
}

