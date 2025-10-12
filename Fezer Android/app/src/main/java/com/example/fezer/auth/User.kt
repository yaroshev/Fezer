package com.example.fezer.auth

import kotlinx.serialization.Serializable

@Serializable
data class User(
    val id: String,
    val email: String,
    val firstName: String? = null,
    val lastName: String? = null,
    val role: String? = null
)

enum class UserRole {
    EMPLOYEE,
    ADMIN, 
    DEVELOPER,
    CLIENT;
    
    companion object {
        fun fromString(role: String?): UserRole {
            return when (role?.lowercase()) {
                "admin" -> ADMIN
                "developer" -> DEVELOPER
                "client" -> CLIENT
                else -> EMPLOYEE
            }
        }
    }
}
