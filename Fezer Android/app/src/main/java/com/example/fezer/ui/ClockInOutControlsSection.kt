package com.example.fezer.ui

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.fezer.clockin.ClockInManager
import com.example.fezer.auth.User

@Composable
fun ClockInOutControlsSection(
    user: User,
    clockInManager: ClockInManager,
    onReturnToolsTap: () -> Unit,
    modifier: Modifier = Modifier
) {
    val clockInState by clockInManager.clockInState.collectAsState()
    
    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        // Main Action Buttons Row
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp),
            horizontalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // Clock In/Out Button
            OutlinedButton(
                onClick = {
                    if (clockInState.isClockedIn) {
                        clockInManager.startClockOutProcess()
                    } else {
                        clockInManager.startClockInProcess()
                    }
                },
                modifier = Modifier
                    .weight(1f)
                    .height(50.dp),
                shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.outlinedButtonColors(
                    contentColor = if (clockInState.isClockedIn) Color.Red else Color.Green
                ),
                border = androidx.compose.foundation.BorderStroke(
                    width = 2.dp,
                    color = if (clockInState.isClockedIn) Color.Red else Color.Green
                )
            ) {
                Text(
                    text = if (clockInState.isClockedIn) "Clock Out" else "Clock In",
                    style = MaterialTheme.typography.titleMedium.copy(
                        fontWeight = FontWeight.SemiBold
                    )
                )
            }
            
            // History Button
            OutlinedButton(
                onClick = {
                    // TODO: Show history
                },
                modifier = Modifier
                    .size(50.dp),
                shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.outlinedButtonColors(
                    contentColor = Color.Blue
                ),
                border = androidx.compose.foundation.BorderStroke(
                    width = 2.dp,
                    color = Color.Blue
                ),
                contentPadding = PaddingValues(0.dp)
            ) {
                Icon(
                    imageVector = Icons.Default.History,
                    contentDescription = "History",
                    modifier = Modifier.size(24.dp)
                )
            }
        }
        
        // Switch Project Button (shown when clocked in)
        if (clockInState.isClockedIn) {
            OutlinedButton(
                onClick = {
                    // TODO: Show switch project
                },
                modifier = Modifier
                    .fillMaxWidth()
                    .height(44.dp)
                    .padding(horizontal = 16.dp),
                shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.outlinedButtonColors(
                    contentColor = Color(0xFFFF9800) // Orange
                ),
                border = androidx.compose.foundation.BorderStroke(
                    width = 2.dp,
                    color = Color(0xFFFF9800)
                )
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "Switch Project",
                        style = MaterialTheme.typography.bodyMedium.copy(
                            fontWeight = FontWeight.Medium
                        )
                    )
                    
                    Icon(
                        imageVector = Icons.Default.KeyboardArrowDown,
                        contentDescription = "Switch",
                        modifier = Modifier.size(16.dp)
                    )
                }
            }
        }
    }
}
