package com.example.mfc.auth

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.example.mfc.models.User
import com.example.mfc.models.UserRole
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.util.*

data class AuthState(
    val currentUser: User? = null,
    val isAuthenticated: Boolean = false,
    val isLoading: Boolean = false,
    val error: String? = null,
    val isRestoringSession: Boolean = true
)

class AuthViewModel : ViewModel() {
    
    private val _authState = MutableStateFlow(AuthState())
    val authState: StateFlow<AuthState> = _authState.asStateFlow()
    
    // Simple accessors for easier usage
    val isAuthenticated: StateFlow<Boolean> 
        get() = MutableStateFlow(_authState.value.isAuthenticated).asStateFlow()
    
    val isLoading: StateFlow<Boolean>
        get() = MutableStateFlow(_authState.value.isLoading).asStateFlow()
    
    val error: StateFlow<String?>
        get() = MutableStateFlow(_authState.value.error).asStateFlow()
    
    init {
        restoreSession()
    }
    
    private fun restoreSession() {
        viewModelScope.launch {
            _authState.value = _authState.value.copy(isRestoringSession = true)
            
            // Simulate session restoration
            delay(500)
            
            // In a real app, you would check for stored tokens here
            _authState.value = _authState.value.copy(
                isRestoringSession = false,
                isAuthenticated = false
            )
        }
    }
    
    fun signIn(email: String, password: String) {
        viewModelScope.launch {
            _authState.value = _authState.value.copy(
                isLoading = true,
                error = null
            )
            
            try {
                // Simulate network delay
                delay(1500)
                
                // Mock authentication - matches iOS behavior
                if (email.contains("@") && password.isNotEmpty()) {
                    val mockUser = User(
                        id = UUID.randomUUID().toString(),
                        email = email,
                        firstName = email.substringBefore("@").replaceFirstChar { it.uppercase() },
                        lastName = null,
                        role = when {
                            email.contains("admin") -> UserRole.ADMIN
                            email.contains("client") -> UserRole.CLIENT
                            else -> UserRole.EMPLOYEE
                        }
                    )
                    
                    _authState.value = _authState.value.copy(
                        currentUser = mockUser,
                        isAuthenticated = true,
                        isLoading = false,
                        error = null
                    )
                } else {
                    _authState.value = _authState.value.copy(
                        isLoading = false,
                        error = "Invalid email or password"
                    )
                }
            } catch (e: Exception) {
                _authState.value = _authState.value.copy(
                    isLoading = false,
                    error = "Network error occurred"
                )
            }
        }
    }
    
    fun signOut() {
        viewModelScope.launch {
            _authState.value = _authState.value.copy(isLoading = true)
            
            // Simulate sign out delay
            delay(500)
            
            _authState.value = AuthState(
                isRestoringSession = false
            )
        }
    }
    
    fun clearError() {
        _authState.value = _authState.value.copy(error = null)
    }
    
    fun isValidInput(email: String, password: String): Boolean {
        return email.isNotEmpty() && email.contains("@") && password.isNotEmpty()
    }
} 