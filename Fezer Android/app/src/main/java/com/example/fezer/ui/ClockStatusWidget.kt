package com.example.fezer.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccessTime
import androidx.compose.material.icons.outlined.AccessTime
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import java.time.Duration
import java.time.Instant
import java.time.format.DateTimeFormatter

data class ClockInState(
    val isClockedIn: Boolean = false,
    val clockInTime: Instant? = null,
    val currentProjectName: String? = null,
    val isLoading: Boolean = false
)

@Composable
fun ClockStatusWidget(
    title: String = "My Clock",
    clockInState: ClockInState,
    onClockInClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    var currentTime by remember { mutableStateOf(Instant.now()) }
    
    // Update timer every second
    LaunchedEffect(clockInState.isClockedIn) {
        if (clockInState.isClockedIn) {
            while (true) {
                currentTime = Instant.now()
                delay(1000)
            }
        }
    }
    
    Card(
        modifier = modifier
            .fillMaxWidth()
            .height(120.dp)
            .shadow(
                elevation = 4.dp,
                spotColor = Color.Black.copy(alpha = 0.1f),
                shape = RoundedCornerShape(16.dp)
            )
            .clickable(enabled = !clockInState.isClockedIn && !clockInState.isLoading) {
                onClockInClick()
            },
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.surface
        )
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            // Header
            Row(
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    imageVector = if (clockInState.isClockedIn) Icons.Filled.AccessTime else Icons.Outlined.AccessTime,
                    contentDescription = null,
                    tint = if (clockInState.isClockedIn) Color(0xFF4CAF50) else Color.Gray,
                    modifier = Modifier.size(24.dp)
                )
                
                Spacer(modifier = Modifier.width(8.dp))
                
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleMedium.copy(
                        fontWeight = FontWeight.SemiBold
                    )
                )
                
                Spacer(modifier = Modifier.weight(1f))
            }
            
            // Content
            Column(
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (clockInState.isClockedIn) {
                    // Show live timer
                    val timeWorked = calculateTimeWorked(clockInState.clockInTime, currentTime)
                    Text(
                        text = timeWorked,
                        style = MaterialTheme.typography.titleLarge.copy(
                            fontWeight = FontWeight.Bold,
                            color = Color(0xFF4CAF50)
                        )
                    )
                    
                    // Show current project if available
                    clockInState.currentProjectName?.let { projectName ->
                        Text(
                            text = projectName,
                            style = MaterialTheme.typography.bodySmall.copy(
                                fontWeight = FontWeight.Medium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            ),
                            maxLines = 1
                        )
                    }
                } else {
                    Text(
                        text = "Not Clocked In",
                        style = MaterialTheme.typography.bodyMedium.copy(
                            fontWeight = FontWeight.Medium,
                            color = Color.Gray
                        )
                    )
                    
                    Text(
                        text = "Tap to clock in",
                        style = MaterialTheme.typography.bodySmall.copy(
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    )
                }
            }
        }
    }
}

private fun calculateTimeWorked(startTime: Instant?, currentTime: Instant): String {
    if (startTime == null) return "00:00:00"
    
    val duration = Duration.between(startTime, currentTime)
    val absSeconds = kotlin.math.abs(duration.seconds)
    val hours = absSeconds / 3600
    val minutes = (absSeconds % 3600) / 60
    val seconds = absSeconds % 60
    
    return String.format("%02d:%02d:%02d", hours, minutes, seconds)
}
