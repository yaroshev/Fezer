package com.example.fezer.clockin

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.fezer.auth.AuthRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.time.Instant

data class ClockInUiState(
    val isLoading: Boolean = false,
    val error: String? = null,
    val active: Boolean = false,
)

class ClockInViewModel(app: Application) : AndroidViewModel(app) {
    private val repo = ClockInRepository(app.applicationContext)
    private val auth = AuthRepository(app.applicationContext)

    private val _state = MutableStateFlow(ClockInUiState())
    val state: StateFlow<ClockInUiState> = _state.asStateFlow()

    fun clockIn(projectId: String, isEquipped: Boolean, photoUrl: String?) {
        viewModelScope.launch {
            _state.value = _state.value.copy(isLoading = true, error = null)
            try {
                val user = auth.currentSessionUser() ?: throw IllegalStateException("Not authenticated")
                val now = Instant.now().toString()
                val id = java.util.UUID.randomUUID().toString()
                repo.createAttendance(
                    ClockInRepository.AttendanceInsert(
                        id = id,
                        userId = user.id.toString(),
                        projectId = projectId,
                        clockIn = now,
                        photoUrl = photoUrl,
                        isEquipped = isEquipped,
                        createdAt = now,
                    )
                )
                _state.value = _state.value.copy(isLoading = false, active = true)
            } catch (t: Throwable) {
                _state.value = _state.value.copy(isLoading = false, error = t.message ?: "Clock in failed")
            }
        }
    }

    fun clockOut(attendanceId: String, notes: String?, workPhotoUrls: List<String>, clockOutPhotoUrl: String?) {
        viewModelScope.launch {
            _state.value = _state.value.copy(isLoading = true, error = null)
            try {
                repo.updateAttendance(
                    attendanceId,
                    ClockInRepository.AttendanceUpdate(
                        clockOut = Instant.now().toString(),
                        clockOutPhotoUrl = clockOutPhotoUrl,
                        notes = notes,
                        workPhotos = workPhotoUrls
                    )
                )
                _state.value = _state.value.copy(isLoading = false, active = false)
            } catch (t: Throwable) {
                _state.value = _state.value.copy(isLoading = false, error = t.message ?: "Clock out failed")
            }
        }
    }
}


