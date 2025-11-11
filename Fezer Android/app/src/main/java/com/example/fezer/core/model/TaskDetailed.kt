package com.example.fezer.core.model

import java.time.Instant
import java.util.UUID

data class TaskDetailed(
    val id: UUID,
    val title: String,
    val description: String? = null,
    val categoryId: UUID? = null,
    val projectId: UUID? = null,
    val priority: TaskPriority = TaskPriority.MEDIUM,
    val status: TaskStatus = TaskStatus.ACTIVE,
    val assignedTo: UUID? = null,
    val createdBy: UUID,
    val dueDate: Instant? = null,
    val completedAt: Instant? = null,
    val estimatedHours: Double? = null,
    val actualHours: Double? = null,
    val progress: Double? = null,
    val location: String? = null,
    val safetyRequirements: String? = null,
    val materialsNeeded: String? = null,
    val dependencies: String? = null,
    val createdAt: Instant,
    val updatedAt: Instant? = null,
    val isActive: Boolean = true,
    val categoryName: String? = null,
    val categoryColorHex: String? = null,
    val categoryIcon: String? = null,
    val projectName: String? = null,
    val projectLocation: String? = null,
    val assignedFullName: String? = null,
    val creatorFullName: String? = null,
) {
    val assignedUserDisplayName: String?
        get() = assignedFullName

    val creatorDisplayName: String
        get() = creatorFullName ?: "Unknown User"

    val isOverdue: Boolean
        get() = dueDate?.let { it.isBefore(Instant.now()) && status != TaskStatus.COMPLETED } ?: false

    val statusColor: String
        get() = status.colorHex

    val priorityColor: String
        get() = priority.colorHex
}

enum class TaskPriority(val rawValue: String, val colorHex: String) {
    LOW("low", "#4CAF50"),
    MEDIUM("medium", "#FFC107"),
    HIGH("high", "#F44336"),
    CRITICAL("critical", "#B71C1C");

    companion object {
        fun from(value: String?): TaskPriority {
            val normalized = value?.lowercase()
            return entries.firstOrNull { it.rawValue == normalized } ?: MEDIUM
        }
    }
}

enum class TaskStatus(val rawValue: String, val colorHex: String) {
    ACTIVE("active", "#2196F3"),
    COMPLETED("completed", "#4CAF50"),
    BLOCKED("blocked", "#F44336"),
    PENDING("pending", "#FFC107"),
    ARCHIVED("archived", "#9E9E9E");

    companion object {
        fun from(value: String?): TaskStatus {
            val normalized = value?.lowercase()
            return entries.firstOrNull { it.rawValue == normalized } ?: ACTIVE
        }
    }
}


