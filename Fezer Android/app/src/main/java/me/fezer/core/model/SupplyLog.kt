package me.fezer.core.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
enum class SupplyAction(val raw: String) {
    @SerialName("created") CREATED("created"),
    @SerialName("restock") RESTOCK("restock"),
    @SerialName("consume") CONSUME("consume"),
    @SerialName("updated") UPDATED("updated"),
    @SerialName("deleted") DELETED("deleted"),
    @SerialName("adjust") ADJUST("adjust"),
    ;

    val displayName: String
        get() = when (this) {
            CREATED -> "Created"
            RESTOCK -> "Restocked"
            CONSUME -> "Consumed"
            UPDATED -> "Updated"
            DELETED -> "Deleted"
            ADJUST -> "Adjusted"
        }
}

@Serializable
data class SupplyLog(
    val id: String,
    @SerialName("supply_id") val supplyId: String,
    @SerialName("user_id") val userId: String,
    val action: String? = null,
    @SerialName("quantity_delta") val quantityDelta: Int? = null,
    val notes: String? = null,
    val timestamp: String? = null,
    @SerialName("project_id") val projectId: String? = null,
    val projects: SupplyLogProjectRef? = null,
) {
    val actionEnum: SupplyAction
        get() = SupplyAction.entries.find { it.raw == action } ?: SupplyAction.UPDATED

    val projectName: String?
        get() = projects?.name

    val actionDescription: String
        get() = when (actionEnum) {
            SupplyAction.CREATED -> "Created"
            SupplyAction.RESTOCK -> quantityDelta?.let { if (it > 0) "Restocked +$it" else "Restocked" } ?: "Restocked"
            SupplyAction.CONSUME -> quantityDelta?.let { if (it < 0) "Used ${-it}" else "Consumed" } ?: "Consumed"
            SupplyAction.UPDATED -> "Updated"
            SupplyAction.DELETED -> "Deleted"
            SupplyAction.ADJUST -> "Adjusted"
        }
}

@Serializable
data class SupplyLogProjectRef(val name: String? = null)
