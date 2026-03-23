package me.fezer.ui.scanner

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Error
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.material.icons.filled.Build
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import me.fezer.core.model.Tool

private val dragHandleHeightDp = 40.dp

@Composable
fun ScannerSheet(
    scannedTools: List<Tool>,
    isLoading: Boolean,
    errorMessage: String?,
    successMessage: String?,
    restrictedTool: me.fezer.core.model.ResolvedScannedTool?,
    availableTools: List<Tool>,
    myTools: List<Tool>,
    othersTools: List<Tool>,
    brokenTools: List<Tool>,
    statusDisplay: (Tool) -> String,
    onTakeAvailable: () -> Unit,
    onReturnMine: () -> Unit,
    onRequestSwap: () -> Unit,
    onRemoveTool: (Tool) -> Unit,
    onToolTap: (Tool) -> Unit,
    onRequestJoin: (me.fezer.core.model.ResolvedScannedTool) -> Unit,
    onDismissRestricted: () -> Unit,
    onInspectDamaged: () -> Unit,
    sheetHeightDp: Dp,
    hiddenHeightDp: Dp,
    minHeightDp: Dp,
    maxHeightDp: Dp,
    onSheetHeightChange: (Dp) -> Unit,
    modifier: Modifier = Modifier,
) {
    val density = LocalDensity.current
    val isHidden = with(density) { sheetHeightDp.toPx() <= hiddenHeightDp.toPx() + 20 }

    val hiddenPx = with(density) { hiddenHeightDp.toPx() }
    val minPx = with(density) { minHeightDp.toPx() }
    val maxPx = with(density) { maxHeightDp.toPx() }

    val sheetHeightDpRef = rememberUpdatedState(sheetHeightDp)
    var dragStartHeightPx by remember { mutableFloatStateOf(0f) }
    var accumulatedDragPx by remember { mutableFloatStateOf(0f) }

    Column(
        modifier = modifier
            .height(sheetHeightDp)
            .fillMaxWidth()
            .clip(RoundedCornerShape(topStart = 16.dp, topEnd = 16.dp))
            .background(MaterialTheme.colorScheme.surface)
            .padding(top = 6.dp),
    ) {
        // Drag handle (matches iOS) - swipe up/down to expand/collapse
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(if (isHidden) 80.dp else dragHandleHeightDp)
                .pointerInput(hiddenPx, minPx, maxPx) {
                    detectVerticalDragGestures(
                        onDragStart = {
                            dragStartHeightPx = with(density) { sheetHeightDpRef.value.toPx() }
                            accumulatedDragPx = 0f
                        },
                        onDragEnd = {
                            val currentPx = dragStartHeightPx - accumulatedDragPx
                            val targets = listOf(hiddenPx, minPx, maxPx)
                            val snapped = targets.minByOrNull { kotlin.math.abs(it - currentPx) } ?: minPx
                            onSheetHeightChange(with(density) { snapped.toDp() })
                            accumulatedDragPx = 0f
                        },
                        onVerticalDrag = { change, dragAmount ->
                            change.consume()
                            accumulatedDragPx += dragAmount
                            val newPx = (dragStartHeightPx - accumulatedDragPx).coerceIn(hiddenPx, maxPx)
                            onSheetHeightChange(with(density) { newPx.toDp() })
                        },
                    )
                },
            contentAlignment = Alignment.Center,
        ) {
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Box(
                    modifier = Modifier
                        .size(40.dp, 6.dp)
                        .clip(CircleShape)
                        .background(MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f)),
                )
                if (isHidden) {
                    Spacer(modifier = Modifier.height(12.dp))
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 20.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        if (scannedTools.isEmpty()) {
                            Icon(
                                imageVector = Icons.Default.QrCodeScanner,
                                contentDescription = null,
                                modifier = Modifier.size(24.dp),
                                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                            Text(
                                text = "Swipe up to scan tools",
                                style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        } else {
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(Color(0xFFFF9800).copy(alpha = 0.12f))
                                    .padding(horizontal = 12.dp, vertical = 6.dp),
                            ) {
                                Row(
                                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Icon(
                                        imageVector = Icons.Default.Build,
                                        contentDescription = null,
                                        modifier = Modifier.size(16.dp),
                                        tint = Color(0xFFFF9800),
                                    )
                                    Text(
                                        text = "${scannedTools.size}",
                                        style = MaterialTheme.typography.titleSmall,
                                        color = Color(0xFFFF9800),
                                    )
                                }
                            }
                            Column {
                                Text(
                                    text = "Items scanned",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                )
                                Text(
                                    text = "${scannedTools.size} tools",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                )
                            }
                            Spacer(modifier = Modifier.weight(1f))
                        }
                    }
                } else {
                    Spacer(modifier = Modifier.height(12.dp))
                    HorizontalDivider(modifier = Modifier.padding(horizontal = 20.dp))
                }
            }
        }

        if (!isHidden) {
            Column(
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 16.dp),
            ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "Scanned Items",
                    style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.onSurface,
                )
                if (scannedTools.isNotEmpty()) {
                    Text(
                        text = "${scannedTools.size} total",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }

            when {
                isLoading -> Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(100.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        CircularProgressIndicator(modifier = Modifier.size(32.dp))
                        Spacer(modifier = Modifier.height(8.dp))
                        Text(
                            text = "Scanning...",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
                restrictedTool != null -> RestrictedToolCard(
                    resolved = restrictedTool,
                    onRequestJoin = { onRequestJoin(restrictedTool) },
                    onDismiss = onDismissRestricted,
                    modifier = Modifier.padding(vertical = 16.dp),
                )
                scannedTools.isEmpty() -> Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(120.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Icon(
                            imageVector = Icons.Default.QrCodeScanner,
                            contentDescription = null,
                            modifier = Modifier.size(50.dp),
                            tint = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                        Spacer(modifier = Modifier.height(16.dp))
                        Text(
                            text = "Scan any tool QR code",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurface,
                        )
                    }
                }
                else -> Column(
                    modifier = Modifier.padding(vertical = 16.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Icon(
                            imageVector = Icons.Default.Build,
                            contentDescription = null,
                            tint = Color(0xFFFF9800),
                            modifier = Modifier.size(20.dp),
                        )
                        Text(
                            text = "Tools (${scannedTools.size})",
                            style = MaterialTheme.typography.titleSmall,
                            color = MaterialTheme.colorScheme.onSurface,
                        )
                    }

                    if (availableTools.isNotEmpty()) {
                        ToolSection(
                            title = "Available (${availableTools.size})",
                            tools = availableTools,
                            buttonText = "Take ${availableTools.size} Tools",
                            color = Color(0xFF4CAF50),
                            statusDisplay = statusDisplay,
                            onAction = onTakeAvailable,
                            onToolTap = onToolTap,
                            onRemove = onRemoveTool,
                        )
                    }
                    if (myTools.isNotEmpty()) {
                        ToolSection(
                            title = "Mine (${myTools.size})",
                            tools = myTools,
                            buttonText = "Return ${myTools.size} Tools",
                            color = Color(0xFFFF9800),
                            statusDisplay = statusDisplay,
                            onAction = onReturnMine,
                            onToolTap = onToolTap,
                            onRemove = onRemoveTool,
                        )
                    }
                    if (othersTools.isNotEmpty()) {
                        ToolSection(
                            title = "In Use (${othersTools.size})",
                            tools = othersTools,
                            buttonText = "Request Swap (${othersTools.size})",
                            color = Color(0xFFFF9800),
                            statusDisplay = statusDisplay,
                            onAction = onRequestSwap,
                            onToolTap = onToolTap,
                            onRemove = onRemoveTool,
                        )
                    }
                    if (brokenTools.isNotEmpty()) {
                        ToolSection(
                            title = "Damaged (${brokenTools.size})",
                            tools = brokenTools,
                            buttonText = "Inspect ${brokenTools.size} Damaged",
                            color = Color(0xFFE65100),
                            statusDisplay = statusDisplay,
                            onAction = onInspectDamaged,
                            onToolTap = onToolTap,
                            onRemove = onRemoveTool,
                        )
                    }
                }
            }

            successMessage?.let { msg ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 8.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .background(Color(0xFF4CAF50).copy(alpha = 0.1f))
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Icon(
                        imageVector = Icons.Default.CheckCircle,
                        contentDescription = null,
                        tint = Color(0xFF4CAF50),
                        modifier = Modifier.size(20.dp),
                    )
                    Text(
                        text = msg,
                        style = MaterialTheme.typography.bodySmall,
                        color = Color(0xFF4CAF50),
                    )
                }
            }
            errorMessage?.let { msg ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 8.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .background(Color(0xFFF44336).copy(alpha = 0.1f))
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Icon(
                        imageVector = Icons.Default.Error,
                        contentDescription = null,
                        tint = Color(0xFFF44336),
                        modifier = Modifier.size(20.dp),
                    )
                    Text(
                        text = msg,
                        style = MaterialTheme.typography.bodySmall,
                        color = Color(0xFFF44336),
                    )
                }
            }
            }
        }
    }
}

@Composable
private fun ToolSection(
    title: String,
    tools: List<Tool>,
    buttonText: String,
    color: Color,
    statusDisplay: (Tool) -> String,
    onAction: () -> Unit,
    onToolTap: (Tool) -> Unit,
    onRemove: (Tool) -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(
            text = title,
            style = MaterialTheme.typography.labelMedium,
            color = color,
        )
        tools.forEach { tool ->
            ScannedToolRow(
                tool = tool,
                statusDisplay = statusDisplay(tool),
                onTap = { onToolTap(tool) },
                onRemove = { onRemove(tool) },
            )
        }
        Button(
            onClick = onAction,
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(12.dp),
            colors = androidx.compose.material3.ButtonDefaults.buttonColors(containerColor = color),
        ) {
            Text(buttonText)
        }
    }
}
