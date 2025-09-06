package com.example.fezer.ui

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Menu
import androidx.compose.material.icons.filled.Timer
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.vector.ImageVector

enum class Tab(val label: String, val icon: ImageVector) {
    Home("Home", Icons.Default.Home),
    Clock("Clock", Icons.Default.Timer),
    Tools("Tools", Icons.Default.Menu)
}

@Composable
fun RootScaffold(
    topBar: (@Composable () -> Unit)? = null,
    content: @Composable (Tab) -> Unit
) {
    val (current, setCurrent) = remember { mutableStateOf(Tab.Home) }
    Scaffold(
        topBar = { topBar?.invoke() },
        bottomBar = {
            NavigationBar(containerColor = MaterialTheme.colorScheme.surface) {
                Tab.values().forEach { tab ->
                    NavigationBarItem(
                        selected = tab == current,
                        onClick = { setCurrent(tab) },
                        icon = { Icon(tab.icon, contentDescription = tab.label) },
                        label = { Text(tab.label) }
                    )
                }
            }
        }
    ) { _ ->
        content(current)
    }
}


