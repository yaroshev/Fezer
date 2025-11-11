package com.example.fezer.core.service

import android.content.Context
import com.example.fezer.auth.SupabaseClientManager
import com.example.fezer.core.model.TaskDetailed
import com.example.fezer.core.model.TaskPriority
import com.example.fezer.core.model.TaskStatus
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

class TaskService(context: Context) {

    private val client = SupabaseClientManager.getInstance(context).client
    private val isoFormatter = DateTimeFormatter.ISO_OFFSET_DATE_TIME
    private val dateFormatter = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss", Locale.US)
    private val json = Json { ignoreUnknownKeys = true }

    suspend fun fetchActiveTasksForUser(userId: UUID): List<TaskDetailed> = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("api", "tasks_detailed")
                .select(columns = Columns.raw(SELECT_COLUMNS)) {
                    order("due_date", Order.ASCENDING, nullsFirst = false)
                }
        }.getOrElse { return@withContext emptyList() }

        val dtoList = decodeList<TaskDetailedDto>(response.data)
        dtoList.mapNotNull { it.toDomain(::parseInstant) }
            .filter { it.assignedTo == userId }
            .filter { it.isActive }
    }

    suspend fun fetchTask(taskId: UUID): TaskDetailed? = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("api", "tasks_detailed")
                .select(columns = Columns.raw(SELECT_COLUMNS))
        }.getOrElse { return@withContext null }

        decodeList<TaskDetailedDto>(response.data).firstNotNullOfOrNull { dto ->
            val domain = dto.toDomain(::parseInstant)
            if (domain?.id == taskId) domain else null
        }
    }

    suspend fun fetchTasksByProject(projectId: UUID): List<TaskDetailed> = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("api", "tasks_detailed")
                .select(columns = Columns.raw(SELECT_COLUMNS)) {
                    order("created_at", Order.DESCENDING)
                }
        }.getOrElse { return@withContext emptyList() }

        val dtoList = decodeList<TaskDetailedDto>(response.data)
        dtoList.mapNotNull { it.toDomain(::parseInstant) }
            .filter { it.projectId == projectId }
    }

    private fun parseInstant(value: String?): Instant? {
        if (value.isNullOrBlank()) return null
        return runCatching { Instant.from(isoFormatter.parse(value)) }
            .recoverCatching { Instant.from(dateFormatter.parse(value)) }
            .getOrNull()
    }

    @Serializable
    private data class TaskDetailedDto(
        val id: String,
        val title: String,
        val description: String? = null,
        @SerialName("category_id") val categoryId: String? = null,
        @SerialName("project_id") val projectId: String? = null,
        val priority: String,
        val status: String,
        @SerialName("assigned_to") val assignedTo: String? = null,
        @SerialName("created_by") val createdBy: String,
        @SerialName("due_date") val dueDate: String? = null,
        @SerialName("completed_at") val completedAt: String? = null,
        @SerialName("estimated_hours") val estimatedHours: Double? = null,
        @SerialName("actual_hours") val actualHours: Double? = null,
        val progress: Double? = null,
        val location: String? = null,
        @SerialName("safety_requirements") val safetyRequirements: String? = null,
        @SerialName("materials_needed") val materialsNeeded: String? = null,
        val dependencies: String? = null,
        @SerialName("created_at") val createdAt: String,
        @SerialName("updated_at") val updatedAt: String? = null,
        @SerialName("is_active") val isActive: Boolean = true,
        @SerialName("category_name") val categoryName: String? = null,
        @SerialName("category_color") val categoryColor: String? = null,
        @SerialName("category_icon") val categoryIcon: String? = null,
        @SerialName("project_name") val projectName: String? = null,
        @SerialName("project_location") val projectLocation: String? = null,
        @SerialName("assigned_full_name") val assignedFullName: String? = null,
        @SerialName("creator_full_name") val creatorFullName: String? = null,
    ) {
        fun toDomain(parseInstant: (String?) -> Instant?): TaskDetailed? {
            val taskId = runCatching { UUID.fromString(id) }.getOrNull() ?: return null
            val projectUuid = projectId?.let { runCatching { UUID.fromString(it) }.getOrNull() }
            val categoryUuid = categoryId?.let { runCatching { UUID.fromString(it) }.getOrNull() }
            val assignedUuid = assignedTo?.let { runCatching { UUID.fromString(it) }.getOrNull() }
            val creatorUuid = runCatching { UUID.fromString(createdBy) }.getOrNull() ?: return null

            return TaskDetailed(
                id = taskId,
                title = title,
                description = description,
                categoryId = categoryUuid,
                projectId = projectUuid,
                priority = TaskPriority.from(priority),
                status = TaskStatus.from(status),
                assignedTo = assignedUuid,
                createdBy = creatorUuid,
                dueDate = parseInstant(dueDate),
                completedAt = parseInstant(completedAt),
                estimatedHours = estimatedHours,
                actualHours = actualHours,
                progress = progress,
                location = location,
                safetyRequirements = safetyRequirements,
                materialsNeeded = materialsNeeded,
                dependencies = dependencies,
                createdAt = parseInstant(createdAt) ?: Instant.now(),
                updatedAt = parseInstant(updatedAt),
                isActive = isActive,
                categoryName = categoryName,
                categoryColorHex = categoryColor,
                categoryIcon = categoryIcon,
                projectName = projectName,
                projectLocation = projectLocation,
                assignedFullName = assignedFullName,
                creatorFullName = creatorFullName,
            )
        }
    }

    companion object {
        private val SELECT_COLUMNS = """
            id, title, description, category_id, project_id, priority, status, assigned_to, created_by, due_date,
            completed_at, estimated_hours, actual_hours, progress, location, safety_requirements, materials_needed,
            dependencies, created_at, updated_at, is_active, category_name, category_color, category_icon,
            project_name, project_location, assigned_full_name, creator_full_name
        """.trimIndent()
    }

    private inline fun <reified T> decodeList(data: String?): List<T> {
        if (data.isNullOrBlank()) return emptyList()
        return runCatching { json.decodeFromString<List<T>>(data) }.getOrElse { emptyList() }
    }
}

