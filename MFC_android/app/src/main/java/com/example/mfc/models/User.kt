package com.example.mfc.models

import java.util.*

data class User(
    val id: String,
    val email: String,
    val firstName: String? = null,
    val lastName: String? = null,
    val role: UserRole,
    val phoneNumber: String? = null,
    val avatarUrl: String? = null,
    val dateOfBirth: Date? = null,
    val bio: String? = null,
    val department: String? = null,
    val position: String? = null
) {
    val displayName: String
        get() = when {
            firstName != null && lastName != null -> "$firstName $lastName"
            firstName != null -> firstName
            lastName != null -> lastName
            else -> email.substringBefore("@")
        }
    
    val fullAvatarUrl: String?
        get() = avatarUrl?.let { url ->
            if (url.startsWith("http")) {
                url
            } else {
                "https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/avatars/$url"
            }
        }
}

enum class UserRole(val displayName: String) {
    ADMIN("Admin"),
    CLIENT("Client"),
    EMPLOYEE("Employee");
    
    companion object {
        fun fromString(value: String): UserRole {
            return values().find { it.name.lowercase() == value.lowercase() } ?: EMPLOYEE
        }
    }
} 