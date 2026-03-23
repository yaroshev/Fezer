package me.fezer.auth

data class AuthState(
    val currentUser: User? = null,
    val isAuthenticated: Boolean = false,
    val isLoading: Boolean = false,
    val errorMessage: String? = null,
    val isRestoringSession: Boolean = true,
    val isOAuthPending: Boolean = false,
)

