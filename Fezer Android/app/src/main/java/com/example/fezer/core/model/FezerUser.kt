package com.example.fezer.core.model

import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.UUID

data class FezerUser(
    val id: UUID,
    val email: String,
    val firstName: String? = null,
    val lastName: String? = null,
    val role: UserRole = UserRole.USER,
    val phoneNumber: String? = null,
    val avatarUrl: String? = null,
    val dateOfBirth: LocalDate? = null,
    val bio: String? = null,
    val department: String? = null,
    val position: String? = null,
    val companyName: String? = null,
    val startDate: LocalDate? = null,
) {
    val displayName: String
        get() = when {
            !firstName.isNullOrBlank() && !lastName.isNullOrBlank() -> "$firstName $lastName"
            !firstName.isNullOrBlank() -> firstName
            !lastName.isNullOrBlank() -> lastName
            else -> email.substringBefore("@")
        }

    val fullAvatarUrl: String?
        get() = avatarUrl?.let {
            if (it.startsWith("http", ignoreCase = true)) it
            else "https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/avatars/$it"
        }

    val isAdmin: Boolean
        get() = when (role) {
            UserRole.ADMIN,
            UserRole.DEVELOPER,
            UserRole.SUPER_ADMIN,
            UserRole.MANAGER -> true
            else -> false
        }

    enum class UserRole(val rawValue: String) {
        USER("user"),
        ADMIN("admin"),
        DEVELOPER("developer"),
        SUPER_ADMIN("super_admin"),
        MANAGER("manager");

        companion object {
            fun from(value: String?): UserRole {
                val normalized = value?.lowercase(Locale.US)
                return entries.firstOrNull { it.rawValue == normalized } ?: USER
            }
        }
    }

    companion object {
        private val dateFormatter = DateTimeFormatter.ofPattern("yyyy-MM-dd", Locale.US)

        fun parseDate(value: String?): LocalDate? {
            if (value.isNullOrBlank()) return null
            return runCatching { LocalDate.parse(value.substring(0, minOf(value.length, 10)), dateFormatter) }
                .getOrNull()
        }
    }
}

