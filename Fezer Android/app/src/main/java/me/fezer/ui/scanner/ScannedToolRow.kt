package me.fezer.ui.scanner

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import me.fezer.core.model.ItemStatus
import me.fezer.core.model.Tool
import me.fezer.ui.util.ToolAvatar

@Composable
fun ScannedToolRow(
    tool: Tool,
    statusDisplay: String,
    onTap: () -> Unit,
    onRemove: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val isMyTool = tool.assignedTo == null
    val (bgColor, borderColor, statusColor) = when (tool.statusEnum) {
        ItemStatus.AVAILABLE -> Triple(
            Color(0xFFE8F5E9),
            Color(0xFF4CAF50).copy(alpha = 0.3f),
            Color(0xFF4CAF50),
        )
        ItemStatus.CHECKED_OUT -> Triple(
            Color(0xFFFFF3E0),
            Color(0xFFFF9800).copy(alpha = 0.3f),
            Color(0xFFFF9800),
        )
        ItemStatus.MAINTENANCE -> Triple(
            Color(0xFFFFF8E1),
            Color(0xFFE65100).copy(alpha = 0.3f),
            Color(0xFFE65100),
        )
        ItemStatus.LOST -> Triple(
            Color(0xFFFFEBEE),
            Color(0xFFF44336).copy(alpha = 0.3f),
            Color(0xFFF44336),
        )
    }

    val statusIcon = when (tool.statusEnum) {
        ItemStatus.AVAILABLE -> Icons.Default.Check
        ItemStatus.CHECKED_OUT -> if (isMyTool) Icons.Default.Person else Icons.Default.Person
        ItemStatus.MAINTENANCE -> Icons.Default.Warning
        ItemStatus.LOST -> Icons.Default.Warning
    }

    Surface(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClick = onTap),
        shape = RoundedCornerShape(12.dp),
        color = bgColor,
        border = androidx.compose.foundation.BorderStroke(1.dp, borderColor),
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            ToolAvatar(
                tool = tool,
                size = 36.dp,
                cornerRadius = 8.dp,
                useStatusBackground = false,
            )
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(
                    text = tool.name,
                    style = MaterialTheme.typography.bodyMedium,
                    fontWeight = FontWeight.SemiBold,
                    color = MaterialTheme.colorScheme.onSurface,
                    maxLines = 1,
                )
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Surface(
                        color = statusColor,
                        shape = RoundedCornerShape(6.dp),
                    ) {
                        Text(
                            text = statusDisplay,
                            style = MaterialTheme.typography.labelSmall,
                            color = Color.White,
                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
                        )
                    }
                    tool.category?.let { cat ->
                        Surface(
                            color = MaterialTheme.colorScheme.surfaceVariant,
                            shape = RoundedCornerShape(4.dp),
                        ) {
                            Text(
                                text = cat,
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp),
                            )
                        }
                    }
                }
            }
            Icon(
                imageVector = statusIcon,
                contentDescription = null,
                tint = statusColor,
                modifier = Modifier.size(24.dp),
            )
            IconButton(onClick = onRemove, modifier = Modifier.size(36.dp)) {
                Icon(
                    imageVector = Icons.Default.Close,
                    contentDescription = "Remove",
                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

