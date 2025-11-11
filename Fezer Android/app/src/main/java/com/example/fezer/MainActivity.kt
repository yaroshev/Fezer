package com.example.fezer

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.appcompat.app.AppCompatActivity
import androidx.core.os.bundleOf
import androidx.core.view.isVisible
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import androidx.navigation.NavController
import androidx.navigation.NavDestination
import androidx.navigation.NavDestination.Companion.hierarchy
import androidx.navigation.fragment.NavHostFragment
import androidx.navigation.navOptions
import androidx.navigation.ui.setupWithNavController
import com.example.fezer.auth.LoginViewModel
import com.example.fezer.databinding.ActivityMainBinding
import com.example.fezer.navigation.NavigationCoordinatorViewModel
import kotlinx.coroutines.launch
import java.util.UUID

class MainActivity : AppCompatActivity() {

    companion object {
        private const val DEEPLINK_PREFS = "fezer.deeplinks"
        private const val KEY_PENDING_INVITE = "pending_invite_token"
        private const val KEY_PENDING_TASK = "pending_task_id"
        private val DESTINATIONS_WITHOUT_BOTTOM_NAV = setOf(
            R.id.welcomeFragment,
            R.id.scoreSheetFragment,
            R.id.invitePromptFragment,
            R.id.taskDeepLinkFragment
        )
    }

    private lateinit var binding: ActivityMainBinding
    private lateinit var navController: NavController
    private val loginViewModel: LoginViewModel by viewModels()
    private val navigationCoordinatorViewModel: NavigationCoordinatorViewModel by viewModels()
    private val deepLinkPrefs by lazy { getSharedPreferences(DEEPLINK_PREFS, MODE_PRIVATE) }

    private var isUserAuthenticated = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        binding = ActivityMainBinding.inflate(layoutInflater)
        setContentView(binding.root)

        val navHostFragment =
            supportFragmentManager.findFragmentById(R.id.nav_host_main) as NavHostFragment
        navController = navHostFragment.navController

        binding.mainBottomNav.setupWithNavController(navController)
        binding.mainBottomNav.setOnItemReselectedListener { item ->
            navController.popBackStack(item.itemId, false)
        }

        navController.addOnDestinationChangedListener { _, destination, _ ->
            binding.mainBottomNav.isVisible = shouldShowBottomNav(destination)
        }

        restorePendingDeepLinks()
        handleIntent(intent)

        loginViewModel.tryRestoreSession()

