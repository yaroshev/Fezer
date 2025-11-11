package com.example.fezer.core.model

import java.time.Instant
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.UUID

data class Project(
    val id: UUID,
    val name: String,
    val description: String? = null,
    val location: String? = null,
    val assignedManagerId: UUID? = null,
    val isActive: Boolean = true,
    val createdAt: Instant,
    val updatedAt: Instant? = null,
    val managerName: String? = null,
) {
    val displayLocation: String
        get() = location?.takeIf { it.isNotBlank() } ?: "No location specified"

    val statusText: String
        get() = if (isActive) "Active" else "Inactive"

    val isInactive: Boolean
        get() = !isActive

    companion object {
        private val isoFormatter = DateTimeFormatter.ISO_OFFSET_DATE_TIME
        private val isoFormatterAlt = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss", Locale.US)

        fun parseInstant(value: String?): Instant? {
            if (value.isNullOrBlank()) return null
            return runCatching { Instant.from(isoFormatter.parse(value)) }
                .recoverCatching { Instant.from(isoFormatterAlt.parse(value)) }
                .getOrNull()
        }
    }
}


