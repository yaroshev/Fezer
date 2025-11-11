package com.example.fezer.tools

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.fezer.auth.AuthRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

data class ToolLogUiState(
    val isLoading: Boolean = false,
    val error: String? = null,
    val successMessage: String? = null,
)

class ToolLoggingViewModel(app: Application) : AndroidViewModel(app) {
    private val repo = ToolLoggingRepository(app.applicationContext)
    private val auth = AuthRepository(app.applicationContext)

    private val _state = MutableStateFlow(ToolLogUiState())
    val state: StateFlow<ToolLogUiState> = _state.asStateFlow()

    fun logToolAction(toolId: String, action: String, notes: String?, projectId: String?, projectName: String?) {
        viewModelScope.launch {
            _state.value = _state.value.copy(isLoading = true, error = null, successMessage = null)
            try {
                val user = auth.currentSessionUser() ?: throw IllegalStateException("Not authenticated")
                repo.addToolLog(
                    ToolLoggingRepository.ToolLogInsert(
                        toolId = toolId,
                        userId = user.id.toString(),
                        action = action,
                        notes = notes,
                        location = null,
                        projectId = projectId,
                        projectName = projectName
                    )
                )
                _state.value = _state.value.copy(isLoading = false, successMessage = "Logged $action for tool")
            } catch (t: Throwable) {
                _state.value = _state.value.copy(isLoading = false, error = t.message ?: "Failed to log tool action")
            }
        }
    }
}


