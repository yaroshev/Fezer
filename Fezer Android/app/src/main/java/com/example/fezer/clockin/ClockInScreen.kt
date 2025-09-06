package com.example.fezer.clockin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

@Composable
fun ClockInScreen(
    onBack: () -> Unit,
    viewModel: ClockInViewModel,
) {
    val state = viewModel.state
    var selectedProjectId by remember { mutableStateOf("") }
    var isEquipped by remember { mutableStateOf(true) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Text("Clock In", style = MaterialTheme.typography.headlineSmall)
        // TODO: add project picker and photo capture

        Button(
            onClick = { viewModel.clockIn(projectId = selectedProjectId, isEquipped = isEquipped, photoUrl = null) },
            modifier = Modifier.fillMaxWidth()
        ) { Text("Clock In Now") }

        OutlinedButton(onClick = onBack, modifier = Modifier.fillMaxWidth()) { Text("Back") }

        val s = state.value
        if (s.error != null) {
            Text(text = s.error!!, color = MaterialTheme.colorScheme.error)
        }
    }
}


