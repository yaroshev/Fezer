package com.example.fezer

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.tooling.preview.Preview
import androidx.lifecycle.viewmodel.compose.viewModel
import com.example.fezer.ui.FezerTheme
import com.example.fezer.ui.WelcomeScreen
import com.example.fezer.ui.RootScaffold
import com.example.fezer.ui.Tab
import com.example.fezer.ui.HomeScreen
import com.example.fezer.ui.login.LoginBottomSheet
import com.example.fezer.ui.login.LoginScreen
import com.example.fezer.ui.login.LoginViewModel
import com.example.fezer.clockin.ClockInScreen
import com.example.fezer.clockin.ClockInViewModel
import com.example.fezer.tools.ToolLoggingScreen
import com.example.fezer.tools.ToolLoggingViewModel
import com.example.fezer.ui.TopBar
 

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            FezerTheme {
                Surface(color = MaterialTheme.colorScheme.background) {
                    val loginViewModel: LoginViewModel = viewModel()
                    var showLogin by remember { mutableStateOf(false) }

                    LaunchedEffect(Unit) {
                        loginViewModel.tryRestoreSession()
                    }

                    val state by loginViewModel.state.collectAsState()

                    if (state.user == null) {
                        WelcomeScreen(
                            onLogin = { showLogin = true },
                            onSignUp = { /* TODO: implement onboarding */ }
                        )

                        LoginBottomSheet(
                            visible = showLogin,
                            onDismiss = { showLogin = false },
                            onLogin = { email, password ->
                                loginViewModel.updateEmail(email)
                                loginViewModel.updatePassword(password)
                                loginViewModel.signIn()
                            },
                            isLoading = state.isLoading,
                            error = state.error
                        )
                    } else {
                        TopBar(onSignOut = {
                            loginViewModel.signOut()
                        })
                        RootScaffold(topBar = { }) { tab ->
                            when (tab) {
                                Tab.Home -> {
                                    HomeScreen(onClockIn = { /* navigate to Clock tab */ })
                                }
                                Tab.Clock -> {
                                    val vm: ClockInViewModel = viewModel()
                                    ClockInScreen(onBack = { /* no-op */ }, viewModel = vm)
                                }
                                Tab.Tools -> {
                                    val vm: ToolLoggingViewModel = viewModel()
                                    ToolLoggingScreen(onBack = { /* no-op */ }, viewModel = vm)
                                }
                            }
                        }
                    }

                    // Hide login sheet if user is authenticated
                    LaunchedEffect(state.user) {
                        if (state.user != null) {
                            showLogin = false
                        }
                    }
                }
            }
        }
    }
}

@Preview
@Composable
fun PreviewBoot() {
    FezerTheme {
        Surface(color = MaterialTheme.colorScheme.background) {
            WelcomeScreen(onLogin = {}, onSignUp = {})
        }
    }
}


