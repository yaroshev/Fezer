package me.fezer.core.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
enum class ToolAction(val raw: String) {
    @SerialName("check_out") CHECK_OUT("check_out"),
    @SerialName("check_in") CHECK_IN("check_in"),
    @SerialName("transfer") TRANSFER("transfer"),
    @SerialName("maintenance") MAINTENANCE("maintenance"),
    @SerialName("lost") LOST("lost"),
    @SerialName("found") FOUND("found"),
    @SerialName("created") CREATED("created"),
    @SerialName("updated") UPDATED("updated"),
    ;

    val displayName: String
        get() = when (this) {
            CHECK_OUT -> "Checked Out"
            CHECK_IN -> "Checked In"
            TRANSFER -> "Transferred"
            MAINTENANCE -> "Maintenance"
            LOST -> "Reported Lost"
            FOUND -> "Found"
            CREATED -> "Created"
            UPDATED -> "Updated"
        }
}

@Serializable
data class ToolLog(
    val id: String,
    @SerialName("tool_id") val toolId: String,
    @SerialName("user_id") val userId: String,
    val action: String? = null,
    val notes: String? = null,
    val location: String? = null,
    val timestamp: String? = null,
    @SerialName("project_id") val projectId: String? = null,
    val projects: ToolLogProjectRef? = null,
) {
    val actionEnum: ToolAction
        get() = ToolAction.entries.find { it.raw == action } ?: ToolAction.UPDATED

    val projectName: String?
        get() = projects?.name
}

@Serializable
data class ToolLogProjectRef(val name: String? = null)