        lifecycleScope.launch {
            repeatOnLifecycle(Lifecycle.State.STARTED) {
                loginViewModel.state.collect { state ->
                    val user = state.user
                    if (user == null) {
                        if (isUserAuthenticated || navController.currentDestination?.id != R.id.welcomeFragment) {
                            navigateToWelcome()
                        }
                        isUserAuthenticated = false
                    } else {
                        val firstAuthentication = !isUserAuthenticated
                        isUserAuthenticated = true
                        ensureOnHomeGraph()
                        if (firstAuthentication) {
                            binding.root.post { presentPendingDeepLinks() }
                        }
                    }
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    private fun shouldShowBottomNav(destination: NavDestination): Boolean {
        return destination.hierarchy.none { it.id in DESTINATIONS_WITHOUT_BOTTOM_NAV }
    }

    private fun navigateToWelcome() {
        binding.mainBottomNav.selectedItemId = R.id.home_graph
        val options = navOptions {
            popUpTo(navController.graph.startDestinationId) {
                inclusive = true
            }
            launchSingleTop = true
        }
        navController.navigate(R.id.welcomeFragment, null, options)
    }

    private fun ensureOnHomeGraph() {
        if (navController.currentDestination?.id == R.id.welcomeFragment ||
            navController.currentDestination == null
        ) {
            val options = navOptions {
                popUpTo(navController.graph.startDestinationId) {
                    inclusive = true
                }
                launchSingleTop = true
            }
            navController.navigate(R.id.home_graph, null, options)
        }
        binding.mainBottomNav.selectedItemId = R.id.home_graph
    }

    private fun restorePendingDeepLinks() {
        navigationCoordinatorViewModel.pendingInviteToken =
            deepLinkPrefs.getString(KEY_PENDING_INVITE, null)
        navigationCoordinatorViewModel.pendingTaskId =
            deepLinkPrefs.getString(KEY_PENDING_TASK, null)?.let {
                runCatching { UUID.fromString(it) }.getOrNull()
            }
    }

    private fun handleIntent(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val data = intent.data ?: return
        extractInviteToken(data)?.let { registerPendingInvite(it) }
        extractTaskId(data)?.let { registerPendingTask(it) }
    }

    private fun registerPendingInvite(token: String) {
        navigationCoordinatorViewModel.pendingInviteToken = token
        deepLinkPrefs.edit().putString(KEY_PENDING_INVITE, token).apply()
        if (isUserAuthenticated) {
            presentPendingDeepLinks()
        }
    }

    private fun registerPendingTask(taskId: UUID) {
        navigationCoordinatorViewModel.pendingTaskId = taskId
        deepLinkPrefs.edit().putString(KEY_PENDING_TASK, taskId.toString()).apply()
        if (isUserAuthenticated) {
            presentPendingDeepLinks()
        }
    }

    private fun presentPendingDeepLinks() {
        navigationCoordinatorViewModel.pendingInviteToken?.let { token ->
            clearPendingInvite()
            ensureOnHomeGraph()
            navController.navigate(
                R.id.invitePromptFragment,
                bundleOf("inviteToken" to token),
                navOptions { launchSingleTop = true }
            )
            return
        }
        navigationCoordinatorViewModel.pendingTaskId?.let { taskId ->
            clearPendingTask()
            ensureOnHomeGraph()
            navController.navigate(
                R.id.taskDeepLinkFragment,
                bundleOf("taskId" to taskId.toString()),
                navOptions { launchSingleTop = true }
            )
        }
    }

    private fun clearPendingInvite() {
        navigationCoordinatorViewModel.clearInviteToken()
        deepLinkPrefs.edit().remove(KEY_PENDING_INVITE).apply()
    }

    private fun clearPendingTask() {
        navigationCoordinatorViewModel.clearTaskId()
        deepLinkPrefs.edit().remove(KEY_PENDING_TASK).apply()
    }

    private fun extractInviteToken(uri: Uri): String? {
        if (uri.scheme?.startsWith("me.fezer") == true && uri.host == "invite") {
            uri.pathSegments.firstOrNull()?.let { if (it.isNotBlank()) return it }
        }
        if (uri.host?.contains("fezer.app") == true) {
            val segments = uri.pathSegments
            val inviteIndex = segments.indexOf("invite")
            if (inviteIndex != -1 && inviteIndex + 1 < segments.size) {
                return segments[inviteIndex + 1]
            }
            uri.getQueryParameter("token")?.let { if (it.isNotBlank()) return it }
        }
        return null
    }

    private fun extractTaskId(uri: Uri): UUID? {
        if (uri.scheme?.startsWith("me.fezer") == true && uri.host == "tasks") {
            uri.pathSegments.firstOrNull()?.let {
                return runCatching { UUID.fromString(it) }.getOrNull()
            }
        }
        if (uri.host?.contains("fezer.app") == true) {
            val segments = uri.pathSegments
            val taskIndex = segments.indexOf("tasks")
            if (taskIndex != -1 && taskIndex + 1 < segments.size) {
                val candidate = segments[taskIndex + 1]
                runCatching { UUID.fromString(candidate) }.getOrNull()?.let { return it }
            }
        }
        uri.getQueryParameter("taskId")?.let {
            return runCatching { UUID.fromString(it) }.getOrNull()
        }
        return null
    }
}
