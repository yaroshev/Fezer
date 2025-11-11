package com.example.fezer.core.model

import java.time.Instant
import java.util.UUID

data class Team(
    val id: UUID,
    val name: String,
    val description: String?,
    val createdAt: Instant,
    val createdBy: UUID,
    val updatedAt: Instant?,
    val companyId: UUID?,
    val companyName: String?,
    val createdByName: String?,
    val memberCount: Int,
    val leaderId: UUID?,
    val leaderName: String?
)

data class TeamMember(
    val id: UUID,
    val teamId: UUID,
    val userId: UUID,
    val role: TeamRole,
    val joinedAt: Instant,
    val firstName: String?,
    val lastName: String?,
    val email: String?,
    val userRole: FezerUser.UserRole?
) {
    val displayName: String
        get() = when {
            !firstName.isNullOrBlank() && !lastName.isNullOrBlank() -> "$firstName $lastName"
            !firstName.isNullOrBlank() -> firstName
            !email.isNullOrBlank() -> email
            else -> "Unknown User"
        }
}

enum class TeamRole(val rawValue: String) {
    LEADER("leader"),
    MEMBER("member");

    companion object {
        fun from(raw: String?): TeamRole = when (raw?.lowercase()) {
            LEADER.rawValue -> LEADER
            else -> MEMBER
        }
    }
}


