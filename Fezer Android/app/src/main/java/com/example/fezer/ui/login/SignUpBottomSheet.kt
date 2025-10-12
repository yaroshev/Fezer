package com.example.fezer.ui.login

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Divider
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SheetState
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.Alignment
import androidx.compose.material3.Icon
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Public
import androidx.compose.material.icons.filled.PhoneIphone
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SignUpBottomSheet(
    visible: Boolean,
    onDismiss: () -> Unit,
    onSignUp: (email: String, password: String, firstName: String?, lastName: String?, phoneNumber: String?) -> Unit,
    onGoogleSignIn: () -> Unit = {},
    onAppleSignIn: () -> Unit = {},
    isLoading: Boolean = false,
    error: String? = null,
) {
    val sheetState: SheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    if (!visible) return

    LaunchedEffect(visible) {
        if (visible) {
            sheetState.expand()
        }
    }

    val (firstName, setFirstName) = remember { mutableStateOf("") }
    val (lastName, setLastName) = remember { mutableStateOf("") }
    val (email, setEmail) = remember { mutableStateOf("") }
    val (phone, setPhone) = remember { mutableStateOf("") }
    val (password, setPassword) = remember { mutableStateOf("") }
    val (confirmPassword, setConfirmPassword) = remember { mutableStateOf("") }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 24.dp)) {
            Text(text = "Create your account")
            Spacer(modifier = Modifier.height(16.dp))

            // OAuth buttons
            Button(
                onClick = { onGoogleSignIn() },
                enabled = !isLoading,
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier.fillMaxWidth(),
                colors = ButtonDefaults.buttonColors()
            ) {
                Icon(imageVector = Icons.Filled.Public, contentDescription = null)
                Spacer(modifier = Modifier.height(0.dp).padding(horizontal = 6.dp))
                Text(text = "Continue with Google")
            }
            Spacer(modifier = Modifier.height(12.dp))
            Button(
                onClick = { onAppleSignIn() },
                enabled = !isLoading,
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier.fillMaxWidth(),
                colors = ButtonDefaults.buttonColors()
            ) {
                Icon(imageVector = Icons.Filled.PhoneIphone, contentDescription = null)
                Spacer(modifier = Modifier.height(0.dp).padding(horizontal = 6.dp))
                Text(text = "Continue with Apple")
            }

            Spacer(modifier = Modifier.height(16.dp))
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                Divider(modifier = Modifier.weight(1f))
                Text(text = "or", modifier = Modifier.padding(horizontal = 8.dp))
                Divider(modifier = Modifier.weight(1f))
            }
            Spacer(modifier = Modifier.height(12.dp))

            Row(modifier = Modifier.fillMaxWidth()) {
                OutlinedTextField(
                    value = firstName,
                    onValueChange = setFirstName,
                    label = { Text("First name") },
                    singleLine = true,
                    enabled = !isLoading,
                    modifier = Modifier.weight(1f)
                )
                Spacer(modifier = Modifier.height(0.dp).padding(horizontal = 6.dp))
                OutlinedTextField(
                    value = lastName,
                    onValueChange = setLastName,
                    label = { Text("Last name") },
                    singleLine = true,
                    enabled = !isLoading,
                    modifier = Modifier.weight(1f)
                )
            }
            Spacer(modifier = Modifier.height(12.dp))

            OutlinedTextField(
                value = email,
                onValueChange = setEmail,
                label = { Text("Email") },
                singleLine = true,
                enabled = !isLoading,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(12.dp))
            OutlinedTextField(
                value = phone,
                onValueChange = setPhone,
                label = { Text("Phone (optional)") },
                singleLine = true,
                enabled = !isLoading,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(12.dp))
            OutlinedTextField(
                value = password,
                onValueChange = setPassword,
                label = { Text("Password") },
                singleLine = true,
                visualTransformation = PasswordVisualTransformation(),
                enabled = !isLoading,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(12.dp))
            OutlinedTextField(
                value = confirmPassword,
                onValueChange = setConfirmPassword,
                label = { Text("Confirm password") },
                singleLine = true,
                visualTransformation = PasswordVisualTransformation(),
                enabled = !isLoading,
                modifier = Modifier.fillMaxWidth()
            )

            Spacer(modifier = Modifier.height(16.dp))
            Button(
                onClick = {
                    onSignUp(
                        email.trim(),
                        password,
                        firstName.trim().ifBlank { null },
                        lastName.trim().ifBlank { null },
                        phone.trim().ifBlank { null }
                    )
                },
                enabled = isValid(email, password, confirmPassword) && !isLoading,
                shape = RoundedCornerShape(15.dp),
                modifier = Modifier.fillMaxWidth(),
                colors = ButtonDefaults.buttonColors()
            ) {
                Text(if (isLoading) "Signing up..." else "Sign Up")
            }

            Spacer(modifier = Modifier.height(8.dp))

            if (!error.isNullOrBlank()) {
                Text(text = error, color = androidx.compose.material3.MaterialTheme.colorScheme.error)
                Spacer(modifier = Modifier.height(8.dp))
            }
        }
    }
}

private fun isValid(email: String, password: String, confirm: String): Boolean {
    val emailOk = email.contains("@") && email.contains(".")
    val pwOk = password.length >= 8
    val confirmOk = confirm.isNotBlank() && confirm == password
    return emailOk && pwOk && confirmOk
}


