package me.fezer.ui.navigation

import android.app.Activity
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.dp
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import kotlinx.coroutines.flow.collectLatest
import me.fezer.app.ScanDeepLinkHandler
import me.fezer.auth.User
import me.fezer.ui.home.HomeDashboardScreen
import me.fezer.ui.inventory.InventoryScreen
import me.fezer.ui.inventory.SupplyDetailScreen
import me.fezer.ui.inventory.SupplyHistoryScreen
import me.fezer.ui.inventory.ToolDetailScreen
import me.fezer.ui.inventory.ToolHistoryScreen
import me.fezer.ui.scanner.ScannerScreen
import me.fezer.ui.profile.ProfileScreen
import me.fezer.ui.profile.SettingsScreen

@Composable
private fun BottomNavBar(
    selectedTab: Int,
    onTabSelected: (Int) -> Unit,
    navBarColor: Color,
) {
    NavigationBar(
        containerColor = navBarColor,
        tonalElevation = 0.dp,
        contentColor = MaterialTheme.colorScheme.onSurface,
    ) {
        Tab.entries.forEachIndexed { index, tab ->
            NavigationBarItem(
                selected = selectedTab == index,
                onClick = { onTabSelected(index) },
                icon = {
                    Icon(
                        imageVector = tab.icon,
                        contentDescription = tab.title,
                    )
                },
                label = {
                    Text(
                        text = tab.title,
                        style = MaterialTheme.typography.labelSmall,
                    )
                },
                colors = NavigationBarItemDefaults.colors(
                    selectedIconColor = MaterialTheme.colorScheme.primary,
                    selectedTextColor = MaterialTheme.colorScheme.primary,
                    unselectedIconColor = MaterialTheme.colorScheme.onSurfaceVariant,
                    unselectedTextColor = MaterialTheme.colorScheme.onSurfaceVariant,
                    indicatorColor = MaterialTheme.colorScheme.primaryContainer,
                ),
            )
        }
    }
}

private enum class Tab(
    val title: String,
    val icon: ImageVector,
) {
    Home("Home", Icons.Default.Home),
    Assistant("Assistant", Icons.Default.AutoAwesome),
    Search("Search", Icons.Default.Search),
    Profile("Profile", Icons.Default.Person),
}

@Composable
fun UserTabScaffold(
    user: User?,
    modifier: Modifier = Modifier,
) {
    var selectedTab by rememberSaveable { mutableIntStateOf(0) }
    var homeOverlayVisible by remember { mutableStateOf(false) }
    val initialNavColor = MaterialTheme.colorScheme.surface
    var navBarColor by remember { mutableStateOf(initialNavColor) }

    val view = LocalView.current
    val window = (view.context as? Activity)?.window
    LaunchedEffect(navBarColor) {
        window?.navigationBarColor = navBarColor.toArgb()
    }

    Scaffold(
        modifier = modifier.fillMaxSize(),
        containerColor = MaterialTheme.colorScheme.background,
        bottomBar = {
            if (!(selectedTab == Tab.Home.ordinal && homeOverlayVisible)) {
                BottomNavBar(
                    selectedTab = selectedTab,
                    onTabSelected = { selectedTab = it },
                    navBarColor = navBarColor,
                )
            }
        },
    ) { paddingValues ->
        val defaultNavColor = MaterialTheme.colorScheme.surface
        LaunchedEffect(selectedTab) {
            when (selectedTab) {
                Tab.Assistant.ordinal, Tab.Search.ordinal, Tab.Profile.ordinal ->
                    navBarColor = defaultNavColor
                else -> { }
            }
        }
        when (Tab.entries[selectedTab]) {
            Tab.Home -> HomeTabContent(
                user = user,
                onOverlayVisible = { homeOverlayVisible = it },
                onNavBarColorChange = { navBarColor = it },
                modifier = Modifier
                    .fillMaxSize()
                    .padding(paddingValues),
            )
            Tab.Assistant -> PlaceholderScreen(
                title = "Assistant",
                modifier = Modifier
                    .fillMaxSize()
                    .padding(paddingValues),
            )
            Tab.Search -> PlaceholderScreen(
                title = "Search",
                modifier = Modifier
                    .fillMaxSize()
                    .padding(paddingValues),
            )
            Tab.Profile -> ProfileTabContent(
                user = user,
                modifier = Modifier
                    .fillMaxSize()
                    .padding(paddingValues),
            )
        }
    }
}

private val GroupedBgLight = Color(0xFFF2F2F7)
private val GroupedBgDark = Color(0xFF000000)
private val SecondaryLight = Color(0xFFFFFFFF)
private val SecondaryDark = Color(0xFF2C2C2E)

