package com.example.mfc.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.example.mfc.models.User
import com.example.mfc.models.UserRole
import com.example.mfc.ui.theme.*
import coil.compose.AsyncImage
import androidx.compose.ui.layout.ContentScale
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.draw.clip

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProfileScreen(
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
    ) {
        // Top App Bar
        CenterAlignedTopAppBar(
            title = {
                Text(
                    text = "Profile",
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
        
        // Profile Content
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Top
        ) {
            // Profile Avatar
            if (user.fullAvatarUrl != null) {
                AsyncImage(
                    model = user.fullAvatarUrl,
                    contentDescription = "Avatar",
                    modifier = Modifier
                        .size(120.dp)
                        .clip(CircleShape),
                    contentScale = ContentScale.Crop
                )
            } else {
                Box(
                    modifier = Modifier
                        .size(120.dp)
                        .background(
                            color = iOSBlue,
                            shape = CircleShape
                        ),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = user.displayName.take(2).uppercase(),
                        style = MaterialTheme.typography.headlineLarge.copy(
                            fontWeight = FontWeight.Bold
                        ),
                        color = Color.White
                    )
                }
            }
            
            Spacer(modifier = Modifier.height(24.dp))
            
            Text(
                text = user.displayName,
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontWeight = FontWeight.Bold
                ),
                color = textColor
            )
            
            Text(
                text = user.email,
                style = MaterialTheme.typography.bodyLarge,
                color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel
            )
            
            Spacer(modifier = Modifier.height(16.dp))
            
            // Role Badge
            Card(
                colors = CardDefaults.cardColors(
                    containerColor = when (user.role) {
                        com.example.mfc.models.UserRole.ADMIN -> Color(0xFF8E44AD) // Purple
                        com.example.mfc.models.UserRole.EMPLOYEE -> Color(0xFFE67E22) // Orange
                        com.example.mfc.models.UserRole.CLIENT -> Color(0xFF27AE60) // Green
                    }
                ),
                shape = androidx.compose.foundation.shape.RoundedCornerShape(20.dp)
            ) {
                Text(
                    text = user.role.displayName,
                    style = MaterialTheme.typography.labelLarge.copy(
                        fontWeight = FontWeight.SemiBold
                    ),
                    color = Color.White,
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)
                )
            }
            
            Spacer(modifier = Modifier.height(32.dp))
            
            // Additional details
            if (user.phoneNumber != null) {
                Text(
                    text = "Phone: ${user.phoneNumber}",
                    style = MaterialTheme.typography.bodyLarge,
                    color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
                )
            }
            if (user.department != null) {
                Text(
                    text = "Department: ${user.department}",
                    style = MaterialTheme.typography.bodyLarge,
                    color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
                )
            }
            if (user.position != null) {
                Text(
                    text = "Position: ${user.position}",
                    style = MaterialTheme.typography.bodyLarge,
                    color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
                )
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AdminScreen(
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
    ) {
        // Top App Bar
        CenterAlignedTopAppBar(
            title = {
                Text(
                    text = "Admin Dashboard",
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
        
        // Admin Content
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Icon(
                Icons.Filled.Work,
                contentDescription = "Admin",
                tint = Color(0xFF8E44AD), // Purple
                modifier = Modifier.size(80.dp)
            )
            
            Spacer(modifier = Modifier.height(24.dp))
            
            Text(
                text = "Admin Dashboard",
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontWeight = FontWeight.Bold
                ),
                color = textColor
            )
            
            Text(
                text = "Manage your organization",
                style = MaterialTheme.typography.bodyLarge,
                color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel
            )
            
            Spacer(modifier = Modifier.height(32.dp))
            
            Text(
                text = "User management, access requests,\nand admin features coming soon!",
                style = MaterialTheme.typography.bodyLarge,
                color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
                textAlign = TextAlign.Center
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ToolsScreen(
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
    ) {
        // Top App Bar
        CenterAlignedTopAppBar(
            title = {
                Text(
                    text = "Tools",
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
        
        // Tools Content
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Icon(
                Icons.Filled.QrCode,
                contentDescription = "QR Scanner",
                tint = iOSBlue,
                modifier = Modifier.size(80.dp)
            )
            
            Spacer(modifier = Modifier.height(24.dp))
            
            Text(
                text = "Tool Scanner",
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontWeight = FontWeight.Bold
                ),
                color = textColor
            )
            
            Text(
                text = "Scan QR codes to manage tools",
                style = MaterialTheme.typography.bodyLarge,
                color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel
            )
            
            Spacer(modifier = Modifier.height(32.dp))
            
            Text(
                text = "QR code scanning and tool management\nfeatures coming soon!",
                style = MaterialTheme.typography.bodyLarge,
                color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
                textAlign = TextAlign.Center
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ClientScreen(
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
    ) {
        // Top App Bar
        CenterAlignedTopAppBar(
            title = {
                Text(
                    text = "Client Dashboard",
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
        
        // Client Content
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Icon(
                Icons.Filled.Group,
                contentDescription = "Client",
                tint = Color(0xFF27AE60), // Green
                modifier = Modifier.size(80.dp)
            )
            
            Spacer(modifier = Modifier.height(24.dp))
            
            Text(
                text = "Client Dashboard",
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontWeight = FontWeight.Bold
                ),
                color = textColor
            )
            
            Text(
                text = "View your projects and reports",
                style = MaterialTheme.typography.bodyLarge,
                color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel
            )
            
            Spacer(modifier = Modifier.height(32.dp))
            
            Text(
                text = "Project viewing and client-specific\nfeatures coming soon!",
                style = MaterialTheme.typography.bodyLarge,
                color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
                textAlign = TextAlign.Center
            )
        }
    }
} 