package com.example.fezer.tools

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
fun ToolLoggingScreen(
    onBack: () -> Unit,
    viewModel: ToolLoggingViewModel,
) {
    val state = viewModel.state
    var toolId by remember { mutableStateOf("") }
    var projectId by remember { mutableStateOf("") }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Text("Tool Logging", style = MaterialTheme.typography.headlineSmall)
        // TODO: add QR scan and pickers

        Button(
            onClick = { viewModel.logToolAction(toolId = toolId, action = "check_out", notes = null, projectId = projectId, projectName = null) },
            modifier = Modifier.fillMaxWidth()
        ) { Text("Check Out") }

        Button(
            onClick = { viewModel.logToolAction(toolId = toolId, action = "check_in", notes = null, projectId = projectId, projectName = null) },
            modifier = Modifier.fillMaxWidth()
        ) { Text("Check In") }

        OutlinedButton(onClick = onBack, modifier = Modifier.fillMaxWidth()) { Text("Back") }

        val s = state.value
        if (s.error != null) {
            Text(text = s.error!!, color = MaterialTheme.colorScheme.error)
        }
        if (s.successMessage != null) {
            Text(text = s.successMessage!!)
        }
    }
}


