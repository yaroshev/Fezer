package me.fezer.ui.profile

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/**
 * Design tokens for Profile — mirrors iOS ProfileDesign.
 * Grouped background, elevated cards, dark mode contrast.
 */
object ProfileDesign {
    val cornerRadius = 16.dp
    val cornerShape = RoundedCornerShape(cornerRadius)

    @Composable
    fun cardBackground(): Color = MaterialTheme.colorScheme.surface

    @Composable
    fun pageBackground(): Color = MaterialTheme.colorScheme.surfaceVariant

    @Composable
    fun cardBorderColor(): Color =
        if (isSystemInDarkTheme()) {
            MaterialTheme.colorScheme.onSurface.copy(alpha = 0.1f)
        } else {
            Color.Transparent
        }
}
