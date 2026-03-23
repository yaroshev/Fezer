package me.fezer.auth

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class User(
    val id: String,
    val email: String,
    @SerialName("first_name") val firstName: String? = null,
    @SerialName("last_name") val lastName: String? = null,
    val role: UserRole = UserRole.USER,
    @SerialName("phone_number") val phoneNumber: String? = null,
    @SerialName("avatar_url") val avatarUrl: String? = null,
    @SerialName("date_of_birth") val dateOfBirth: String? = null,
    val bio: String? = null,
    val department: String? = null,
    val position: String? = null,
    @SerialName("company_name") val companyName: String? = null,
    @SerialName("start_date") val startDate: String? = null,
) {
    val displayName: String
        get() = listOfNotNull(firstName?.trim()?.takeIf { it.isNotBlank() }, lastName?.trim()?.takeIf { it.isNotBlank() })
            .joinToString(" ")
            .ifBlank { email }

    val fullAvatarUrl: String?
        get() = avatarUrl?.let { url ->
            if (url.startsWith("http")) url
            else "https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/avatars/$url"
        }
}

@Serializable
enum class UserRole {
    @SerialName("developer")
    DEVELOPER,

    @SerialName("user")
    USER;

    fun displayName(): String = when (this) {
        DEVELOPER -> "Developer"
        USER -> "User"
    }
}

