package com.example.fezer.presentation.home

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.fezer.auth.AuthRepository
import com.example.fezer.core.model.Assignment
import com.example.fezer.core.model.FezerUser
import com.example.fezer.core.model.TaskDetailed
import com.example.fezer.core.model.TaskPriority
import com.example.fezer.core.service.GamificationRepository
import com.example.fezer.core.service.TaskService
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.UUID

data class HomeUiState(
    val isLoading: Boolean = false,
    val user: FezerUser? = null,
    val assignments: List<Assignment> = emptyList(),
    val score: Int = 0,
    val error: String? = null
)

class HomeViewModel(app: Application) : AndroidViewModel(app) {

    private val authRepository = AuthRepository(app.applicationContext)
    private val taskService = TaskService(app.applicationContext)
    private val gamificationRepository = GamificationRepository(app.applicationContext)

    private val _state = MutableStateFlow(HomeUiState(isLoading = true))
    val state: StateFlow<HomeUiState> = _state.asStateFlow()

    private val dueFormatter = DateTimeFormatter.ofPattern("EEE, MMM d").withLocale(Locale.US)

    init {
        refresh()
    }

    fun refresh() {
        viewModelScope.launch {
            _state.value = HomeUiState(isLoading = true)
            runCatching {
                val currentUser = authRepository.currentSessionUser()
                val assignmentsDeferred = async {
                    if (currentUser != null) {
                        taskService.fetchActiveTasksForUser(currentUser.id).map { it.toAssignment() }
                    } else {
                        emptyList()
                    }
                }
                val scoreDeferred = async {
                    currentUser?.let { gamificationRepository.getScore(it.id) } ?: 0
                }
                val assignments = assignmentsDeferred.await()
                val score = scoreDeferred.await()
                HomeUiState(
                    isLoading = false,
                    user = currentUser,
                    assignments = assignments.sortedBy { it.whenText ?: "" },
                    score = score,
                    error = null
                )
            }.onSuccess { uiState ->
                _state.value = uiState
            }.onFailure { throwable ->
                _state.value = HomeUiState(isLoading = false, user = null, assignments = emptyList(), error = throwable.message)
            }
        }
    }

    private fun TaskDetailed.toAssignment(): Assignment {
        val formattedDue = dueDate?.let { formatDueDate(it) }
        return Assignment(
            id = UUID.randomUUID(),
            projectName = projectName ?: "Unassigned project",
            address = projectLocation ?: "No location set",
            taskSummary = title,
            whenText = formattedDue,
            isNew = isOverdue,
            taskId = id,
            priority = priority
        )
    }

    private fun formatDueDate(instant: Instant): String {
        val now = Instant.now()
        val duration = Duration.between(now, instant)
        return when {
            duration.isNegative -> "Overdue"
            duration.toHours() < 24 -> "Due today"
            duration.toDays() == 1L -> "Due tomorrow"
            else -> dueFormatter.format(instant.atZone(ZoneId.systemDefault()))
        }
    }
}

