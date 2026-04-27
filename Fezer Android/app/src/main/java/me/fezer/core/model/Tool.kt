package me.fezer.core.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

enum class ToolArchiveReason(val raw: String) {
    LOST("lost"),
    DAMAGED("damaged"),
    OTHER("other"),
    ;

    val displayName: String
        get() = when (this) {
            LOST -> "Lost"
            DAMAGED -> "Damaged"
            OTHER -> "Other"
        }
}

@Serializable
enum class ItemStatus(val raw: String) {
    @SerialName("available") AVAILABLE("available"),
    @SerialName("checked-out") CHECKED_OUT("checked-out"),
    @SerialName("maintenance") MAINTENANCE("maintenance"),
    @SerialName("lost") LOST("lost"),
    ;

    val displayName: String
        get() = when (this) {
            AVAILABLE -> "Available"
            CHECKED_OUT -> "In Use"
            MAINTENANCE -> "Maintenance"
            LOST -> "Missing"
        }

    val sortRank: Int
        get() = when (this) {
            AVAILABLE -> 0
            CHECKED_OUT -> 1
            MAINTENANCE -> 2
            LOST -> 3
        }
}

@Serializable
data class Tool(
    val id: String,
    val name: String,
    @SerialName("qr_code") val qrCode: String? = null,
    val status: String? = null,
    @SerialName("assigned_to") val assignedTo: String? = null,
    @SerialName("category_id") val categoryId: String? = null,
    @SerialName("tag_names") val tagNames: List<String>? = null,
    @SerialName("purchase_price") val purchasePrice: Double? = null,
    @SerialName("serial_number") val serialNumber: String? = null,
    @SerialName("project_id") val projectId: String? = null,
    @SerialName("created_at") val createdAt: String? = null,
    @SerialName("image_url") val imageUrl: String? = null,
    @SerialName("bundle_id") val bundleId: String? = null,
    @SerialName("company_id") val companyId: String? = null,
    @SerialName("created_by") val createdBy: String? = null,
    @SerialName("archived_at") val archivedAt: String? = null,
    @SerialName("archived_reason") val archiveReason: String? = null,
    val projects: ProjectRef? = null,
    @SerialName("tool_categories") val toolCategories: CategoryRef? = null,
    @SerialName("tool_bundles") val toolBundles: BundleRef? = null,
    val companies: CompanyRef? = null,
) {
    val statusEnum: ItemStatus
        get() = ItemStatus.entries.find { it.raw == status } ?: ItemStatus.AVAILABLE

    val category: String?
        get() = toolCategories?.name

    val projectName: String?
        get() = projects?.name

    val projectLocation: String?
        get() = projects?.location

    val formattedPrice: String
        get() = purchasePrice?.let { "%.2f".format(it) } ?: "—"

    val isArchived: Boolean
        get() = archivedAt != null
}

@Serializable
data class ProjectRef(val name: String? = null, val location: String? = null)

@Serializable
data class CategoryRef(val name: String? = null)

@Serializable
data class BundleRef(val name: String? = null)

@Serializable
data class CompanyRef(val name: String? = null)
