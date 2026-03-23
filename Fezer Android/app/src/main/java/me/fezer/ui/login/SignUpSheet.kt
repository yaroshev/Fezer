package me.fezer.ui.login

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextFieldDefaults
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
import androidx.compose.ui.unit.dp
import me.fezer.R
import me.fezer.auth.AuthManager
import me.fezer.ui.util.rememberAssetImageBitmap

@Composable
fun SignUpSheet(onDismiss: () -> Unit) {
    val authState by AuthManager.state.collectAsState()
    val focusManager = LocalFocusManager.current
    val dark = isSystemInDarkTheme()

    var email by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var confirmPassword by remember { mutableStateOf("") }
    var firstName by remember { mutableStateOf("") }
    var lastName by remember { mutableStateOf("") }
    var phoneNumber by remember { mutableStateOf("") }

    LaunchedEffect(authState.isAuthenticated) {
        if (authState.isAuthenticated) onDismiss()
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
            .navigationBarsPadding()
            .imePadding()
            .padding(bottom = 16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp)
                .padding(top = 6.dp),
            horizontalArrangement = Arrangement.End,
        ) {
            TextButton(onClick = onDismiss) {
                Text("Cancel", color = MaterialTheme.colorScheme.primary)
            }
        }

        Text(
            text = "Create your account",
            style = MaterialTheme.typography.headlineLarge.copy(fontWeight = FontWeight.Bold),
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 8.dp, bottom = 4.dp)
                .padding(horizontal = 16.dp),
        )

        SocialAuthButton(
            title = "Continue with Google",
            leading = {
                val google = rememberAssetImageBitmap("google_logo.png")
                if (google != null) {
                    Image(
                        bitmap = google,
                        contentDescription = "Google",
                        modifier = Modifier.size(42.dp),
                    )
                }
            },
            enabled = !authState.isLoading,
            dark = dark,
            onClick = {
                focusManager.clearFocus()
                AuthManager.signInWithGoogle()
            },
        )

        SocialAuthButton(
            title = "Continue with Apple",
            leading = {
                Icon(
                    painter = painterResource(R.drawable.ic_apple_logo),
                    contentDescription = "Apple",
                    modifier = Modifier.size(40.dp),
                    tint = MaterialTheme.colorScheme.onBackground,
                )
            },
            enabled = !authState.isLoading,
            dark = dark,
            onClick = {
                focusManager.clearFocus()
                AuthManager.signInWithApple()
            },
        )

        OrDivider(modifier = Modifier.padding(horizontal = 16.dp), dark = dark)

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
                ModernTextField(
                    value = firstName,
                    onValueChange = { firstName = it },
                    label = "First name",
                    dark = dark,
                    modifier = Modifier.weight(1f),
                )
                ModernTextField(
                    value = lastName,
                    onValueChange = { lastName = it },
                    label = "Last name",
                    dark = dark,
                    modifier = Modifier.weight(1f),
                )
            }

            ModernTextField(
                value = email,
                onValueChange = { email = it },
                label = "Email",
                dark = dark,
                modifier = Modifier.fillMaxWidth(),
            )

            ModernTextField(
                value = phoneNumber,
                onValueChange = { phoneNumber = it },
                label = "Phone (optional)",
                dark = dark,
                modifier = Modifier.fillMaxWidth(),
            )

            ModernPasswordField(
                value = password,
                onValueChange = { password = it },
                label = "Password",
                dark = dark,
                modifier = Modifier.fillMaxWidth(),
            )

            ModernPasswordField(
                value = confirmPassword,
                onValueChange = { confirmPassword = it },
                label = "Confirm password",
                dark = dark,
                modifier = Modifier.fillMaxWidth(),
            )
        }

        val isValidInput =
            email.contains("@") && email.contains(".") &&
                password.length >= 8 &&
                confirmPassword.isNotEmpty() &&
                confirmPassword == password

        Button(
            onClick = {
                focusManager.clearFocus()
                AuthManager.signUp(
                    email = email.trim(),
                    password = password,
                    firstName = firstName.trim().ifBlank { null },
                    lastName = lastName.trim().ifBlank { null },
                    phoneNumber = phoneNumber.trim().ifBlank { null },
                )
            },
            enabled = isValidInput && !authState.isLoading,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp)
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
                text = "Sign Up",
                fontWeight = FontWeight.SemiBold,
                modifier = Modifier.padding(vertical = 6.dp),
            )
        }

        if (authState.errorMessage != null) {
            Text(
                text = authState.errorMessage ?: "",
                color = Color.Red,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(horizontal = 16.dp),
            )
        }

        Spacer(Modifier.height(6.dp))
    }
}

@Composable
private fun SocialAuthButton(
    title: String,
    leading: @Composable () -> Unit,
    enabled: Boolean,
    dark: Boolean,
    onClick: () -> Unit,
) {
    val secondaryBg = if (dark) Color(0xFF1C1C1E) else Color(0xFFF2F2F7)
    val border = if (dark) Color(0x33FFFFFF) else Color(0x1A000000)

    Button(
        onClick = onClick,
        enabled = enabled,
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp),
        shape = RoundedCornerShape(12.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = secondaryBg,
            contentColor = MaterialTheme.colorScheme.onBackground,
            disabledContainerColor = secondaryBg.copy(alpha = 0.6f),
        ),
        border = BorderStroke(1.dp, border),
        elevation = ButtonDefaults.buttonElevation(defaultElevation = 0.dp),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.Center,
        ) {
            Box(modifier = Modifier.size(42.dp), contentAlignment = Alignment.Center) { leading() }
            Spacer(Modifier.size(12.dp))
            Text(title, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
private fun OrDivider(modifier: Modifier = Modifier, dark: Boolean) {
    val line = if (dark) Color(0x33FFFFFF) else Color(0xFFE5E5EA)
    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        HorizontalDivider(modifier = Modifier.weight(1f), color = line)
        Text(
            text = "or",
            modifier = Modifier.padding(horizontal = 10.dp),
            color = Color.Gray,
            style = MaterialTheme.typography.bodyMedium,
        )
        HorizontalDivider(modifier = Modifier.weight(1f), color = line)
    }
}

@Composable
private fun ModernTextField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    dark: Boolean,
    modifier: Modifier,
) {
    val secondaryBg = if (dark) Color(0xFF1C1C1E) else Color(0xFFF2F2F7)
    val border = if (dark) Color(0x33FFFFFF) else Color(0x26000000)
    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        label = { Text(label) },
        modifier = modifier,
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

@Composable
private fun ModernPasswordField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    dark: Boolean,
    modifier: Modifier,
) {
    val secondaryBg = if (dark) Color(0xFF1C1C1E) else Color(0xFFF2F2F7)
    val border = if (dark) Color(0x33FFFFFF) else Color(0x26000000)
    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        label = { Text(label) },
        modifier = modifier,
        singleLine = true,
        visualTransformation = PasswordVisualTransformation(),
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

