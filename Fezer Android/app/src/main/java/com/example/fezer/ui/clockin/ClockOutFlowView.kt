package com.example.fezer.ui.clockin

import android.graphics.Bitmap
import androidx.activity.compose.BackHandler
import androidx.compose.animation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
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

enum class ClockOutStep {
    CAMERA, WORK_SUMMARY
}

@Composable
fun ClockOutFlowView(
    user: User,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val clockInManager = ClockInManager.getInstance(context)
    val clockInState by clockInManager.clockInState.collectAsState()
    
    var currentStep by remember { mutableStateOf(ClockOutStep.CAMERA) }
    var capturedSelfie by remember { mutableStateOf<Bitmap?>(null) }
    var workNotes by remember { mutableStateOf("") }
    var workPhotos by remember { mutableStateOf(listOf<Bitmap>()) }
    
    // Handle back navigation
    BackHandler {
        when (currentStep) {
            ClockOutStep.CAMERA -> onDismiss()
            ClockOutStep.WORK_SUMMARY -> currentStep = ClockOutStep.CAMERA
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
            Box {
                Column {
                    // Progress Indicator
                    LinearProgressIndicator(
                        progress = when (currentStep) {
                            ClockOutStep.CAMERA -> 0.5f
                            ClockOutStep.WORK_SUMMARY -> 1.0f
                        },
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp)
                    )
                    
                    // Step Content
                    AnimatedContent(
                        targetState = currentStep,
                        transitionSpec = {
                            slideInHorizontally(initialOffsetX = { it }) togetherWith 
                            slideOutHorizontally(targetOffsetX = { -it })
                        },
                        label = "step_transition",
                        modifier = Modifier.weight(1f)
                    ) { step ->
                        when (step) {
                            ClockOutStep.CAMERA -> {
                                CameraView(
                                    title = "Verify Clock Out",
                                    subtitle = "Take a selfie to confirm you're clocking out",
                                    onImageCaptured = { bitmap ->
                                        capturedSelfie = bitmap
                                        currentStep = ClockOutStep.WORK_SUMMARY
                                    }
                                )
                            }
                            
                            ClockOutStep.WORK_SUMMARY -> {
                                WorkSummaryView(
                                    notes = workNotes,
                                    onNotesChanged = { workNotes = it },
                                    workPhotos = workPhotos,
                                    onWorkPhotosChanged = { workPhotos = it },
                                    onComplete = {
                                        completeClockOut(
                                            clockInManager,
                                            capturedSelfie,
                                            workNotes,
                                            workPhotos,
                                            onDismiss
                                        )
                                    }
                                )
                            }
                        }
                    }
                }
                
                // Navigation buttons overlay
                Row(
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .fillMaxWidth()
                        .padding(16.dp),
                    horizontalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    if (currentStep != ClockOutStep.CAMERA) {
                        OutlinedButton(
                            onClick = {
                                currentStep = ClockOutStep.CAMERA
                            },
                            modifier = Modifier.weight(1f)
                        ) {
                            Text("Back")
                        }
                    }
                    
                    OutlinedButton(
                        onClick = onDismiss,
                        colors = ButtonDefaults.outlinedButtonColors(
                            contentColor = Color.Red
                        ),
                        modifier = if (currentStep == ClockOutStep.CAMERA) Modifier.fillMaxWidth() else Modifier.weight(1f)
                    ) {
                        Text("Cancel")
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
                                    text = "Clocking Out...",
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

@Composable
private fun WorkSummaryView(
    notes: String,
    onNotesChanged: (String) -> Unit,
    workPhotos: List<Bitmap>,
    onWorkPhotosChanged: (List<Bitmap>) -> Unit,
    onComplete: () -> Unit,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier
            .fillMaxSize()
            .padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(24.dp)
    ) {
        // Header
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Icon(
                imageVector = Icons.Default.Assignment,
                contentDescription = null,
                tint = Color(0xFF2196F3),
                modifier = Modifier.size(80.dp)
            )
            
            Text(
                text = "Work Summary",
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontWeight = FontWeight.Bold
                )
            )
            
            Text(
                text = "Add notes and photos of your completed work",
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        
        // Work Notes Section
        Column(
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text(
                text = "Work Notes",
                style = MaterialTheme.typography.titleMedium.copy(
                    fontWeight = FontWeight.SemiBold
                )
            )
            
            OutlinedTextField(
                value = notes,
                onValueChange = onNotesChanged,
                placeholder = { Text("Describe what work was completed, any issues encountered, or important notes") },
                modifier = Modifier
                    .fillMaxWidth()
                    .height(120.dp),
                shape = RoundedCornerShape(12.dp),
                colors = OutlinedTextFieldDefaults.colors(
                    unfocusedBorderColor = MaterialTheme.colorScheme.outline,
                    focusedBorderColor = MaterialTheme.colorScheme.primary,
                    unfocusedContainerColor = MaterialTheme.colorScheme.surfaceVariant,
                    focusedContainerColor = MaterialTheme.colorScheme.surfaceVariant
                ),
                maxLines = 5
            )
            
            Text(
                text = "Describe what work was completed, any issues encountered, or important notes",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        
        // Work Photos Section
        Column(
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text(
                text = "Work Photos",
                style = MaterialTheme.typography.titleMedium.copy(
                    fontWeight = FontWeight.SemiBold
                )
            )
            
            // Photo Grid
            LazyVerticalGrid(
                columns = GridCells.Fixed(3),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier.height(200.dp)
            ) {
                items(workPhotos) { photo ->
                    Card(
                        modifier = Modifier
                            .aspectRatio(1f)
                            .fillMaxWidth(),
                        shape = RoundedCornerShape(8.dp)
                    ) {
                        // TODO: Display actual photo
                        Box(
                            modifier = Modifier.fillMaxSize(),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = Icons.Default.Image,
                                contentDescription = null,
                                tint = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                }
                
                // Add Photo Button
                if (workPhotos.size < 6) {
                    item {
                        Card(
                            modifier = Modifier
                                .aspectRatio(1f)
                                .fillMaxWidth(),
                            shape = RoundedCornerShape(8.dp),
                            colors = CardDefaults.cardColors(
                                containerColor = Color(0xFF2196F3).copy(alpha = 0.1f)
                            )
                        ) {
                            Box(
                                modifier = Modifier.fillMaxSize(),
                                contentAlignment = Alignment.Center
                            ) {
                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(4.dp)
                                ) {
                                    Icon(
                                        imageVector = Icons.Default.Add,
                                        contentDescription = null,
                                        tint = Color(0xFF2196F3),
                                        modifier = Modifier.size(24.dp)
                                    )
                                    Text(
                                        text = "Add",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = Color(0xFF2196F3)
                                    )
                                }
                            }
                        }
                    }
                }
            }
            
            Text(
                text = "Tap photos to remove • Maximum 6 photos",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        
        Spacer(modifier = Modifier.weight(1f))
        
        // Complete Button
        Button(
            onClick = onComplete,
            modifier = Modifier
                .fillMaxWidth()
                .height(56.dp),
            shape = RoundedCornerShape(16.dp),
            colors = ButtonDefaults.buttonColors(
                containerColor = Color.Red,
                contentColor = Color.White
            )
        ) {
            Text(
                text = "Complete Clock Out",
                style = MaterialTheme.typography.titleMedium.copy(
                    fontWeight = FontWeight.SemiBold
                )
            )
        }
    }
}

private fun completeClockOut(
    clockInManager: ClockInManager,
    selfie: Bitmap?,
    notes: String,
    workPhotos: List<Bitmap>,
    onDismiss: () -> Unit
) {
    if (selfie != null) {
        clockInManager.clockOut(
            notes = notes.ifEmpty { null },
            workPhotoUrls = emptyList(), // TODO: Upload photos and get URLs
            clockOutPhotoUrl = null // TODO: Upload selfie and get URL
        )
        // Note: onDismiss will be called automatically by ClockInManager when successful
    }
}
