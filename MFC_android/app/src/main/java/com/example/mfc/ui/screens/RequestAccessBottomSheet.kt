package com.example.mfc.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.example.mfc.ui.theme.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun RequestAccessBottomSheet(
    onDismiss: () -> Unit
) {
    var firstName by remember { mutableStateOf("") }
    var lastName by remember { mutableStateOf("") }
    var email by remember { mutableStateOf("") }
    var company by remember { mutableStateOf("") }
    var reason by remember { mutableStateOf("") }
    var isSubmitting by remember { mutableStateOf(false) }
    var submitSuccess by remember { mutableStateOf(false) }
    var submitError by remember { mutableStateOf<String?>(null) }
    
    val isDarkMode = isSystemInDarkTheme()
    val backgroundColor = if (isDarkMode) iOSSystemBackgroundDark else iOSSystemBackground
    val textColor = if (isDarkMode) iOSLabelDark else iOSLabel
    
    val isValidInput = firstName.isNotEmpty() && 
                      lastName.isNotEmpty() && 
                      email.isNotEmpty() && 
                      email.contains("@") && 
                      company.isNotEmpty() && 
                      reason.isNotEmpty()
    
    // Handle submit success - auto dismiss after 2 seconds
    LaunchedEffect(submitSuccess) {
        if (submitSuccess) {
            kotlinx.coroutines.delay(2000)
            onDismiss()
        }
    }
    
    // Simulate submission process
    LaunchedEffect(isSubmitting) {
        if (isSubmitting) {
            kotlinx.coroutines.delay(1500)
            isSubmitting = false
            submitSuccess = true
        }
    }
    
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .fillMaxHeight(0.9f) // Allow more height for form
            .background(backgroundColor)
            .padding(horizontal = 24.dp)
            .verticalScroll(rememberScrollState())
            .imePadding(), // Add keyboard padding
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        // Top bar with close button (iOS style)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 8.dp),
            horizontalArrangement = Arrangement.End
        ) {
            IconButton(onClick = onDismiss) {
                Icon(
                    Icons.Default.Close,
                    contentDescription = "Close",
                    tint = iOSBlue
                )
            }
        }
        
        if (submitSuccess) {
            // Success State
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                modifier = Modifier.fillMaxWidth().padding(vertical = 40.dp)
            ) {
                Text(
                    text = "✅",
                    style = MaterialTheme.typography.displayMedium,
                    modifier = Modifier.padding(bottom = 16.dp)
                )
                Text(
                    text = "Request Submitted!",
                    style = MaterialTheme.typography.headlineMedium,
                    color = textColor,
                    textAlign = TextAlign.Center
                )
                Text(
                    text = "We'll review your request and get back to you soon.",
                    style = MaterialTheme.typography.bodyLarge,
                    color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(top = 8.dp)
                )
            }
        } else {
            // Form State
            // Title
            Text(
                text = "Request Access",
                style = MaterialTheme.typography.headlineLarge,
                color = textColor,
                modifier = Modifier.padding(bottom = 8.dp)
            )
            
            Text(
                text = "Fill out the form below to request access to the MFC app",
                style = MaterialTheme.typography.bodyLarge,
                color = if (isDarkMode) iOSSecondaryLabelDark else iOSSecondaryLabel,
                textAlign = TextAlign.Center,
                modifier = Modifier.padding(bottom = 32.dp)
            )
            
            // Form Fields
            Column(
                verticalArrangement = Arrangement.spacedBy(20.dp)
            ) {
                // First Name
                ModernTextField(
                    value = firstName,
                    onValueChange = { firstName = it },
                    placeholder = "First Name",
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Text),
                    isDarkMode = isDarkMode
                )
                
                // Last Name
                ModernTextField(
                    value = lastName,
                    onValueChange = { lastName = it },
                    placeholder = "Last Name",
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Text),
                    isDarkMode = isDarkMode
                )
                
                // Email
                ModernTextField(
                    value = email,
                    onValueChange = { email = it },
                    placeholder = "Email",
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email),
                    isDarkMode = isDarkMode
                )
                
                // Company
                ModernTextField(
                    value = company,
                    onValueChange = { company = it },
                    placeholder = "Company",
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Text),
                    isDarkMode = isDarkMode
                )
                
                // Reason for Access
                ModernTextField(
                    value = reason,
                    onValueChange = { reason = it },
                    placeholder = "Reason for requesting access",
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Text),
                    isDarkMode = isDarkMode,
                    isMultiLine = true
                )
            }
            
            Spacer(modifier = Modifier.height(32.dp))
            
            // Submit Button
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(56.dp)
            ) {
                Button(
                    onClick = {
                        isSubmitting = true
                        submitError = null
                    },
                    modifier = Modifier
                        .fillMaxSize()
                        .shadow(
                            elevation = 5.dp,
                            shape = RoundedCornerShape(15.dp),
                            ambientColor = Color.Black.copy(alpha = 0.1f),
                            spotColor = Color.Black.copy(alpha = 0.1f)
                        ),
                    enabled = isValidInput && !isSubmitting,
                    colors = ButtonDefaults.buttonColors(
                        containerColor = if (isValidInput) iOSBlue else Gray500,
                        contentColor = Color.White,
                        disabledContainerColor = Gray500,
                        disabledContentColor = Color.White
                    ),
                    shape = RoundedCornerShape(15.dp)
                ) {
                    if (isSubmitting) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(24.dp),
                            color = Color.White,
                            strokeWidth = 2.dp
                        )
                    } else {
                        Text(
                            text = "Submit Request",
                            style = MaterialTheme.typography.titleLarge.copy(
                                fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold
                            )
                        )
                    }
                }
            }
            
            // Error Text
            if (submitError != null) {
                Spacer(modifier = Modifier.height(10.dp))
                Text(
                    text = submitError ?: "",
                    style = MaterialTheme.typography.bodyMedium,
                    color = iOSRed,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }
        
        // Bottom padding
        Spacer(modifier = Modifier.height(32.dp))
    }
}

