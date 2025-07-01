package com.example.mfc.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.example.mfc.models.User
import com.example.mfc.models.UserRole
import com.example.mfc.ui.theme.*
import java.util.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(
    user: User,
    modifier: Modifier = Modifier
) {
    val isDarkMode = isSystemInDarkTheme()
    val backgroundColor = if (isDarkMode) iOSSystemBackgroundDark else iOSSystemBackground
    val textColor = if (isDarkMode) iOSLabelDark else iOSLabel
    
    Column(
        modifier = modifier
            .fillMaxSize()
            .background(backgroundColor)
            .verticalScroll(rememberScrollState())
    ) {
        // Top App Bar
        CenterAlignedTopAppBar(
            title = {
                Text(
                    text = "Welcome, ${user.displayName}",
                    style = MaterialTheme.typography.headlineMedium.copy(
                        fontWeight = FontWeight.Bold
                    ),
                    color = textColor
                )
            },
            colors = TopAppBarDefaults.centerAlignedTopAppBarColors(
                containerColor = backgroundColor
            )
        )
        
        // Widgets Section
        HomeWidgetsSection(
            user = user,
            modifier = Modifier.padding(horizontal = 20.dp, vertical = 20.dp)
        )
        
        Spacer(modifier = Modifier.weight(1f))
        
        // Clock In/Out Controls Section
        ClockInOutSection(
            user = user,
            modifier = Modifier.padding(horizontal = 20.dp, vertical = 20.dp)
        )
    }
}

@Composable
private fun HomeWidgetsSection(
    user: User,
    modifier: Modifier = Modifier
) {
    val isDarkMode = isSystemInDarkTheme()
    val cardColor = if (isDarkMode) Gray800 else iOSGray6
    
    Column(
        modifier = modifier,
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        // Quick Actions Row
        Row(
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            // Tools Widget
            HomeWidgetCard(
                title = "Tools",
                subtitle = "Scan & Manage",
                icon = Icons.Filled.QrCode,
                backgroundColor = iOSBlue,
                modifier = Modifier.weight(1f),
                onClick = { /* Navigate to tools */ }
            )
            
            // Tasks Widget
            HomeWidgetCard(
                title = "Tasks",
                subtitle = "View Active",
                icon = Icons.Filled.Assignment,
                backgroundColor = Color(0xFF34C759), // iOS Green
                modifier = Modifier.weight(1f),
                onClick = { /* Show task management */ }
            )
        }
        
        // Status Card
        Card(
            modifier = Modifier.fillMaxWidth(),
            colors = CardDefaults.cardColors(containerColor = cardColor),
            shape = RoundedCornerShape(16.dp)
        ) {
            Column(
                modifier = Modifier.padding(20.dp)
            ) {
                Text(
                    text = "Today's Status",
                    style = MaterialTheme.typography.titleMedium.copy(
                        fontWeight = FontWeight.SemiBold
                    ),
                    color = if (isDarkMode) iOSLabelDark else iOSLabel
                )
                
                Spacer(modifier = Modifier.height(12.dp))
                
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    StatusItem(
                        label = "Hours",
                        value = "0:00",
                        icon = Icons.Filled.Schedule
                    )
                    StatusItem(
                        label = "Tools",
                        value = "0",
                        icon = Icons.Filled.Build
                    )
                    StatusItem(
                        label = "Tasks",
                        value = "0",
                        icon = Icons.Filled.CheckCircle
                    )
                }
            }
        }
    }
}

@Composable
private fun HomeWidgetCard(
    title: String,
    subtitle: String,
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    backgroundColor: Color,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    Card(
        onClick = onClick,
        modifier = modifier
            .height(100.dp)
            .shadow(
                elevation = 4.dp,
                shape = RoundedCornerShape(16.dp),
                ambientColor = Color.Black.copy(alpha = 0.1f),
                spotColor = Color.Black.copy(alpha = 0.1f)
            ),
        colors = CardDefaults.cardColors(containerColor = backgroundColor),
        shape = RoundedCornerShape(16.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(16.dp),
            verticalArrangement = Arrangement.SpaceBetween
        ) {
            Icon(
                icon,
                contentDescription = title,
                tint = Color.White,
                modifier = Modifier.size(24.dp)
            )
            
            Column {
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleSmall.copy(
                        fontWeight = FontWeight.SemiBold
                    ),
                    color = Color.White
                )
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = Color.White.copy(alpha = 0.8f)
                )
            }
        }
    }
}

@Composable
private fun StatusItem(
    label: String,
    value: String,
    icon: androidx.compose.ui.graphics.vector.ImageVector
) {
    val isDarkMode = isSystemInDarkTheme()
    
    Column(
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Icon(
            icon,
            contentDescription = label,
            tint = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
            modifier = Modifier.size(20.dp)
        )
        
        Spacer(modifier = Modifier.height(4.dp))
        
        Text(
            text = value,
            style = MaterialTheme.typography.titleMedium.copy(
                fontWeight = FontWeight.SemiBold
            ),
            color = if (isDarkMode) iOSLabelDark else iOSLabel
        )
        
        Text(
            text = label,
            style = MaterialTheme.typography.bodySmall,
            color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel
        )
    }
}

@Composable
private fun ClockInOutSection(
    user: User,
    modifier: Modifier = Modifier
) {
    val isDarkMode = isSystemInDarkTheme()
    val cardColor = if (isDarkMode) Gray800 else iOSGray6
    var isClockedIn by remember { mutableStateOf(false) }
    
    Card(
        modifier = modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = cardColor),
        shape = RoundedCornerShape(16.dp)
    ) {
        Column(
            modifier = Modifier.padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Text(
                text = if (isClockedIn) "Currently Working" else "Ready to Work",
                style = MaterialTheme.typography.titleLarge.copy(
                    fontWeight = FontWeight.SemiBold
                ),
                color = if (isDarkMode) iOSLabelDark else iOSLabel
            )
            
            if (isClockedIn) {
                Text(
                    text = "Started at 9:00 AM",
                    style = MaterialTheme.typography.bodyMedium,
                    color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel
                )
            }
            
            Spacer(modifier = Modifier.height(20.dp))
            
            Button(
                onClick = { isClockedIn = !isClockedIn },
                modifier = Modifier
                    .fillMaxWidth()
                    .height(56.dp)
                    .shadow(
                        elevation = 5.dp,
                        shape = RoundedCornerShape(15.dp),
                        ambientColor = Color.Black.copy(alpha = 0.1f),
                        spotColor = Color.Black.copy(alpha = 0.1f)
                    ),
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (isClockedIn) Color(0xFFFF3B30) else iOSBlue, // iOS Red or Blue
                    contentColor = Color.White
                ),
                shape = RoundedCornerShape(15.dp)
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Icon(
                        if (isClockedIn) Icons.Filled.Stop else Icons.Filled.PlayArrow,
                        contentDescription = if (isClockedIn) "Clock Out" else "Clock In"
                    )
                    Text(
                        text = if (isClockedIn) "Clock Out" else "Clock In",
                        style = MaterialTheme.typography.titleLarge.copy(
                            fontWeight = FontWeight.SemiBold
                        )
                    )
                }
            }
        }
    }
}

@Preview(showBackground = true)
@Composable
fun HomeScreenPreview() {
    MFCTheme {
        HomeScreen(
            user = User(
                id = UUID.randomUUID().toString(),
                email = "john@example.com",
                firstName = "John",
                lastName = "Doe",
                role = UserRole.EMPLOYEE
            )
        )
    }
} 