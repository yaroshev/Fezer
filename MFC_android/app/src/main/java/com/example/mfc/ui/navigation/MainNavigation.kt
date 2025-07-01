package com.example.mfc.ui.navigation

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.mfc.auth.AuthViewModel
import com.example.mfc.models.User
import com.example.mfc.models.UserRole
import com.example.mfc.ui.screens.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MainNavigation(
    authViewModel: AuthViewModel
) {
    val authState by authViewModel.authState.collectAsStateWithLifecycle()
    val currentUser = authState.currentUser
    
    if (currentUser != null) {
        val navigationItems = getNavigationItemsForRole(currentUser.role)
        var selectedTab by remember { mutableIntStateOf(0) }
        
        Scaffold(
            bottomBar = {
                NavigationBar {
                    navigationItems.forEachIndexed { index, item ->
                        NavigationBarItem(
                            icon = { 
                                Icon(
                                    item.icon, 
                                    contentDescription = item.label,
                                    tint = if (selectedTab == index) {
                                        MaterialTheme.colorScheme.primary
                                    } else {
                                        MaterialTheme.colorScheme.onSurfaceVariant
                                    }
                                ) 
                            },
                            label = { 
                                Text(
                                    item.label,
                                    color = if (selectedTab == index) {
                                        MaterialTheme.colorScheme.primary
                                    } else {
                                        MaterialTheme.colorScheme.onSurfaceVariant
                                    }
                                ) 
                            },
                            selected = selectedTab == index,
                            onClick = { selectedTab = index }
                        )
                    }
                }
            }
        ) { paddingValues ->
            // Content based on selected tab and user role
            when (currentUser.role) {
                UserRole.ADMIN -> AdminTabContent(
                    selectedTab = selectedTab,
                    user = currentUser,
                    modifier = Modifier.padding(paddingValues)
                )
                UserRole.EMPLOYEE -> EmployeeTabContent(
                    selectedTab = selectedTab,
                    user = currentUser,
                    modifier = Modifier.padding(paddingValues)
                )
                UserRole.CLIENT -> ClientTabContent(
                    selectedTab = selectedTab,
                    user = currentUser,
                    modifier = Modifier.padding(paddingValues)
                )
            }
        }
    }
}

@Composable
private fun AdminTabContent(
    selectedTab: Int,
    user: User,
    modifier: Modifier = Modifier
) {
    when (selectedTab) {
        0 -> HomeScreen(user = user, modifier = modifier)
        1 -> AdminScreen(user = user, modifier = modifier)
        2 -> SettingsScreen(user = user, modifier = modifier)
        3 -> ProfileScreen(user = user, modifier = modifier)
    }
}

@Composable
private fun EmployeeTabContent(
    selectedTab: Int,
    user: User,
    modifier: Modifier = Modifier
) {
    when (selectedTab) {
        0 -> HomeScreen(user = user, modifier = modifier)
        1 -> ToolsScreen(user = user, modifier = modifier)
        2 -> SettingsScreen(user = user, modifier = modifier)
        3 -> ProfileScreen(user = user, modifier = modifier)
    }
}

@Composable
private fun ClientTabContent(
    selectedTab: Int,
    user: User,
    modifier: Modifier = Modifier
) {
    when (selectedTab) {
        0 -> HomeScreen(user = user, modifier = modifier)
        1 -> ClientScreen(user = user, modifier = modifier)
        2 -> SettingsScreen(user = user, modifier = modifier)
        3 -> ProfileScreen(user = user, modifier = modifier)
    }
}

private fun getNavigationItemsForRole(role: UserRole): List<NavigationItem> {
    return when (role) {
        UserRole.ADMIN -> listOf(
            NavigationItem("Home", Icons.Filled.Home),
            NavigationItem("Admin", Icons.Filled.Work),
            NavigationItem("Settings", Icons.Filled.Settings),
            NavigationItem("Profile", Icons.Filled.Person)
        )
        UserRole.EMPLOYEE -> listOf(
            NavigationItem("Home", Icons.Filled.Home),
            NavigationItem("Tools", Icons.Filled.QrCode),
            NavigationItem("Settings", Icons.Filled.Settings),
            NavigationItem("Profile", Icons.Filled.Person)
        )
        UserRole.CLIENT -> listOf(
            NavigationItem("Home", Icons.Filled.Home),
            NavigationItem("Client", Icons.Filled.Group),
            NavigationItem("Settings", Icons.Filled.Settings),
            NavigationItem("Profile", Icons.Filled.Person)
        )
    }
}

data class NavigationItem(
    val label: String,
    val icon: ImageVector
) 