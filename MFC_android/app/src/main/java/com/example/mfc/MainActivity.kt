package com.example.mfc

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.ime
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import androidx.lifecycle.viewmodel.compose.viewModel
import com.example.mfc.auth.AuthViewModel
import com.example.mfc.ui.navigation.MainNavigation
import com.example.mfc.ui.screens.LoginBottomSheet
import com.example.mfc.ui.screens.RequestAccessBottomSheet
import com.example.mfc.ui.screens.WelcomeScreen
import com.example.mfc.ui.theme.MFCTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        
        // Enable better keyboard handling
        WindowCompat.setDecorFitsSystemWindows(window, false)
        
        setContent {
            MFCTheme {
                MFCApp()
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MFCApp() {
    val authViewModel: AuthViewModel = viewModel()
    val isAuthenticated by authViewModel.authState.collectAsState()
    
    // Sheet states for iOS-like slide up behavior
    var showLoginSheet by remember { mutableStateOf(false) }
    var showRequestAccessSheet by remember { mutableStateOf(false) }
    
    if (isAuthenticated.isAuthenticated) {
        // Navigate to role-based main navigation
        MainNavigation(authViewModel = authViewModel)
    } else {
        // Main content with bottom sheets
        Scaffold(
            modifier = Modifier.fillMaxSize()
        ) { paddingValues ->
            WelcomeScreen(
                onLoginClick = {
                    showLoginSheet = true
                },
                onRequestAccessClick = {
                    showRequestAccessSheet = true
                }
            )
            
            // Login Bottom Sheet - slides up from bottom like iOS
            if (showLoginSheet) {
                ModalBottomSheet(
                    onDismissRequest = { showLoginSheet = false },
                    windowInsets = WindowInsets.ime,
                    dragHandle = {
                        // iOS-style drag indicator
                        Surface(
                            modifier = Modifier.padding(vertical = 8.dp),
                            color = androidx.compose.ui.graphics.Color.Gray.copy(alpha = 0.3f),
                            shape = androidx.compose.foundation.shape.RoundedCornerShape(16.dp)
                        ) {
                            androidx.compose.foundation.layout.Box(
                                modifier = Modifier
                                    .size(width = 32.dp, height = 4.dp)
                            )
                        }
                    }
                ) {
                    LoginBottomSheet(
                        onDismiss = { showLoginSheet = false },
                        authViewModel = authViewModel
                    )
                }
            }
            
            // Request Access Bottom Sheet
            if (showRequestAccessSheet) {
                ModalBottomSheet(
                    onDismissRequest = { showRequestAccessSheet = false },
                    windowInsets = WindowInsets.ime,
                    dragHandle = {
                        // iOS-style drag indicator
                        Surface(
                            modifier = Modifier.padding(vertical = 8.dp),
                            color = androidx.compose.ui.graphics.Color.Gray.copy(alpha = 0.3f),
                            shape = androidx.compose.foundation.shape.RoundedCornerShape(16.dp)
                        ) {
                            androidx.compose.foundation.layout.Box(
                                modifier = Modifier
                                    .size(width = 32.dp, height = 4.dp)
                            )
                        }
                    }
                ) {
                    RequestAccessBottomSheet(
                        onDismiss = { showRequestAccessSheet = false }
                    )
                }
            }
        }
    }
} 