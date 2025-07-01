package com.example.mfc.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.mfc.models.User
import com.example.mfc.ui.theme.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    user: User,
    modifier: Modifier = Modifier
) {
    val isDarkMode = isSystemInDarkTheme()
    val backgroundColor = if (isDarkMode) iOSSystemBackgroundDark else iOSSystemBackground
    val textColor = if (isDarkMode) iOSLabelDark else iOSLabel
    
    var notificationsEnabled by remember { mutableStateOf(true) }
    var biometricLoginEnabled by remember { mutableStateOf(true) }
    var dataUsageEnabled by remember { mutableStateOf(false) }
    
    Column(
        modifier = modifier
            .fillMaxSize()
            .background(backgroundColor)
    ) {
        // Top App Bar
        CenterAlignedTopAppBar(
            title = {
                Text(
                    text = "Settings",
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
        
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(24.dp)
        ) {
            // Account Section
            item {
                SettingsSection(title = "Account") {
                    SettingsItem(
                        title = "Email",
                        subtitle = user.email,
                        onClick = { }
                    )
                    
                    SettingsItem(
                        title = "Role",
                        subtitle = user.role.displayName,
                        onClick = { }
                    )
                }
            }
            
            // Preferences Section
            item {
                SettingsSection(title = "Preferences") {
                    SettingsSwitchItem(
                        title = "Notifications",
                        isChecked = notificationsEnabled,
                        onCheckedChange = { notificationsEnabled = it }
                    )
                    
                    SettingsSwitchItem(
                        title = "Biometric Login",
                        isChecked = biometricLoginEnabled,
                        onCheckedChange = { biometricLoginEnabled = it }
                    )
                    
                    SettingsSwitchItem(
                        title = "Data Usage",
                        isChecked = dataUsageEnabled,
                        onCheckedChange = { dataUsageEnabled = it }
                    )
                }
            }
            
            // Security Section
            item {
                SettingsSection(title = "Security") {
                    SettingsItem(
                        title = "Change Password",
                        onClick = { /* Handle change password */ }
                    )
                    
                    SettingsItem(
                        title = "Sign Out",
                        titleColor = iOSRed,
                        onClick = { /* Handle sign out */ }
                    )
                }
            }
            
            // About Section
            item {
                SettingsSection(title = "About") {
                    SettingsItem(
                        title = "Version",
                        subtitle = "1.0.0",
                        onClick = { }
                    )
                    
                    SettingsItem(
                        title = "Terms of Service",
                        onClick = { /* Open terms */ }
                    )
                    
                    SettingsItem(
                        title = "Privacy Policy",
                        onClick = { /* Open privacy policy */ }
                    )
                }
            }
        }
    }
}

@Composable
private fun SettingsSection(
    title: String,
    content: @Composable () -> Unit
) {
    val isDarkMode = isSystemInDarkTheme()
    val cardColor = if (isDarkMode) Gray800 else iOSGray6
    
    Column {
        Text(
            text = title.uppercase(),
            style = MaterialTheme.typography.labelMedium,
            color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
            modifier = Modifier.padding(horizontal = 4.dp, vertical = 8.dp)
        )
        
        Card(
            modifier = Modifier.fillMaxWidth(),
            colors = CardDefaults.cardColors(containerColor = cardColor),
            shape = RoundedCornerShape(12.dp)
        ) {
            content()
        }
    }
}

@Composable
private fun SettingsItem(
    title: String,
    subtitle: String? = null,
    titleColor: Color? = null,
    onClick: () -> Unit
) {
    val isDarkMode = isSystemInDarkTheme()
    val defaultTitleColor = if (isDarkMode) iOSLabelDark else iOSLabel
    
    Card(
        onClick = onClick,
        modifier = Modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = Color.Transparent),
        shape = RoundedCornerShape(0.dp)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = title,
                    style = MaterialTheme.typography.bodyLarge,
                    color = titleColor ?: defaultTitleColor
                )
                
                if (subtitle != null) {
                    Text(
                        text = subtitle,
                        style = MaterialTheme.typography.bodyMedium,
                        color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel
                    )
                }
            }
            
            if (subtitle == null) {
                Icon(
                    Icons.Filled.ChevronRight,
                    contentDescription = "Navigate",
                    tint = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
                    modifier = Modifier.size(20.dp)
                )
            }
        }
    }
}

@Composable
private fun SettingsSwitchItem(
    title: String,
    isChecked: Boolean,
    onCheckedChange: (Boolean) -> Unit
) {
    val isDarkMode = isSystemInDarkTheme()
    
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = title,
            style = MaterialTheme.typography.bodyLarge,
            color = if (isDarkMode) iOSLabelDark else iOSLabel,
            modifier = Modifier.weight(1f)
        )
        
        Switch(
            checked = isChecked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = Color.White,
                checkedTrackColor = iOSBlue,
                uncheckedThumbColor = Color.White,
                uncheckedTrackColor = if (isDarkMode) Gray600 else Gray300
            )
        )
    }
} 