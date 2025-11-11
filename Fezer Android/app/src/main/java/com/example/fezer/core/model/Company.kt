package com.example.fezer.core.model

import java.time.Instant
import java.util.UUID

data class Company(
    val id: UUID,
    val name: String,
    val slug: String,
    val isActive: Boolean,
    val createdBy: UUID,
    val createdAt: Instant,
    val updatedAt: Instant?,
    val memberCount: Int
)


