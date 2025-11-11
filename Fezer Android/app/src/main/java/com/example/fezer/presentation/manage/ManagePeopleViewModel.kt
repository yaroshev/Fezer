package com.example.fezer.presentation.manage

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.fezer.core.model.Team
import com.example.fezer.core.service.TeamService
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

data class ManagePeopleUiState(
    val isLoading: Boolean = false,
    val teams: List<Team> = emptyList(),
    val error: String? = null
)

class ManagePeopleViewModel(app: Application) : AndroidViewModel(app) {

    private val service = TeamService(app.applicationContext)

    private val _state = MutableStateFlow(ManagePeopleUiState(isLoading = true))
    val state: StateFlow<ManagePeopleUiState> = _state.asStateFlow()

    init {
        refresh()
    }

    fun refresh() {
        viewModelScope.launch {
            _state.value = _state.value.copy(isLoading = true, error = null)
            runCatching {
                service.fetchTeams(includeInactive = false)
            }.onSuccess { teams ->
                _state.value = ManagePeopleUiState(isLoading = false, teams = teams, error = null)
            }.onFailure { throwable ->
                _state.value = ManagePeopleUiState(isLoading = false, teams = emptyList(), error = throwable.message)
            }
        }
    }
}


