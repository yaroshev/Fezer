package com.example.mfc.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.mfc.auth.AuthViewModel
import com.example.mfc.ui.theme.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LoginBottomSheet(
    onDismiss: () -> Unit,
    authViewModel: AuthViewModel
) {
    var email by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    
    val authState by authViewModel.authState.collectAsStateWithLifecycle()
    val isValidInput = authViewModel.isValidInput(email, password)
    
    val isDarkMode = isSystemInDarkTheme()
    val backgroundColor = if (isDarkMode) iOSSystemBackgroundDark else iOSSystemBackground
    val textColor = if (isDarkMode) iOSLabelDark else iOSLabel
    
    // Keyboard and focus handling
    val keyboardController = LocalSoftwareKeyboardController.current
    val passwordFocusRequester = remember { FocusRequester() }
    
    // Handle authentication success - dismiss sheet
    LaunchedEffect(authState.isAuthenticated) {
        if (authState.isAuthenticated) {
            onDismiss()
        }
    }
    
    LazyColumn(
        modifier = Modifier
            .fillMaxWidth()
            .background(backgroundColor)
            .padding(horizontal = 24.dp)
            .navigationBarsPadding()
            .imePadding(), // This adds padding when keyboard appears
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        item {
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
        
        // Welcome Back Title
        Text(
            text = "Welcome Back",
            style = MaterialTheme.typography.headlineLarge,
            color = textColor,
            modifier = Modifier.padding(bottom = 32.dp)
        )
        
        // Input Fields Section
        Column(
            verticalArrangement = Arrangement.spacedBy(20.dp)
        ) {
            // Email Field
            ModernTextField(
                value = email,
                onValueChange = { email = it },
                placeholder = "Email",
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.Email,
                    imeAction = ImeAction.Next
                ),
                keyboardActions = KeyboardActions(
                    onNext = { passwordFocusRequester.requestFocus() }
                ),
                isDarkMode = isDarkMode
            )
            
            // Password Field
            ModernTextField(
                value = password,
                onValueChange = { password = it },
                placeholder = "Password",
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.Password,
                    imeAction = ImeAction.Done
                ),
                keyboardActions = KeyboardActions(
                    onDone = { 
                        keyboardController?.hide()
                        if (isValidInput && !authState.isLoading) {
                            authViewModel.clearError()
                            authViewModel.signIn(email, password)
                        }
                    }
                ),
                visualTransformation = PasswordVisualTransformation(),
                focusRequester = passwordFocusRequester,
                isDarkMode = isDarkMode
            )
        }
        
        Spacer(modifier = Modifier.height(32.dp))
        
        // Login Button
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(56.dp)
        ) {
            Button(
                onClick = {
                    authViewModel.clearError()
                    authViewModel.signIn(email, password)
                },
                modifier = Modifier
                    .fillMaxSize()
                    .shadow(
                        elevation = 5.dp,
                        shape = RoundedCornerShape(15.dp),
                        ambientColor = Color.Black.copy(alpha = 0.1f),
                        spotColor = Color.Black.copy(alpha = 0.1f)
                    ),
                enabled = isValidInput && !authState.isLoading,
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (isValidInput) iOSBlue else Gray500,
                    contentColor = Color.White,
                    disabledContainerColor = Gray500,
                    disabledContentColor = Color.White
                ),
                shape = RoundedCornerShape(15.dp)
            ) {
                if (authState.isLoading) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(24.dp),
                        color = Color.White,
                        strokeWidth = 2.dp
                    )
                } else {
                    Text(
                        text = "Login",
                        style = MaterialTheme.typography.titleLarge.copy(
                            fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold
                        )
                    )
                }
            }
        }
        
        // Error Text
        if (authState.error != null) {
            Spacer(modifier = Modifier.height(10.dp))
            Text(
                text = authState.error ?: "",
                style = MaterialTheme.typography.bodyMedium,
                color = iOSRed,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth()
            )
        }
        
        // Add extra space at the bottom to ensure content is visible above keyboard
        Spacer(modifier = Modifier.height(32.dp))
        }
    }
}

@Composable
fun ModernTextField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    keyboardActions: KeyboardActions = KeyboardActions.Default,
    visualTransformation: androidx.compose.ui.text.input.VisualTransformation = androidx.compose.ui.text.input.VisualTransformation.None,
    focusRequester: FocusRequester? = null,
    isDarkMode: Boolean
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
            .then(focusRequester?.let { Modifier.focusRequester(it) } ?: Modifier)
            .shadow(
                elevation = 2.dp,
                shape = RoundedCornerShape(10.dp),
                ambientColor = Color.Black.copy(alpha = 0.05f),
                spotColor = Color.Black.copy(alpha = 0.05f)
            ),
        keyboardOptions = keyboardOptions,
        keyboardActions = keyboardActions,
        visualTransformation = visualTransformation,
        singleLine = true,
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
fun LoginBottomSheetPreview() {
    MFCTheme {
        LoginBottomSheetContent(
            onDismiss = {},
            isLoading = false,
            error = null,
            onLogin = { _, _ -> }
        )
    }
}

// Separate content composable for previews
@Composable
private fun LoginBottomSheetContent(
    onDismiss: () -> Unit,
    isLoading: Boolean,
    error: String?,
    onLogin: (String, String) -> Unit
) {
    var email by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    
    val isValidInput = email.isNotEmpty() && email.contains("@") && password.isNotEmpty()
    
    val isDarkMode = isSystemInDarkTheme()
    val backgroundColor = if (isDarkMode) iOSSystemBackgroundDark else iOSSystemBackground
    val textColor = if (isDarkMode) iOSLabelDark else iOSLabel
    
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(backgroundColor)
            .padding(horizontal = 24.dp)
            .padding(bottom = 32.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        // Top bar with close button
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
        
        // Welcome Back Title
        Text(
            text = "Welcome Back",
            style = MaterialTheme.typography.headlineLarge,
            color = textColor,
            modifier = Modifier.padding(bottom = 32.dp)
        )
        
        // Input Fields
        Column(
            verticalArrangement = Arrangement.spacedBy(20.dp)
        ) {
            ModernTextField(
                value = email,
                onValueChange = { email = it },
                placeholder = "Email",
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email),
                isDarkMode = isDarkMode
            )
            
            ModernTextField(
                value = password,
                onValueChange = { password = it },
                placeholder = "Password",
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
                visualTransformation = PasswordVisualTransformation(),
                isDarkMode = isDarkMode
            )
        }
        
        Spacer(modifier = Modifier.height(32.dp))
        
        // Login Button
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(56.dp)
        ) {
            Button(
                onClick = { onLogin(email, password) },
                modifier = Modifier
                    .fillMaxSize()
                    .shadow(
                        elevation = 5.dp,
                        shape = RoundedCornerShape(15.dp)
                    ),
                enabled = isValidInput && !isLoading,
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (isValidInput) iOSBlue else Gray500,
                    contentColor = Color.White
                ),
                shape = RoundedCornerShape(15.dp)
            ) {
                if (isLoading) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(24.dp),
                        color = Color.White,
                        strokeWidth = 2.dp
                    )
                } else {
                    Text(
                        text = "Login",
                        style = MaterialTheme.typography.titleLarge.copy(
                            fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold
                        )
                    )
                }
            }
        }
        
        // Error Text
        if (error != null) {
            Spacer(modifier = Modifier.height(10.dp))
            Text(
                text = error,
                style = MaterialTheme.typography.bodyMedium,
                color = iOSRed,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
} 