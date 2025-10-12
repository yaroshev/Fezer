package com.example.fezer.ui.admin

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.Assessment
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Group
import androidx.compose.material3.CenterAlignedTopAppBar
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.example.fezer.auth.User

private enum class AdminDestination {
	Dashboard, Projects, Inventory, HR, Reports
}

@Composable
fun AdminScreen(user: User) {
	val destination = remember { mutableStateOf(AdminDestination.Dashboard) }
	when (destination.value) {
		AdminDestination.Dashboard -> AdminDashboard(destination)
		AdminDestination.Projects -> AdminSubScreen(
			title = "My Projects",
			onBack = { destination.value = AdminDestination.Dashboard }
		) { ProjectsContent() }
		AdminDestination.Inventory -> AdminSubScreen(
			title = "My Inventory",
			onBack = { destination.value = AdminDestination.Dashboard }
		) { InventoryContent() }
		AdminDestination.HR -> AdminSubScreen(
			title = "My Human Resources",
			onBack = { destination.value = AdminDestination.Dashboard }
		) { HRContent() }
		AdminDestination.Reports -> AdminSubScreen(
			title = "My Reports",
			onBack = { destination.value = AdminDestination.Dashboard }
		) { ReportsContent() }
	}
}

@Composable
private fun AdminDashboard(destination: MutableState<AdminDestination>) {
	// Stub for pending request count until service exists
	val pendingRequestCount = 0
	Column(
		modifier = Modifier
			.fillMaxSize()
			.padding(vertical = 20.dp),
		verticalArrangement = Arrangement.spacedBy(24.dp)
	) {
		Column(modifier = Modifier.padding(horizontal = 20.dp)) {
			Text(
				text = "Admin Dashboard",
				style = MaterialTheme.typography.headlineLarge
			)
			Text(
				text = "Manage your organization",
				style = MaterialTheme.typography.bodyMedium,
				color = MaterialTheme.colorScheme.onSurfaceVariant
			)
		}

		AdminMenuRow(
			containerColor = Color(0xFF2196F3),
			iconTint = Color.White,
			title = "My Projects",
			subtitle = "Create and manage work projects",
			icon = { Icon(Icons.Default.Home, contentDescription = null, tint = Color.White) },
			onClick = { destination.value = AdminDestination.Projects }
		)

		AdminMenuRow(
			containerColor = Color(0xFFFF9800),
			iconTint = Color.White,
			title = "My Inventory",
			subtitle = "Manage tools and materials",
			icon = { Icon(Icons.Default.Build, contentDescription = null, tint = Color.White) },
			onClick = { destination.value = AdminDestination.Inventory }
		)

		Box(modifier = Modifier.fillMaxWidth()) {
			AdminMenuRow(
				containerColor = Color(0xFFE91E63),
				iconTint = Color.White,
				title = "My Human Resources",
				subtitle = "Manage teams and employees",
				icon = { Icon(Icons.Default.Group, contentDescription = null, tint = Color.White) },
				onClick = { destination.value = AdminDestination.HR }
			)
			if (pendingRequestCount > 0) {
				Box(
					modifier = Modifier
						.align(Alignment.TopEnd)
						.padding(end = 28.dp, top = 8.dp)
						.size(20.dp)
						.clip(CircleShape)
						.background(Color.Red),
					contentAlignment = Alignment.Center
				) {
					Text(text = "$pendingRequestCount", color = Color.White, style = MaterialTheme.typography.labelSmall)
				}
			}
		}

		AdminMenuRow(
			containerColor = Color(0xFF9C27B0),
			iconTint = Color.White,
			title = "My Reports",
			subtitle = "View progress reports",
			icon = { Icon(Icons.Default.Assessment, contentDescription = null, tint = Color.White) },
			onClick = { destination.value = AdminDestination.Reports }
		)

		Spacer(modifier = Modifier.height(40.dp))
	}
}

@Composable
private fun AdminMenuRow(
	containerColor: Color,
	iconTint: Color,
	title: String,
	subtitle: String,
	icon: @Composable () -> Unit,
	onClick: () -> Unit
) {
	Row(
		modifier = Modifier
			.fillMaxWidth()
			.padding(horizontal = 20.dp)
			.clip(RoundedCornerShape(16.dp))
			.background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f))
			.clickable(onClick = onClick)
			.padding(horizontal = 20.dp, vertical = 16.dp),
		horizontalArrangement = Arrangement.spacedBy(16.dp),
		verticalAlignment = Alignment.CenterVertically
	) {
		Box(
			modifier = Modifier
				.size(50.dp)
				.clip(RoundedCornerShape(12.dp))
				.background(containerColor),
			contentAlignment = Alignment.Center
		) { icon() }

		Column(modifier = Modifier.weight(1f)) {
			Text(text = title, style = MaterialTheme.typography.titleMedium)
			Text(text = subtitle, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
		}

		Icon(imageVector = Icons.Default.ChevronRight, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
	}
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun AdminSubScreen(title: String, onBack: () -> Unit, content: @Composable () -> Unit) {
	Scaffold(
		topBar = {
			CenterAlignedTopAppBar(
				title = { Text(title) },
				navigationIcon = {
					IconButton(onClick = onBack) {
						Icon(Icons.Default.ArrowBack, contentDescription = "Back")
					}
				}
			)
		}
	) { inner ->
		Column(modifier = Modifier.padding(inner).fillMaxSize().padding(20.dp)) {
			content()
		}
	}
}

@Composable private fun ProjectsContent() { Text("Projects screen") }
@Composable private fun InventoryContent() { Text("Inventory screen") }
@Composable private fun HRContent() { Text("Human Resources screen") }
@Composable private fun ReportsContent() { Text("Reports screen") }


