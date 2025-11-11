package com.example.fezer.presentation.manage

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.fezer.core.model.Project
import com.example.fezer.core.service.ProjectService
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

data class ProjectsUiState(
    val isLoading: Boolean = false,
    val projects: List<Project> = emptyList(),
    val error: String? = null,
)

class ManageProjectsViewModel(app: Application) : AndroidViewModel(app) {
    private val service = ProjectService(app.applicationContext)

    private val _state = MutableStateFlow(ProjectsUiState(isLoading = true))
    val state: StateFlow<ProjectsUiState> = _state.asStateFlow()

    init {
        refresh()
    }

    fun refresh() {
        viewModelScope.launch {
            _state.value = _state.value.copy(isLoading = true, error = null)
            runCatching {
                service.fetchProjects(includeInactive = false)
            }.onSuccess { projects ->
                _state.value = ProjectsUiState(isLoading = false, projects = projects)
            }.onFailure { throwable ->
                _state.value = ProjectsUiState(isLoading = false, projects = emptyList(), error = throwable.message)
            }
        }
    }
}


