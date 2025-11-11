package com.example.fezer.core.model

import java.time.Instant
import java.util.UUID

data class Tool(
    val id: UUID,
    val name: String,
    val qrCode: String? = null,
    val status: ToolStatus = ToolStatus.AVAILABLE,
    val assignedTo: UUID? = null,
    val category: String? = null,
    val purchasePrice: Double? = null,
    val serialNumber: String? = null,
    val projectId: UUID? = null,
    val createdAt: Instant,
    val projectName: String? = null,
    val projectLocation: String? = null,
) {
    val isAvailable: Boolean
        get() = status == ToolStatus.AVAILABLE

    val isCheckedOut: Boolean
        get() = status == ToolStatus.CHECKED_OUT

    val formattedPrice: String
        get() = purchasePrice?.let { "$" + String.format("%.2f", it) } ?: "N/A"

    val displayProjectInfo: String
        get() = when {
            !projectName.isNullOrBlank() && !projectLocation.isNullOrBlank() -> "$projectName • $projectLocation"
            !projectName.isNullOrBlank() -> projectName
            else -> "No Project Assigned"
        }
}

enum class ToolStatus(val rawValue: String) {
    AVAILABLE("available"),
    CHECKED_OUT("checked-out"),
    MAINTENANCE("maintenance"),
    LOST("lost");

    companion object {
        fun from(value: String?): ToolStatus {
            val normalized = value?.lowercase()
            return entries.firstOrNull { it.rawValue == normalized } ?: AVAILABLE
        }
    }
}


