package me.fezer.core.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class Supply(
    val id: String,
    val name: String,
    @SerialName("qr_code") val qrCode: String? = null,
    val status: String? = null,
    @SerialName("assigned_to") val assignedTo: String? = null,
    val category: String? = null,
    @SerialName("purchase_price") val purchasePrice: Double? = null,
    @SerialName("serial_number") val serialNumber: String? = null,
    @SerialName("project_id") val projectId: String? = null,
    @SerialName("created_at") val createdAt: String? = null,
    val quantity: Int = 0,
    val unit: String? = null,
    @SerialName("max_quantity") val maxQuantity: Int? = null,
    @SerialName("company_id") val companyId: String? = null,
    @SerialName("created_by") val createdBy: String? = null,
    @SerialName("image_url") val imageUrl: String? = null,
    val projects: SupplyProjectRef? = null,
) {
    val statusEnum: ItemStatus
        get() = ItemStatus.entries.find { it.raw == status } ?: ItemStatus.AVAILABLE

    val projectName: String?
        get() = projects?.name

    val projectLocation: String?
        get() = projects?.location

    val formattedPrice: String
        get() = purchasePrice?.let { "%.2f".format(it) } ?: "—"

    val progressFraction: Double?
        get() {
            val cap = maxQuantity ?: return null
            if (cap <= 0) return null
            return (quantity.toDouble() / cap).coerceIn(0.0, 1.0)
        }

    val showsProgressBar: Boolean
        get() = maxQuantity != null && (maxQuantity ?: 0) > 0

    val quantityDisplay: String
        get() = unit?.let { "$quantity $it" } ?: quantity.toString()

    val isPersonal: Boolean
        get() = companyId == null
}

@Serializable
data class SupplyProjectRef(val name: String? = null, val location: String? = null)
