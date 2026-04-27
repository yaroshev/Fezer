package me.fezer

import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.util.Log
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.view.WindowCompat
import me.fezer.app.ScanDeepLinkHandler
import me.fezer.auth.AuthManager
import me.fezer.ui.AppRoot
import me.fezer.ui.theme.FezerTheme

class MainActivity : ComponentActivity() {

    private var uiModeState = mutableStateOf(Configuration.UI_MODE_NIGHT_UNDEFINED)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        uiModeState.value = resources.configuration.uiMode

        // Handle deep links: OAuth callback vs scanner.
        intent?.data?.let { uri ->
            Log.d("FezerAuth", "onCreate: deep link uri=$uri")
            when (uri.host) {
                "auth-callback" -> AuthManager.handleOAuthRedirect(uri)
                "scan" -> ScanDeepLinkHandler.handleUri(uri)
                else -> AuthManager.handleOAuthRedirect(uri)
            }
        }

        setContent {
            val uiMode by uiModeState
            val isDark = (uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
            FezerTheme(darkTheme = isDark) {
                AppRoot()
            }
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        uiModeState.value = newConfig.uiMode
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)

        // Handle deep links when the app is already running (singleTask).
        val uri: Uri? = intent.data
        if (uri != null) {
            Log.d("FezerAuth", "onNewIntent: deep link uri=$uri")
            when (uri.host) {
                "auth-callback" -> AuthManager.handleOAuthRedirect(uri)
                "scan" -> ScanDeepLinkHandler.handleUri(uri)
                else -> AuthManager.handleOAuthRedirect(uri)
            }
        }
    }
}
