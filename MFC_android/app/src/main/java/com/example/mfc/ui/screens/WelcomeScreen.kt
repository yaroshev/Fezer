package com.example.mfc.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.example.mfc.ui.theme.MFCTheme
import com.example.mfc.ui.theme.iOSBlue
import com.example.mfc.ui.theme.iOSLabel
import com.example.mfc.ui.theme.iOSLabelDark
import com.example.mfc.ui.theme.iOSSystemBackground
import com.example.mfc.ui.theme.iOSSystemBackgroundDark

@Composable
fun WelcomeScreen(
    onLoginClick: () -> Unit,
    onRequestAccessClick: () -> Unit
) {
    val isDarkMode = isSystemInDarkTheme()
    val backgroundColor = if (isDarkMode) iOSSystemBackgroundDark else iOSSystemBackground
    val textColor = if (isDarkMode) iOSLabelDark else iOSLabel
    val logoOuterColor = if (isDarkMode) Color.White else Color.Black
    val logoInnerColor = if (isDarkMode) Color.Black else Color.White
    
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(backgroundColor)
    ) {
        Column(
            modifier = Modifier.fillMaxSize(),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            // Top spacer
            Spacer(modifier = Modifier.weight(1f))
            
            // Logo and Company Name Section
            Row(
                modifier = Modifier.padding(horizontal = 24.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                // MFC Logo Box
                Box(
                    modifier = Modifier.size(80.dp),
                    contentAlignment = Alignment.Center
                ) {
                    // Outer black/white frame
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .background(logoOuterColor)
                    )
                    
                    // Inner white/black background
                    Box(
                        modifier = Modifier
                            .size(74.dp)
                            .background(logoInnerColor),
                        contentAlignment = Alignment.Center
                    ) {
                        // MFC Text
                        Text(
                            text = "MFC",
                            style = MaterialTheme.typography.headlineSmall,
                            color = logoOuterColor
                        )
                    }
                }
                
                // Company Name
                Text(
                    text = "MADNESS\nFORMING &\nCONSTRUCTION",
                    style = MaterialTheme.typography.headlineMedium,
                    color = textColor,
                    textAlign = TextAlign.Start,
                    lineHeight = MaterialTheme.typography.headlineMedium.fontSize * 0.9
                )
            }
            
            // Bottom spacer
            Spacer(modifier = Modifier.weight(1f))
            
            // Action Buttons
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp)
                    .padding(bottom = 40.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                // Login Button
                Button(
                    onClick = onLoginClick,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(56.dp)
                        .shadow(
                            elevation = 4.dp,
                            shape = RoundedCornerShape(12.dp),
                            ambientColor = Color.Black.copy(alpha = 0.1f),
                            spotColor = Color.Black.copy(alpha = 0.1f)
                        ),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = iOSBlue,
                        contentColor = Color.White
                    ),
                    shape = RoundedCornerShape(12.dp)
                ) {
                    Text(
                        text = "Login",
                        style = MaterialTheme.typography.titleLarge
                    )
                }
                
                // Request Access Button
                OutlinedButton(
                    onClick = onRequestAccessClick,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(56.dp),
                    colors = ButtonDefaults.outlinedButtonColors(
                        containerColor = Color.Transparent,
                        contentColor = iOSBlue
                    ),
                    border = ButtonDefaults.outlinedButtonBorder.copy(
                        width = 2.dp,
                        brush = androidx.compose.ui.graphics.SolidColor(iOSBlue)
                    ),
                    shape = RoundedCornerShape(12.dp)
                ) {
                    Text(
                        text = "Request Access",
                        style = MaterialTheme.typography.titleLarge
                    )
                }
            }
        }
    }
}

@Preview(showBackground = true)
@Composable
fun WelcomeScreenPreview() {
    MFCTheme {
        WelcomeScreen(
            onLoginClick = {},
            onRequestAccessClick = {}
        )
    }
}

@Preview(showBackground = true, uiMode = android.content.res.Configuration.UI_MODE_NIGHT_YES)
@Composable
fun WelcomeScreenDarkPreview() {
    MFCTheme {
        WelcomeScreen(
            onLoginClick = {},
            onRequestAccessClick = {}
        )
    }
} 