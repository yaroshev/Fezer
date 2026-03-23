package me.fezer.ui.login

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import me.fezer.R
import me.fezer.auth.AuthManager
import me.fezer.ui.util.rememberAssetImageBitmap

@Composable
fun LoginSheet(onDismiss: () -> Unit) {
    val authState by AuthManager.state.collectAsState()
    val focusManager = LocalFocusManager.current
    val dark = isSystemInDarkTheme()

    var email by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var isSendingReset by remember { mutableStateOf(false) }
    var showResetSent by remember { mutableStateOf(false) }
    var resetError by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(authState.isAuthenticated) {
        if (authState.isAuthenticated) onDismiss()
    }

    if (showResetSent) {
        AlertDialog(
            onDismissRequest = { showResetSent = false },
            title = { Text("Reset link sent") },
            text = { Text("We've emailed a password reset link to $email. Check your inbox.") },
            confirmButton = {
                TextButton(onClick = { showResetSent = false }) { Text("OK") }
            },
        )
    }

    if (resetError != null) {
        AlertDialog(
            onDismissRequest = { resetError = null },
            title = { Text("Couldn't send reset link") },
            text = { Text(resetError ?: "Unknown error") },
            confirmButton = {
                TextButton(onClick = { resetError = null }) { Text("OK") }
            },
        )
    }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(MaterialTheme.colorScheme.background)
            .clickable(
                indication = null,
                interactionSource = remember { MutableInteractionSource() },
            ) { focusManager.clearFocus() }
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp)
            .navigationBarsPadding()
            .imePadding()
            .padding(bottom = 16.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 6.dp),
            horizontalArrangement = Arrangement.End,
        ) {
            TextButton(onClick = onDismiss) {
                Text("Cancel", color = MaterialTheme.colorScheme.primary)
            }
        }

        Text(
            text = "Welcome Back",
            style = MaterialTheme.typography.headlineLarge.copy(fontWeight = FontWeight.Bold),
            modifier = Modifier.padding(top = 10.dp, start = 4.dp),
        )

        Column(
            modifier = Modifier.fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            ModernTextField(
                value = email,
                onValueChange = { email = it },
                label = "Email",
                visualTransformation = VisualTransformation.None,
            )
            ModernTextField(
                value = password,
                onValueChange = { password = it },
                label = "Password",
                visualTransformation = PasswordVisualTransformation(),
            )
        }

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val isValidInput = email.isNotBlank() && password.isNotBlank() && email.contains("@")
            val canLogin = isValidInput && !authState.isLoading

            Button(
                onClick = {
                    focusManager.clearFocus()
                    AuthManager.signIn(email = email, password = password)
                },
                enabled = canLogin,
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(15.dp)),
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (isValidInput) MaterialTheme.colorScheme.primary else Color.Gray.copy(alpha = 0.5f),
                    contentColor = Color.White,
                    disabledContainerColor = Color.Gray.copy(alpha = 0.5f),
                    disabledContentColor = Color.White,
                ),
            ) {
                if (authState.isLoading) {
                    CircularProgressIndicator(
                        color = Color.White,
                        strokeWidth = 2.dp,
                        modifier = Modifier.size(18.dp),
                    )
                    Spacer(Modifier.size(10.dp))
                }
                Text(
                    text = "Login",
                    fontWeight = FontWeight.SemiBold,
                    modifier = Modifier.padding(vertical = 6.dp),
                )
            }

            SocialIconButton(
                assetFileName = "google_logo.png",
                fallbackIconRes = null,
                enabled = !authState.isLoading,
                dark = dark,
                onClick = {
                    focusManager.clearFocus()
                    AuthManager.signInWithGoogle()
                },
            )

            SocialIconButton(
                assetFileName = null,
                fallbackIconRes = R.drawable.ic_apple_logo,
                enabled = !authState.isLoading,
                dark = dark,
                onClick = {
                    focusManager.clearFocus()
                    AuthManager.signInWithApple()
                },
            )
        }

        val isValidEmail = email.isNotBlank() && email.contains("@")
        Text(
            text = if (isSendingReset) "Sending reset link…" else "Trouble signing in?",
            style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold),
            color = if (isValidEmail) MaterialTheme.colorScheme.primary else Color.Gray,
            modifier = Modifier
                .align(Alignment.CenterHorizontally)
                .clip(RoundedCornerShape(8.dp))
                .clickable(
                    enabled = isValidEmail && !isSendingReset && !authState.isLoading,
                    indication = null,
                    interactionSource = remember { MutableInteractionSource() },
                ) {
                    isSendingReset = true
                    resetError = null
                    AuthManager.sendPasswordReset(
                        email = email,
                        onSuccess = {
                            isSendingReset = false
                            showResetSent = true
                        },
                        onError = { msg ->
                            isSendingReset = false
                            resetError = msg
                        },
                    )
                }
                .padding(vertical = 6.dp, horizontal = 10.dp),
        )

        if (authState.errorMessage != null) {
            Text(
                text = authState.errorMessage ?: "",
                color = Color.Red,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(top = 6.dp, start = 4.dp),
            )
        }

        Spacer(Modifier.height(6.dp))
    }
}

