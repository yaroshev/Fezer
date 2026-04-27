package me.fezer.ui.inventory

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
import java.util.UUID

data class AddSupplyUiState(
    val isSaving: Boolean = false,
    val error: String? = null,
)

class AddSupplyViewModel : ViewModel() {
    private val _state = MutableStateFlow(AddSupplyUiState())
    val state: StateFlow<AddSupplyUiState> = _state.asStateFlow()

    fun create(
        name: String,
        quantity: Int = 1,
        unit: String? = null,
        purchasePrice: Double? = null,
        onSuccess: (Supply) -> Unit,
    ) {
        viewModelScope.launch {
            _state.update { it.copy(isSaving = true, error = null) }
            val supply = Supply(
                id = UUID.randomUUID().toString(),
                name = name,
                status = "available",
                quantity = quantity,
                unit = unit,
                purchasePrice = purchasePrice,
            )
            val createdBy = AuthManager.state.value.currentUser?.id
            DataModule.supplyRepository.add(supply, createdBy)
                .onSuccess { created ->
                    _state.update { it.copy(isSaving = false, error = null) }
                    onSuccess(created)
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isSaving = false,
                            error = e.message ?: "Failed to add supply",
                        )
                    }
                }
        }
    }
}
