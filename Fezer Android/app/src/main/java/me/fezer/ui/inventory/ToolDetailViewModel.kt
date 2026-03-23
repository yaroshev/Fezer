package me.fezer.ui.inventory

import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import me.fezer.core.DataModule
import me.fezer.core.model.ItemStatus
import me.fezer.core.model.Tool
import me.fezer.core.model.ToolLog

data class ToolDetailUiState(
    val tool: Tool? = null,
    val isLoading: Boolean = false,
    val isSaving: Boolean = false,
    val error: String? = null,
    val editedName: String = "",
    val editedSerialNumber: String = "",
    val editedPriceText: String = "",
    val logs: List<ToolLog> = emptyList(),
    val logsLoading: Boolean = false,
) {
    val hasChanges: Boolean
        get() = tool != null && (
            editedName != (tool.name) ||
            editedSerialNumber != (tool.serialNumber ?: "") ||
            editedPriceText != (tool.purchasePrice?.let { "%.2f".format(it) } ?: "")
        )
}

class ToolDetailViewModel(
    savedStateHandle: SavedStateHandle,
) : ViewModel() {
    private val toolId: String = savedStateHandle.get<String>("toolId") ?: ""

    private val _state = MutableStateFlow(ToolDetailUiState())
    val state: StateFlow<ToolDetailUiState> = _state.asStateFlow()

    init {
        loadTool()
    }

    fun loadTool() {
        if (toolId.isBlank()) return
        viewModelScope.launch {
            _state.update { it.copy(isLoading = true, error = null) }
            DataModule.toolRepository.fetchById(toolId)
                .onSuccess { tool ->
                    val t = tool ?: return@onSuccess
                    _state.update {
                        it.copy(
                            tool = t,
                            isLoading = false,
                            error = null,
                            editedName = t.name,
                            editedSerialNumber = t.serialNumber ?: "",
                            editedPriceText = t.purchasePrice?.let { "%.2f".format(it) } ?: "",
                        )
                    }
                    loadLogs()
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isLoading = false,
                            error = e.message ?: "Failed to load tool",
                        )
                    }
                }
        }
    }

    fun loadLogs() {
        if (toolId.isBlank()) return
        viewModelScope.launch {
            _state.update { it.copy(logsLoading = true) }
            DataModule.toolRepository.fetchToolLogs(toolId)
                .onSuccess { logs ->
                    _state.update { it.copy(logs = logs, logsLoading = false) }
                }
                .onFailure {
                    _state.update { it.copy(logsLoading = false) }
                }
        }
    }

    fun setEditedName(name: String) {
        _state.update { it.copy(editedName = name) }
    }

    fun setEditedSerialNumber(serial: String) {
        _state.update { it.copy(editedSerialNumber = serial) }
    }

    fun setEditedPriceText(text: String) {
        _state.update { it.copy(editedPriceText = text) }
    }

    fun save(onSuccess: () -> Unit) {
        val t = _state.value.tool ?: return
        val name = _state.value.editedName.trim()
        if (name.isEmpty()) return

        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            val price = _state.value.editedPriceText.toDoubleOrNull()
            val updated = t.copy(
                name = name,
                serialNumber = _state.value.editedSerialNumber.ifBlank { null },
                purchasePrice = price,
            )
            DataModule.toolRepository.update(updated)
                .onSuccess { saved ->
                    _state.update {
                        it.copy(
                            tool = saved,
                            isSaving = false,
                            error = null,
                            editedName = saved.name,
                            editedSerialNumber = saved.serialNumber ?: "",
                            editedPriceText = saved.purchasePrice?.let { "%.2f".format(it) } ?: "",
                        )
                    }
                    onSuccess()
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isSaving = false,
                            error = e.message ?: "Failed to save",
                        )
                    }
                }
        }
    }

    fun updateStatus(status: ItemStatus, onSuccess: () -> Unit) {
        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            DataModule.toolRepository.updateStatus(toolId, status.raw)
                .onSuccess { updated ->
                    _state.update {
                        it.copy(
                            tool = updated ?: it.tool?.copy(status = status.raw),
                            isSaving = false,
                            error = null,
                        )
                    }
                    loadLogs()
                    onSuccess()
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isSaving = false,
                            error = e.message ?: "Failed to update status",
                        )
                    }
                }
        }
    }

    fun delete(onSuccess: () -> Unit) {
        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            DataModule.toolRepository.delete(toolId)
                .onSuccess {
                    _state.update { it.copy(isSaving = false) }
                    onSuccess()
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isSaving = false,
                            error = e.message ?: "Failed to delete",
                        )
                    }
                }
        }
    }

    fun duplicate(onSuccess: (String) -> Unit) {
        val t = _state.value.tool ?: return
        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            DataModule.toolRepository.duplicate(t)
                .onSuccess { newTool ->
                    _state.update { it.copy(isSaving = false, error = null) }
                    onSuccess(newTool.id)
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isSaving = false,
                            error = e.message ?: "Failed to duplicate",
                        )
                    }
                }
        }
    }

    fun clearError() {
        _state.update { it.copy(error = null) }
    }
}