@Composable
private fun SocialIconButton(
    assetFileName: String?,
    fallbackIconRes: Int?,
    enabled: Boolean,
    dark: Boolean,
    onClick: () -> Unit,
) {
    val secondaryBg = if (dark) Color(0xFF1C1C1E) else Color(0xFFF2F2F7)
    val border = if (dark) Color(0x33FFFFFF) else Color(0x1A000000) // subtle separator-like stroke
    val bitmap = assetFileName?.let { rememberAssetImageBitmap(it) }

    Button(
        onClick = onClick,
        enabled = enabled,
        modifier = Modifier.size(64.dp),
        shape = RoundedCornerShape(12.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = secondaryBg,
            contentColor = MaterialTheme.colorScheme.onBackground,
            disabledContainerColor = secondaryBg.copy(alpha = 0.6f),
        ),
        border = BorderStroke(1.dp, border),
        contentPadding = ButtonDefaults.ContentPadding,
        elevation = ButtonDefaults.buttonElevation(defaultElevation = 0.dp),
    ) {
        Box(contentAlignment = Alignment.Center) {
            when {
                bitmap != null -> Image(
                    bitmap = bitmap,
                    contentDescription = assetFileName,
                    modifier = Modifier.size(42.dp),
                )
                fallbackIconRes != null -> Icon(
                    painter = painterResource(fallbackIconRes),
                    contentDescription = "social",
                    modifier = Modifier.size(40.dp),
                    tint = MaterialTheme.colorScheme.onBackground,
                )
                else -> Icon(
                    painter = painterResource(android.R.drawable.ic_menu_view),
                    contentDescription = "social",
                    modifier = Modifier.size(40.dp),
                    tint = MaterialTheme.colorScheme.onBackground,
                )
            }
        }
    }
}

@Composable
private fun ModernTextField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    visualTransformation: VisualTransformation,
) {
    val dark = isSystemInDarkTheme()
    val secondaryBg = if (dark) Color(0xFF1C1C1E) else Color(0xFFF2F2F7)
    val border = if (dark) Color(0x33FFFFFF) else Color(0x26000000)

    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        label = { Text(label) },
        modifier = Modifier.fillMaxWidth(),
        visualTransformation = visualTransformation,
        singleLine = true,
        colors = TextFieldDefaults.colors(
            focusedContainerColor = secondaryBg,
            unfocusedContainerColor = secondaryBg,
            disabledContainerColor = secondaryBg,
            focusedIndicatorColor = border,
            unfocusedIndicatorColor = border,
            cursorColor = MaterialTheme.colorScheme.primary,
        ),
        shape = RoundedCornerShape(10.dp),
    )
}

