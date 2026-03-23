package me.fezer.ui.util

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Build
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImage
import coil.request.ImageRequest
import me.fezer.core.model.ItemStatus
import me.fezer.core.model.Tool
import me.fezer.core.util.resolveToolImageUrl

/**
 * Shared tool avatar composable. Uses resolved image URL (handles relative paths)
 * and ImageRequest with context so Coil uses the app's ImageLoader with auth headers.
 * Matches ProfileAvatar pattern for consistent image loading.
 */
@Composable
fun ToolAvatar(
    tool: Tool,
    modifier: Modifier = Modifier,
    size: Dp = 44.dp,
    statusColor: Color? = null,
    cornerRadius: Dp = 10.dp,
    useStatusBackground: Boolean = true,
) {
    val resolvedUrl = resolveToolImageUrl(tool.imageUrl)
    val color = statusColor ?: when (tool.statusEnum) {
        ItemStatus.AVAILABLE -> Color(0xFF34C759)
        ItemStatus.CHECKED_OUT -> Color(0xFFFF9500)
        ItemStatus.MAINTENANCE -> Color(0xFFFFCC00)
        ItemStatus.LOST -> Color(0xFFFF3B30)
    }
    val bgColor = if (useStatusBackground) color.copy(alpha = 0.2f)
        else MaterialTheme.colorScheme.surfaceVariant

    Box(
        modifier = modifier
            .size(size)
            .clip(RoundedCornerShape(cornerRadius))
            .background(bgColor),
        contentAlignment = Alignment.Center,
    ) {
        if (resolvedUrl != null) {
            AsyncImage(
                model = ImageRequest.Builder(LocalContext.current)
                    .data(resolvedUrl)
                    .crossfade(true)
                    .build(),
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier
                    .fillMaxSize()
                    .clip(RoundedCornerShape(cornerRadius)),
            )
        } else {
            Icon(
                imageVector = Icons.Default.Build,
                contentDescription = null,
                tint = if (useStatusBackground) color else MaterialTheme.colorScheme.primary,
                modifier = Modifier.size(size * 0.45f),
            )
        }
    }
}
