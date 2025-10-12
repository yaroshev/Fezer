package com.example.fezer.clockin

import android.app.Application
import android.content.Context
import androidx.lifecycle.viewModelScope
import com.example.fezer.auth.AuthRepository
import com.example.fezer.ui.ClockInState
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.format.DateTimeFormatter

class ClockInManager private constructor(private val context: Context) {
    companion object {
        @Volatile
        private var INSTANCE: ClockInManager? = null
        
        fun getInstance(context: Context): ClockInManager {
            return INSTANCE ?: synchronized(this) {
                INSTANCE ?: ClockInManager(context.applicationContext).also { INSTANCE = it }
            }
        }
    }
    
    private val scope = CoroutineScope(Dispatchers.Main + SupervisorJob())
    private val repository = ClockInRepository(context)
    private val authRepository = AuthRepository(context)
    
    private val _clockInState = MutableStateFlow(ClockInState())
    val clockInState: StateFlow<ClockInState> = _clockInState.asStateFlow()
    
    private val _projects = MutableStateFlow<List<ClockInRepository.Project>>(emptyList())
    val projects: StateFlow<List<ClockInRepository.Project>> = _projects.asStateFlow()
    private val _projectsLoading = MutableStateFlow(false)
    val projectsLoading: StateFlow<Boolean> = _projectsLoading.asStateFlow()
    
    private val _showClockInFlow = MutableStateFlow(false)
    val showClockInFlow: StateFlow<Boolean> = _showClockInFlow.asStateFlow()
    
    private val _showClockOutFlow = MutableStateFlow(false)
    val showClockOutFlow: StateFlow<Boolean> = _showClockOutFlow.asStateFlow()
    
    private var currentSession: ClockInRepository.AttendanceSession? = null
    
    init {
        // Check for active session on initialization
        scope.launch {
            checkForActiveSession()
            loadProjects()
        }
    }
    
    private suspend fun checkForActiveSession() {
        try {
            val user = authRepository.currentSessionUser() ?: return
            
            // Fetch user's sessions and look for active ones (clock_out is null)
            val sessions = repository.fetchUserSessions(user.id)
            val activeSession = sessions.firstOrNull { it.clockOut == null }
            
            if (activeSession != null) {
                // Found active session, restore state
                currentSession = activeSession
                val project = _projects.value.find { it.id == activeSession.projectId }
                
                _clockInState.value = ClockInState(
                    isClockedIn = true,
                    clockInTime = Instant.parse(activeSession.clockIn),
                    currentProjectName = project?.name,
                    isLoading = false
                )
            } else {
                // No active session
                _clockInState.value = ClockInState(
                    isClockedIn = false,
                    clockInTime = null,
                    currentProjectName = null,
                    isLoading = false
                )
            }
        } catch (e: Exception) {
            // Handle error silently or log
            _clockInState.value = ClockInState(
                isClockedIn = false,
                clockInTime = null,
                currentProjectName = null,
                isLoading = false
            )
        }
    }
    
    private suspend fun loadProjects() {
        try {
            _projectsLoading.value = true
            val projectList = repository.fetchProjects()
            _projects.value = projectList
            
            // Update current project name if we have an active session
            currentSession?.let { session ->
                val project = projectList.find { it.id == session.projectId }
                if (project != null) {
                    _clockInState.value = _clockInState.value.copy(
                        currentProjectName = project.name
                    )
                }
            }
        } catch (e: Exception) {
            // Handle error
        } finally {
            _projectsLoading.value = false
        }
    }

    fun refreshProjects() {
        scope.launch {
            loadProjects()
        }
    }
    
    fun startClockInProcess() {
        _showClockInFlow.value = true
    }
    
    fun startClockOutProcess() {
        _showClockOutFlow.value = true
    }
    
    fun dismissClockInFlow() {
        _showClockInFlow.value = false
    }
    
    fun dismissClockOutFlow() {
        _showClockOutFlow.value = false
    }
    
    fun clockIn(projectId: String, isEquipped: Boolean, photoUrl: String?) {
        scope.launch {
            _clockInState.value = _clockInState.value.copy(isLoading = true)
            
            try {
                val user = authRepository.currentSessionUser() 
                    ?: throw IllegalStateException("Not authenticated")
                val now = Instant.now().toString()
                val sessionId = java.util.UUID.randomUUID().toString()
                
                val session = ClockInRepository.AttendanceSession(
                    id = sessionId,
                    userId = user.id,
                    projectId = projectId,
                    clockIn = now,
                    clockOut = null,
                    photoUrl = photoUrl,
                    clockOutPhotoUrl = null,
                    isEquipped = isEquipped,
                    notes = null,
                    workPhotos = null,
                    createdAt = now
                )
                
                repository.createAttendance(
                    ClockInRepository.AttendanceInsert(
                        id = sessionId,
                        userId = user.id,
                        projectId = projectId,
                        clockIn = now,
                        photoUrl = photoUrl,
                        isEquipped = isEquipped,
                        createdAt = now
                    )
                )
                
                currentSession = session
                val project = _projects.value.find { it.id == projectId }
                
                _clockInState.value = ClockInState(
                    isClockedIn = true,
                    clockInTime = Instant.parse(now),
                    currentProjectName = project?.name,
                    isLoading = false
                )
                
                _showClockInFlow.value = false
                
            } catch (e: Exception) {
                _clockInState.value = _clockInState.value.copy(
                    isLoading = false
                )
                // Handle error
            }
        }
    }
    
    fun clockOut(notes: String?, workPhotoUrls: List<String>, clockOutPhotoUrl: String?) {
        scope.launch {
            val session = currentSession ?: return@launch
            
            _clockInState.value = _clockInState.value.copy(isLoading = true)
            
            try {
                repository.updateAttendance(
                    session.id,
                    ClockInRepository.AttendanceUpdate(
                        clockOut = Instant.now().toString(),
                        clockOutPhotoUrl = clockOutPhotoUrl,
                        notes = notes,
                        workPhotos = workPhotoUrls
                    )
                )
                
                currentSession = null
                _clockInState.value = ClockInState(
                    isClockedIn = false,
                    clockInTime = null,
                    currentProjectName = null,
                    isLoading = false
                )
                
                _showClockOutFlow.value = false
                
            } catch (e: Exception) {
                _clockInState.value = _clockInState.value.copy(
                    isLoading = false
                )
                // Handle error
            }
        }
    }
    
    fun refreshActiveSession() {
        scope.launch {
            checkForActiveSession()
        }
    }
}