@Composable
private fun HomeTabContent(
    user: User?,
    onOverlayVisible: (Boolean) -> Unit,
    onNavBarColorChange: (Color) -> Unit,
    modifier: Modifier = Modifier,
) {
    var showInventory by remember { mutableStateOf(false) }
    var showScanner by remember { mutableStateOf(false) }
    var initialScanCode by remember { mutableStateOf<String?>(null) }
    var toolDetailId by remember { mutableStateOf<String?>(null) }
    var showToolHistory by remember { mutableStateOf(false) }
    var supplyDetailId by remember { mutableStateOf<String?>(null) }
    var showSupplyHistory by remember { mutableStateOf(false) }

    val isDark = androidx.compose.foundation.isSystemInDarkTheme()
    val groupedBg = if (isDark) GroupedBgDark else GroupedBgLight
    val secondaryBg = if (isDark) SecondaryDark else SecondaryLight
    val surfaceColor = MaterialTheme.colorScheme.surface

    val overlayVisible = showSupplyHistory || supplyDetailId != null ||
        showToolHistory || toolDetailId != null || showScanner || showInventory

    BackHandler(enabled = overlayVisible) {
        when {
            showSupplyHistory && supplyDetailId != null -> showSupplyHistory = false
            supplyDetailId != null -> { supplyDetailId = null; showSupplyHistory = false }
            showToolHistory && toolDetailId != null -> showToolHistory = false
            toolDetailId != null -> { toolDetailId = null; showToolHistory = false }
            showScanner -> { showScanner = false; initialScanCode = null }
            showInventory -> showInventory = false
        }
    }

    LaunchedEffect(overlayVisible) {
        onOverlayVisible(overlayVisible)
    }

    LaunchedEffect(Unit) {
        ScanDeepLinkHandler.pendingScanCode.collectLatest { code ->
            showScanner = true
            initialScanCode = code
        }
    }

    LaunchedEffect(overlayVisible, showSupplyHistory, supplyDetailId, showToolHistory, toolDetailId, showScanner, showInventory) {
        val color = when {
            showSupplyHistory && supplyDetailId != null -> secondaryBg
            supplyDetailId != null -> secondaryBg
            showToolHistory && toolDetailId != null -> secondaryBg
            toolDetailId != null -> secondaryBg
            showScanner -> Color.Black
            showInventory -> groupedBg
            else -> surfaceColor
        }
        onNavBarColorChange(color)
    }

    AnimatedContent(
        targetState = when {
            showSupplyHistory && supplyDetailId != null -> "supply_history"
            supplyDetailId != null -> "supply_detail"
            showToolHistory && toolDetailId != null -> "tool_history"
            toolDetailId != null -> "tool_detail"
            showScanner && user != null -> "scanner"
            showInventory -> "inventory"
            else -> "home"
        },
        modifier = Modifier.fillMaxSize(),
        transitionSpec = { fadeIn() togetherWith fadeOut() },
        label = "home_tab_content",
    ) { screen ->
        when (screen) {
            "supply_history" -> SupplyHistoryScreen(
                supplyId = supplyDetailId!!,
                onBack = { showSupplyHistory = false },
                modifier = modifier,
            )
            "supply_detail" -> SupplyDetailScreen(
                supplyId = supplyDetailId!!,
                onBack = {
                    supplyDetailId = null
                    showSupplyHistory = false
                },
                onHistoryClick = { showSupplyHistory = true },
                onDeleted = {
                    supplyDetailId = null
                    showSupplyHistory = false
                },
                modifier = modifier,
            )
            "tool_history" -> ToolHistoryScreen(
                toolId = toolDetailId!!,
                toolName = null,
                onBack = { showToolHistory = false },
                modifier = modifier,
            )
            "tool_detail" -> ToolDetailScreen(
                toolId = toolDetailId!!,
                onBack = {
                    toolDetailId = null
                    showToolHistory = false
                },
                onHistoryClick = { showToolHistory = true },
                onDeleted = {
                    toolDetailId = null
                    showToolHistory = false
                },
                onDuplicated = { newId -> toolDetailId = newId },
                modifier = modifier,
            )
            "scanner" -> ScannerScreen(
                user = user!!,
                initialScanCode = initialScanCode,
                onBack = {
                    showScanner = false
                    initialScanCode = null
                },
                onToolDetail = { id -> toolDetailId = id },
                modifier = modifier,
            )
            "inventory" -> InventoryScreen(
                onBack = { showInventory = false },
                onToolClick = { id -> toolDetailId = id },
                onToolDuplicate = { newId -> toolDetailId = newId },
                onSupplyClick = { id -> supplyDetailId = id },
                onScannerClick = { showInventory = false; showScanner = true },
                onBundlesClick = null,
                onStatsClick = null,
                modifier = modifier,
            )
            else -> HomeDashboardScreen(
                onNavigateToInventory = { showInventory = true },
                onNavigateToScanner = { showScanner = true },
                modifier = modifier,
            )
        }
    }
}

@Composable
private fun ProfileTabContent(
    user: User?,
    modifier: Modifier = Modifier,
) {
    val navController = rememberNavController()
    NavHost(
        navController = navController,
        startDestination = "profile",
        modifier = modifier,
    ) {
        composable("profile") {
            ProfileScreen(
                user = user,
                currentUserId = user?.id,
                onSettingsClick = { navController.navigate("settings") },
                modifier = Modifier.fillMaxSize(),
            )
        }
        composable("settings") {
            val profileUser = user
            if (profileUser != null) {
                SettingsScreen(
                    user = profileUser,
                    onBackClick = { navController.popBackStack() },
                    modifier = Modifier.fillMaxSize(),
                )
            } else {
                LaunchedEffect(Unit) { navController.popBackStack() }
            }
        }
    }
}

@Composable
private fun PlaceholderScreen(
    title: String,
    modifier: Modifier = Modifier,
) {
    androidx.compose.foundation.layout.Box(
        modifier = modifier,
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = title,
            style = MaterialTheme.typography.headlineMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}
