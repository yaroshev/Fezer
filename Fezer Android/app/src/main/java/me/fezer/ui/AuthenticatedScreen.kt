package me.fezer.ui

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import me.fezer.auth.User
import me.fezer.ui.navigation.UserTabScaffold

@Composable
fun AuthenticatedScreen(user: User?) {
    UserTabScaffold(
        user = user,
        modifier = Modifier.fillMaxSize(),
    )
}

