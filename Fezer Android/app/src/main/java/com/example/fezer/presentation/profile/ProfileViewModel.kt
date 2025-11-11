package com.example.fezer.presentation.profile

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.fezer.auth.AuthRepository
import com.example.fezer.core.model.FezerUser
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

data class ProfileUiState(
    val isLoading: Boolean = false,
    val user: FezerUser? = null,
    val error: String? = null
)

class ProfileViewModel(app: Application) : AndroidViewModel(app) {

    private val authRepository = AuthRepository(app.applicationContext)

    private val _state = MutableStateFlow(ProfileUiState(isLoading = true))
    val state: StateFlow<ProfileUiState> = _state.asStateFlow()

    init {
        refresh()
    }

    fun refresh() {
        viewModelScope.launch {
            _state.value = ProfileUiState(isLoading = true)
            runCatching {
                authRepository.currentSessionUser()
            }.onSuccess { user ->
                _state.value = ProfileUiState(isLoading = false, user = user)
            }.onFailure { throwable ->
                _state.value = ProfileUiState(isLoading = false, user = null, error = throwable.message)
            }
        }
    }
}


