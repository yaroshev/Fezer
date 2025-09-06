package com.example.fezer.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

// Color tokens based on UI_DESIGN.md
private val PrimaryBlueLight = Color(0xFF0055FF)
private val PrimaryBlueDark = Color(0xFF3385FF)
private val SecondaryBlueLight = Color(0xFF003399)
private val SecondaryBlueDark = Color(0xFF4D88FF)

private val AccentOrangeLight = Color(0xFFFF6600)
private val AccentOrangeDark = Color(0xFFFF8533)
private val AccentGreenLight = Color(0xFF00CC66)
private val AccentGreenDark = Color(0xFF33FF99)

private val BackgroundLight = Color(0xFFF5F5F7)
private val BackgroundDark = Color(0xFF1C1C1E)
private val CardBackgroundLight = Color(0xFFFFFFFF)
private val CardBackgroundDark = Color(0xFF2C2C2E)
private val TextPrimaryLight = Color(0xFF000000)
private val TextPrimaryDark = Color(0xFFFFFFFF)
private val TextSecondaryLight = Color(0xFF6E6E73)
private val TextSecondaryDark = Color(0xFFA1A1A6)
private val DividerLight = Color(0xFFE5E5EA)
private val DividerDark = Color(0xFF38383A)

private val SuccessLight = Color(0xFF34C759)
private val SuccessDark = Color(0xFF30D158)
private val WarningLight = Color(0xFFFF9500)
private val WarningDark = Color(0xFFFFD60A)
private val ErrorLight = Color(0xFFFF3B30)
private val ErrorDark = Color(0xFFFF453A)
private val InfoLight = Color(0xFF0084FF)
private val InfoDark = Color(0xFF0A84FF)

private fun fezerLightColorScheme(): ColorScheme = lightColorScheme(
    primary = PrimaryBlueLight,
    onPrimary = Color.White,
    primaryContainer = SecondaryBlueLight,
    onPrimaryContainer = Color.White,
    secondary = SecondaryBlueLight,
    onSecondary = Color.White,
    background = BackgroundLight,
    onBackground = TextPrimaryLight,
    surface = CardBackgroundLight,
    onSurface = TextPrimaryLight,
    surfaceVariant = DividerLight,
    onSurfaceVariant = TextSecondaryLight,
    error = ErrorLight,
    onError = Color.White,
)

private fun fezerDarkColorScheme(): ColorScheme = darkColorScheme(
    primary = PrimaryBlueDark,
    onPrimary = Color.Black,
    primaryContainer = SecondaryBlueDark,
    onPrimaryContainer = Color.Black,
    secondary = SecondaryBlueDark,
    onSecondary = Color.Black,
    background = BackgroundDark,
    onBackground = TextPrimaryDark,
    surface = CardBackgroundDark,
    onSurface = TextPrimaryDark,
    surfaceVariant = DividerDark,
    onSurfaceVariant = TextSecondaryDark,
    error = ErrorDark,
    onError = Color.Black,
)

@Composable
fun FezerTheme(
    useDarkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    val colors = if (useDarkTheme) fezerDarkColorScheme() else fezerLightColorScheme()
    MaterialTheme(
        colorScheme = colors,
        typography = MaterialTheme.typography,
        content = content
    )
}


