package me.fezer.ui.inventory

import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import me.fezer.auth.AuthManager
import me.fezer.core.DataModule
import me.fezer.core.model.Supply
import me.fezer.core.model.SupplyLog

data class SupplyDetailUiState(
    val supply: Supply? = null,
    val isLoading: Boolean = false,
    val isSaving: Boolean = false,
    val error: String? = null,
    val editedName: String = "",
    val editedCategory: String = "",
    val editedQuantityText: String = "",
    val editedUnit: String = "",
    val editedMaxQuantityText: String = "",
    val editedPriceText: String = "",
    val logs: List<SupplyLog> = emptyList(),
    val logsLoading: Boolean = false,
) {
    val hasChanges: Boolean
        get() = supply != null && (
            editedName != supply.name ||
            editedCategory != (supply.category ?: "") ||
            editedQuantityText != supply.quantity.toString() ||
            editedUnit != (supply.unit ?: "") ||
            editedMaxQuantityText != (supply.maxQuantity?.toString() ?: "") ||
            editedPriceText != (supply.purchasePrice?.let { "%.2f".format(it) } ?: "")
        )
}

class SupplyDetailViewModel(
    savedStateHandle: SavedStateHandle,
) : ViewModel() {
    private val supplyId: String = savedStateHandle.get<String>("supplyId") ?: ""

    private val _state = MutableStateFlow(SupplyDetailUiState())
    val state: StateFlow<SupplyDetailUiState> = _state.asStateFlow()

    init {
        loadSupply()
    }

    fun loadSupply() {
        if (supplyId.isBlank()) return
        viewModelScope.launch {
            _state.update { it.copy(isLoading = true, error = null) }
            DataModule.supplyRepository.fetchById(supplyId)
                .onSuccess { supply ->
                    val s = supply ?: return@onSuccess
                    _state.update {
                        it.copy(
                            supply = s,
                            isLoading = false,
                            error = null,
                            editedName = s.name,
                            editedCategory = s.category ?: "",
                            editedQuantityText = s.quantity.toString(),
                            editedUnit = s.unit ?: "",
                            editedMaxQuantityText = s.maxQuantity?.toString() ?: "",
                            editedPriceText = s.purchasePrice?.let { "%.2f".format(it) } ?: "",
                        )
                    }
                    loadLogs()
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isLoading = false,
                            error = e.message ?: "Failed to load supply",
                        )
                    }
                }
        }
    }

    fun loadLogs() {
        if (supplyId.isBlank()) return
        viewModelScope.launch {
            _state.update { it.copy(logsLoading = true) }
            DataModule.supplyRepository.fetchLogs(supplyId)
                .onSuccess { logs ->
                    _state.update { it.copy(logs = logs, logsLoading = false) }
                }
                .onFailure {
                    _state.update { it.copy(logsLoading = false) }
                }
        }
    }

    fun setEditedName(name: String) { _state.update { it.copy(editedName = name) } }
    fun setEditedCategory(cat: String) { _state.update { it.copy(editedCategory = cat) } }
    fun setEditedQuantityText(text: String) { _state.update { it.copy(editedQuantityText = text) } }
    fun setEditedUnit(unit: String) { _state.update { it.copy(editedUnit = unit) } }
    fun setEditedMaxQuantityText(text: String) { _state.update { it.copy(editedMaxQuantityText = text) } }
    fun setEditedPriceText(text: String) { _state.update { it.copy(editedPriceText = text) } }

    fun save(onSuccess: () -> Unit) {
        val s = _state.value.supply ?: return
        val name = _state.value.editedName.trim()
        if (name.isEmpty()) return

        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            val qty = _state.value.editedQuantityText.toIntOrNull() ?: s.quantity
            val maxQty = _state.value.editedMaxQuantityText.toIntOrNull()
            val price = _state.value.editedPriceText.toDoubleOrNull()
            val updated = s.copy(
                name = name,
                category = _state.value.editedCategory.ifBlank { null },
                quantity = qty.coerceAtLeast(0),
                unit = _state.value.editedUnit.ifBlank { null },
                maxQuantity = maxQty,
                purchasePrice = price,
            )
            DataModule.supplyRepository.update(updated)
                .onSuccess { saved ->
                    _state.update {
                        it.copy(
                            supply = saved,
                            isSaving = false,
                            error = null,
                            editedName = saved.name,
                            editedCategory = saved.category ?: "",
                            editedQuantityText = saved.quantity.toString(),
                            editedUnit = saved.unit ?: "",
                            editedMaxQuantityText = saved.maxQuantity?.toString() ?: "",
                            editedPriceText = saved.purchasePrice?.let { "%.2f".format(it) } ?: "",
                        )
                    }
                    loadLogs()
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

    fun consume(amount: Int, notes: String?, onSuccess: () -> Unit) {
        val s = _state.value.supply ?: return
        val userId = AuthManager.state.value.currentUser?.id ?: return

        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            DataModule.supplyRepository.consume(s, amount, notes, userId)
                .onSuccess { updated ->
                    _state.update {
                        it.copy(
                            supply = updated,
                            isSaving = false,
                            error = null,
                            editedQuantityText = updated.quantity.toString(),
                        )
                    }
                    loadLogs()
                    onSuccess()
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isSaving = false,
                            error = e.message ?: "Failed to consume",
                        )
                    }
                }
        }
    }

    fun restock(amount: Int, notes: String?, onSuccess: () -> Unit) {
        val s = _state.value.supply ?: return
        val userId = AuthManager.state.value.currentUser?.id ?: return

        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            DataModule.supplyRepository.restock(s, amount, notes, userId)
                .onSuccess { updated ->
                    _state.update {
                        it.copy(
                            supply = updated,
                            isSaving = false,
                            error = null,
                            editedQuantityText = updated.quantity.toString(),
                            editedMaxQuantityText = updated.maxQuantity?.toString() ?: "",
                        )
                    }
                    loadLogs()
                    onSuccess()
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isSaving = false,
                            error = e.message ?: "Failed to restock",
                        )
                    }
                }
        }
    }

    fun delete(onSuccess: () -> Unit) {
        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            DataModule.supplyRepository.delete(supplyId)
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

    fun clearError() {
        _state.update { it.copy(error = null) }
    }
}
