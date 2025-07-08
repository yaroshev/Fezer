package com.example.mfc.auth

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.example.mfc.data.SupabaseService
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
    
    private val supabaseService = SupabaseService()
    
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
                val user = supabaseService.signIn(email, password)
                _authState.value = _authState.value.copy(
                    currentUser = user,
                    isAuthenticated = true,
                    isLoading = false,
                    error = null
                )
            } catch (e: Exception) {
                _authState.value = _authState.value.copy(
                    isLoading = false,
                    error = e.message ?: "Authentication failed"
                )
            }
        }
    }
    
    fun signOut() {
        viewModelScope.launch {
            _authState.value = _authState.value.copy(isLoading = true)
            try {
                supabaseService.signOut()
            } catch (_: Exception) {
            }
            _authState.value = AuthState(isRestoringSession = false)
        }
    }
    
    fun clearError() {
        _authState.value = _authState.value.copy(error = null)
    }
    
    fun isValidInput(email: String, password: String): Boolean {
        return email.isNotEmpty() && email.contains("@") && password.isNotEmpty()
    }
} 