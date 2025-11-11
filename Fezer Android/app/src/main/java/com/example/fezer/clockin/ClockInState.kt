package com.example.fezer.clockin

import java.time.Instant

data class ClockInState(
    val isClockedIn: Boolean = false,
    val clockInTime: Instant? = null,
    val currentProjectName: String? = null,
    val isLoading: Boolean = false,
    val errorMessage: String? = null,
)


