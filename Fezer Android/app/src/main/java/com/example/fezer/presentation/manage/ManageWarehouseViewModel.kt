package com.example.fezer.presentation.manage

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.fezer.core.model.Tool
import com.example.fezer.core.service.ToolService
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

data class WarehouseUiState(
    val isLoading: Boolean = false,
    val availableTools: List<Tool> = emptyList(),
    val error: String? = null
)

class ManageWarehouseViewModel(app: Application) : AndroidViewModel(app) {

    private val service = ToolService(app.applicationContext)

    private val _state = MutableStateFlow(WarehouseUiState(isLoading = true))
    val state: StateFlow<WarehouseUiState> = _state.asStateFlow()

    init {
        refresh()
    }

    fun refresh() {
        viewModelScope.launch {
            _state.value = _state.value.copy(isLoading = true, error = null)
            runCatching {
                service.fetchAvailableTools()
            }.onSuccess { tools ->
                _state.value = WarehouseUiState(isLoading = false, availableTools = tools)
            }.onFailure { throwable ->
                _state.value = WarehouseUiState(isLoading = false, availableTools = emptyList(), error = throwable.message)
            }
        }
    }
}


