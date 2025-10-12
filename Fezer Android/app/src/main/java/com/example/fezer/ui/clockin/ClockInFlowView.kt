package com.example.fezer.ui.clockin

import android.graphics.Bitmap
import androidx.activity.compose.BackHandler
import androidx.compose.animation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.example.fezer.auth.User
import com.example.fezer.clockin.ClockInManager
import com.example.fezer.clockin.ClockInRepository

enum class ClockInStep {
    CAMERA, SELECT_PROJECT, CONFIRM_EQUIPMENT
}

@Composable
fun ClockInFlowView(
    user: User,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val clockInManager = ClockInManager.getInstance(context)
    val clockInState by clockInManager.clockInState.collectAsState()
    
    var currentStep by remember { mutableStateOf(ClockInStep.CAMERA) }
    var capturedSelfie by remember { mutableStateOf<Bitmap?>(null) }
    var selectedProject by remember { mutableStateOf<ClockInRepository.Project?>(null) }
    var isEquipped by remember { mutableStateOf(false) }
    
    // Handle back navigation
    BackHandler {
        when (currentStep) {
            ClockInStep.CAMERA -> onDismiss()
            ClockInStep.SELECT_PROJECT -> currentStep = ClockInStep.CAMERA
            ClockInStep.CONFIRM_EQUIPMENT -> currentStep = ClockInStep.SELECT_PROJECT
        }
    }
    
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(
            dismissOnBackPress = true,
            dismissOnClickOutside = false,
            usePlatformDefaultWidth = false
        )
    ) {
        Surface(
            modifier = Modifier.fillMaxSize(),
            color = MaterialTheme.colorScheme.background
        ) {
            Column(modifier = Modifier.fillMaxSize()) {
                Box(modifier = Modifier.weight(1f)) {
                    // Step Content
                    AnimatedContent(
                        targetState = currentStep,
                        transitionSpec = {
                            (slideInHorizontally(initialOffsetX = { it }) + fadeIn()) togetherWith 
                            (slideOutHorizontally(targetOffsetX = { -it }) + fadeOut())
                        },
                        label = "step_transition"
                    ) { step ->
                        when (step) {
                            ClockInStep.CAMERA -> {
                                CameraView(
                                    title = "Verify Your Identity",
                                    subtitle = "Take a selfie to confirm it's you clocking in",
                                    onImageCaptured = { bitmap ->
                                        capturedSelfie = bitmap
                                        currentStep = ClockInStep.SELECT_PROJECT
                                    }
                                )
                            }
                            
                            ClockInStep.SELECT_PROJECT -> {
                                SelectProjectView(
                                    selectedProject = selectedProject,
                                    onProjectSelected = { project ->
                                        selectedProject = project
                                    },
                                    onNext = {
                                        currentStep = ClockInStep.CONFIRM_EQUIPMENT
                                    }
                                )
                            }
                            
                            ClockInStep.CONFIRM_EQUIPMENT -> {
                                ConfirmEquipmentView(
                                    isEquipped = isEquipped,
                                    onEquippedChanged = { equipped ->
                                        isEquipped = equipped
                                    },
                                    onComplete = {
                                        completeClockIn(
                                            clockInManager,
                                            user,
                                            capturedSelfie,
                                            selectedProject,
                                            isEquipped,
                                            onDismiss
                                        )
                                    }
                                )
                            }
                        }
                    }
                }
                
                // Bottom actions bar (non-overlapping)
                if (currentStep != ClockInStep.CAMERA) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(20.dp),
                        horizontalArrangement = Arrangement.spacedBy(16.dp)
                    ) {
                        // Back Button
                        OutlinedButton(
                            onClick = {
                                currentStep = when (currentStep) {
                                    ClockInStep.SELECT_PROJECT -> ClockInStep.CAMERA
                                    ClockInStep.CONFIRM_EQUIPMENT -> ClockInStep.SELECT_PROJECT
                                    else -> ClockInStep.CAMERA
                                }
                            },
                            modifier = Modifier.weight(1f)
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.Default.ArrowBack,
                                    contentDescription = null
                                )
                                Text("Back")
                            }
                        }
                        
                        // Cancel Button
                        OutlinedButton(
                            onClick = onDismiss,
                            colors = ButtonDefaults.outlinedButtonColors(
                                contentColor = Color.Red
                            ),
                            modifier = Modifier.weight(1f)
                        ) {
                            Text("Cancel")
                        }
                    }
                } else {
                    // Cancel button for camera step
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(20.dp),
                        horizontalArrangement = Arrangement.End
                    ) {
                        OutlinedButton(
                            onClick = onDismiss,
                            colors = ButtonDefaults.outlinedButtonColors(
                                contentColor = Color.Red
                            )
                        ) {
                            Text("Cancel")
                        }
                    }
                }
                
                // Loading overlay
                if (clockInState.isLoading) {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(16.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Card(
                            colors = CardDefaults.cardColors(
                                containerColor = Color.Black.copy(alpha = 0.8f)
                            )
                        ) {
                            Column(
                                modifier = Modifier.padding(32.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(16.dp)
                            ) {
                                CircularProgressIndicator(
                                    color = Color.White,
                                    modifier = Modifier.size(48.dp)
                                )
                                
                                Text(
                                    text = "Clocking In...",
                                    style = MaterialTheme.typography.headlineSmall.copy(
                                        fontWeight = FontWeight.Bold,
                                        color = Color.White
                                    )
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun completeClockIn(
    clockInManager: ClockInManager,
    user: User,
    selfie: Bitmap?,
    project: ClockInRepository.Project?,
    isEquipped: Boolean,
    onDismiss: () -> Unit
) {
    if (selfie != null && project != null) {
        clockInManager.clockIn(
            projectId = project.id,
            isEquipped = isEquipped,
            photoUrl = null // TODO: Upload photo and get URL
        )
        // Note: onDismiss will be called automatically by ClockInManager when successful
    }
}
