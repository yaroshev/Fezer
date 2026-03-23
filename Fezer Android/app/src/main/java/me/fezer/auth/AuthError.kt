package me.fezer.auth

sealed class AuthError(message: String) : Exception(message) {
    data object InvalidSession : AuthError("Your session is invalid. Please sign in again.")
    data object UserNotFound : AuthError("User not found or data couldn't be processed. Please check your credentials.")
    data object InvalidCredentials : AuthError("Invalid email or password.")
    data class Network(val detail: String? = null) : AuthError(detail?.takeIf { it.isNotBlank() } ?: "Network error. Please check your connection and try again.")
}

