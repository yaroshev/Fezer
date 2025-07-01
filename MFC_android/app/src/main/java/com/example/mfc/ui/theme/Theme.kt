package com.example.mfc.ui.theme

import android.os.Build
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext

private val DarkColorScheme = darkColorScheme(
    primary = iOSBlue,
    secondary = iOSBlue,
    tertiary = iOSRed,
    background = iOSSystemBackgroundDark,
    surface = Gray900,
    onPrimary = iOSSystemBackground,
    onSecondary = iOSSystemBackground,
    onTertiary = iOSSystemBackground,
    onBackground = iOSLabelDark,
    onSurface = iOSLabelDark,
)

private val LightColorScheme = lightColorScheme(
    primary = iOSBlue,
    secondary = iOSBlue,
    tertiary = iOSRed,
    background = iOSSystemBackground,
    surface = Gray50,
    onPrimary = iOSSystemBackground,
    onSecondary = iOSSystemBackground,
    onTertiary = iOSSystemBackground,
    onBackground = iOSLabel,
    onSurface = iOSLabel,
)

@Composable
fun MFCTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    // Dynamic color is available on Android 12+
    dynamicColor: Boolean = false,
    content: @Composable () -> Unit
) {
    val colorScheme = when {
        dynamicColor && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
            val context = LocalContext.current
            if (darkTheme) dynamicDarkColorScheme(context) else dynamicLightColorScheme(context)
        }

        darkTheme -> DarkColorScheme
        else -> LightColorScheme
    }

    MaterialTheme(
        colorScheme = colorScheme,
        typography = Typography,
        content = content
    )
} 