// Enhanced ModernTextField for multi-line support
@Composable
fun ModernTextField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    visualTransformation: androidx.compose.ui.text.input.VisualTransformation = androidx.compose.ui.text.input.VisualTransformation.None,
    isDarkMode: Boolean,
    isMultiLine: Boolean = false
) {
    val backgroundColor = if (isDarkMode) Gray800 else iOSGray6
    val textColor = if (isDarkMode) iOSLabelDark else iOSLabel
    val placeholderColor = if (isDarkMode) Gray400 else Gray600
    
    TextField(
        value = value,
        onValueChange = onValueChange,
        placeholder = {
            Text(
                text = placeholder,
                color = placeholderColor
            )
        },
        modifier = Modifier
            .fillMaxWidth()
            .let { if (isMultiLine) it.height(100.dp) else it }
            .shadow(
                elevation = 2.dp,
                shape = RoundedCornerShape(10.dp),
                ambientColor = Color.Black.copy(alpha = 0.05f),
                spotColor = Color.Black.copy(alpha = 0.05f)
            ),
        keyboardOptions = keyboardOptions,
        visualTransformation = visualTransformation,
        singleLine = !isMultiLine,
        maxLines = if (isMultiLine) 4 else 1,
        colors = TextFieldDefaults.colors(
            focusedTextColor = textColor,
            unfocusedTextColor = textColor,
            focusedContainerColor = backgroundColor,
            unfocusedContainerColor = backgroundColor,
            disabledContainerColor = backgroundColor,
            focusedIndicatorColor = Color.Transparent,
            unfocusedIndicatorColor = Color.Transparent,
            disabledIndicatorColor = Color.Transparent,
            errorIndicatorColor = Color.Transparent
        ),
        shape = RoundedCornerShape(10.dp),
        textStyle = MaterialTheme.typography.bodyLarge
    )
}

@Preview(showBackground = true)
@Composable
fun RequestAccessBottomSheetPreview() {
    MFCTheme {
        RequestAccessBottomSheet(
            onDismiss = {}
        )
    }
} 