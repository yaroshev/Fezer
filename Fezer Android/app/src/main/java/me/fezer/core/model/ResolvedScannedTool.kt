package me.fezer.core.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * Response from resolve_scanned_tool RPC.
 * Shown when user scans a tool they don't have access to.
 */
@Serializable
data class ResolvedScannedTool(
    val found: Boolean,
    @SerialName("tool_id") val toolId: String? = null,
    @SerialName("tool_name") val toolName: String? = null,
    @SerialName("tool_status") val toolStatus: String? = null,
    @SerialName("image_url") val imageUrl: String? = null,
    @SerialName("company_id") val companyId: String? = null,
    @SerialName("company_name") val companyName: String? = null,
    @SerialName("is_personal") val isPersonal: Boolean? = null,
    @SerialName("has_access") val hasAccess: Boolean? = null,
    @SerialName("is_company_member") val isCompanyMember: Boolean? = null,
    @SerialName("pending_join_request") val pendingJoinRequest: Boolean? = null,
    @SerialName("assigned_to") val assignedTo: String? = null,
    @SerialName("assigned_to_name") val assignedToName: String? = null,
    @SerialName("qr_code") val qrCode: String? = null,
) {
    val itemStatus: ItemStatus?
        get() = toolStatus?.let { ItemStatus.entries.find { s -> s.raw == it } }
}
