package me.fezer.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.BottomSheetDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Surface
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.unit.dp
import androidx.compose.ui.platform.LocalContext
import androidx.browser.customtabs.CustomTabsIntent
import kotlinx.coroutines.flow.collectLatest
import me.fezer.auth.AuthManager
import me.fezer.ui.login.LoginSheet
import me.fezer.ui.login.SignUpSheet
import me.fezer.ui.login.WelcomeScreen

@Composable
@OptIn(ExperimentalMaterial3Api::class)
fun AppRoot() {
    val authState by AuthManager.state.collectAsState()
    val context = LocalContext.current

    var showLogin by remember { mutableStateOf(false) }
    var showSignUp by remember { mutableStateOf(false) }

    // OAuth opens browser; callback comes via me.fezer://auth-callback deep link (MainActivity).
    LaunchedEffect(Unit) {
        AuthManager.restoreSession()
    }

    LaunchedEffect(Unit) {
        AuthManager.oauthRequests.collectLatest { uri ->
            CustomTabsIntent.Builder().build().launchUrl(context, uri)
        }
    }

    // Match iOS behavior: auto-dismiss sheets on auth success.
    LaunchedEffect(authState.isAuthenticated) {
        if (authState.isAuthenticated) {
            showLogin = false
            showSignUp = false
        }
    }

    Surface(
        modifier = Modifier.fillMaxSize(),
        color = MaterialTheme.colorScheme.background,
    ) {
        when {
            authState.isRestoringSession -> {
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator()
                }
            }
            authState.isAuthenticated -> {
                AuthenticatedScreen(user = authState.currentUser)
            }
            else -> {
                WelcomeScreen(
                    onLoginClick = { showLogin = true },
                    onSignUpClick = { showSignUp = true },
                )
            }
        }

        if (showLogin) {
            val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
            val bg = MaterialTheme.colorScheme.background
            ModalBottomSheet(
                onDismissRequest = { showLogin = false },
                sheetState = sheetState,
                tonalElevation = 0.dp,
                containerColor = bg,
                dragHandle = {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(bg)
                            .padding(top = 4.dp, bottom = 2.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        BottomSheetDefaults.DragHandle()
                    }
                },
            ) {
                LoginSheet(onDismiss = { showLogin = false })
            }
        }

        if (showSignUp) {
            val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
            val bg = MaterialTheme.colorScheme.background
            ModalBottomSheet(
                onDismissRequest = { showSignUp = false },
                sheetState = sheetState,
                tonalElevation = 0.dp,
                containerColor = bg,
                dragHandle = {
                    Column(
                        modifier = Modifier.fillMaxWidth().background(bg),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        BottomSheetDefaults.DragHandle()
                    }
                },
            ) {
                SignUpSheet(onDismiss = { showSignUp = false })
            }
        }
    }
}

