package me.fezer.ui.inventory

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import me.fezer.core.DataModule
import me.fezer.core.model.Tool
import java.util.UUID

data class AddToolUiState(
    val isSaving: Boolean = false,
    val error: String? = null,
)

class AddToolViewModel : ViewModel() {
    private val _state = MutableStateFlow(AddToolUiState())
    val state: StateFlow<AddToolUiState> = _state.asStateFlow()

    fun create(
        name: String,
        serialNumber: String? = null,
        purchasePrice: Double? = null,
        onSuccess: (Tool) -> Unit,
    ) {
        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            val tool = Tool(
                id = UUID.randomUUID().toString(),
                name = name,
                status = "available",
                serialNumber = serialNumber,
                purchasePrice = purchasePrice,
            )
            DataModule.toolRepository.create(tool)
                .onSuccess { created ->
                    _state.update { it.copy(isSaving = false, error = null) }
                    onSuccess(created)
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isSaving = false,
                            error = e.message ?: "Failed to add tool",
                        )
                    }
                }
        }
    }
}
