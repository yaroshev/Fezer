package com.example.fezer.ui

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.example.fezer.auth.User
import com.example.fezer.auth.UserRole
import com.example.fezer.clockin.ClockInManager

@Composable
fun HomeWidgetsContainer(
    user: User,
    clockInManager: ClockInManager,
    onToolsWidgetTap: () -> Unit,
    onReturnToolsTap: () -> Unit,
    onTaskWidgetTap: () -> Unit,
    modifier: Modifier = Modifier
) {
    val clockInState by clockInManager.clockInState.collectAsState()
    
    Column(
        modifier = modifier.padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        // Widgets Grid - 2x2 layout matching iOS exactly
        LazyVerticalGrid(
            columns = GridCells.Fixed(2),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            modifier = Modifier.height(260.dp)
        ) {
            when (UserRole.fromString(user.role)) {
                UserRole.EMPLOYEE -> {
                    items(4) { index ->
                        when (index) {
                            0 -> InventoryStatusWidget(
                                userRole = UserRole.fromString(user.role),
                                onReturnTap = onReturnToolsTap
                            )
                            1 -> ClockStatusWidget(
                                title = "My Clock",
                                clockInState = clockInState,
                                onClockInClick = { clockInManager.startClockInProcess() }
                            )
                            2 -> TaskWidget(onTaskWidgetTap = onTaskWidgetTap)
                            3 -> AvailabilityStatusWidget(
                                summaryText = "Available",
                                onClick = { }
                            )
                        }
                    }
                }
                UserRole.ADMIN, UserRole.DEVELOPER -> {
                    items(4) { index ->
                        when (index) {
                            0 -> ClockStatusWidget(
                                title = "My Clock",
                                clockInState = clockInState,
                                onClockInClick = { clockInManager.startClockInProcess() }
                            )
                            1 -> InventoryStatusWidget(
                                userRole = UserRole.fromString(user.role),
                                onReturnTap = onReturnToolsTap
                            )
                            2 -> TaskWidget(onTaskWidgetTap = onTaskWidgetTap)
                            3 -> AvailabilityStatusWidget(
                                summaryText = "Review",
                                onClick = { }
                            )
                        }
                    }
                }
                UserRole.CLIENT -> {
                    items(2) { index ->
                        when (index) {
                            0 -> MyProjectsWidget()
                            1 -> PlaceholderWidget(
                                title = "Billing & Contracts",
                                description = "Coming Soon"
                            )
                        }
                    }
                }
            }
        }
    }
}
