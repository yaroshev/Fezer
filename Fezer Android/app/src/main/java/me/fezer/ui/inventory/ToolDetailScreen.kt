package me.fezer.ui.inventory

import android.graphics.Bitmap
import android.graphics.Color
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Print
import androidx.compose.material.icons.filled.QrCode2
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.foundation.Image
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.Color as ComposeColor
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import me.fezer.core.model.ItemStatus
import me.fezer.core.model.Tool
import me.fezer.core.model.ToolLog
import me.fezer.ui.util.ToolAvatar

private val GroupedBgLight = ComposeColor(0xFFF2F2F7)
private val GroupedBgDark = ComposeColor(0xFF000000)
private val SecondaryLight = ComposeColor(0xFFFFFFFF)
private val SecondaryDark = ComposeColor(0xFF2C2C2E)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ToolDetailScreen(
    toolId: String,
    onBack: () -> Unit,
    onHistoryClick: () -> Unit,
    onDeleted: () -> Unit,
    onDuplicated: (String) -> Unit = {},
    viewModel: ToolDetailViewModel = viewModel(
        factory = object : androidx.lifecycle.ViewModelProvider.Factory {
            override fun <T : androidx.lifecycle.ViewModel> create(modelClass: Class<T>): T {
                @Suppress("UNCHECKED_CAST")
                return ToolDetailViewModel(SavedStateHandle(mapOf("toolId" to toolId))) as T
            }
        },
    ),
    modifier: Modifier = Modifier,
) {
    val state by viewModel.state.collectAsState()
    val isDark = androidx.compose.foundation.isSystemInDarkTheme()
    val groupedBg = if (isDark) GroupedBgDark else GroupedBgLight
    val secondaryBg = if (isDark) SecondaryDark else SecondaryLight

    var showDeleteConfirm by remember { mutableStateOf(false) }
    var showQRSheet by remember { mutableStateOf(false) }

    Scaffold(
        modifier = modifier.fillMaxSize(),
        containerColor = groupedBg,
        topBar = {
            ToolDetailTopBar(
                onBack = onBack,
                hasChanges = state.hasChanges,
                isSaving = state.isSaving,
                onSave = { viewModel.save(onBack) },
                onHistoryClick = onHistoryClick,
                onShareClick = { /* TODO: share */ },
                onPrintClick = { /* TODO: print */ },
                onDeleteClick = { showDeleteConfirm = true },
                onDuplicateClick = { viewModel.duplicate(onDuplicated) },
            )
        },
    ) { paddingValues ->
        when {
            state.isLoading && state.tool == null -> {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(paddingValues),
                    contentAlignment = Alignment.Center,
                ) {
                    CircularProgressIndicator(color = MaterialTheme.colorScheme.primary)
                }
            }
            state.tool == null && state.error != null -> {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(paddingValues)
                        .padding(32.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                ) {
                    Text(
                        text = state.error ?: "Error",
                        color = MaterialTheme.colorScheme.error,
                        style = MaterialTheme.typography.bodyMedium,
                    )
                    Spacer(modifier = Modifier.height(16.dp))
                    TextButton(onClick = viewModel::loadTool) {
                        Text("Retry")
                    }
                }
            }
            state.tool != null -> {
                val pullRefreshState = rememberPullToRefreshState()
                PullToRefreshBox(
                    isRefreshing = state.isLoading,
                    onRefresh = viewModel::loadTool,
                    state = pullRefreshState,
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(paddingValues),
                ) {
                    ToolDetailContent(
                        state = state,
                        viewModel = viewModel,
                        secondaryBg = secondaryBg,
                        groupedBg = groupedBg,
                        onStatusClick = { viewModel.updateStatus(it, {}) },
                        onQRClick = { showQRSheet = true },
                        onHistoryClick = onHistoryClick,
                    )
                }
            }
        }
    }

    if (showDeleteConfirm) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirm = false },
            title = { Text("Delete this tool?") },
            text = {
                Text("This will permanently remove the tool and all its history. This action cannot be undone.")
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        showDeleteConfirm = false
                        viewModel.delete(onDeleted)
                    },
                ) {
                    Text("Delete", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteConfirm = false }) {
                    Text("Cancel")
                }
            },
        )
    }

    if (showQRSheet && state.tool != null) {
        QRCodeSheet(
            tool = state.tool!!,
            onDismiss = { showQRSheet = false },
        )
    }

    state.error?.let { err ->
        AlertDialog(
            onDismissRequest = viewModel::clearError,
            title = { Text("Error") },
            text = { Text(err) },
            confirmButton = {
                TextButton(onClick = viewModel::clearError) {
                    Text("OK")
                }
            },
        )
    }
}

@Composable
private fun ToolDetailTopBar(
    onBack: () -> Unit,
    hasChanges: Boolean,
    isSaving: Boolean,
    onSave: () -> Unit,
    onHistoryClick: () -> Unit,
    onShareClick: () -> Unit,
    onPrintClick: () -> Unit,
    onDeleteClick: () -> Unit,
    onDuplicateClick: () -> Unit = {},
) {
    var menuExpanded by remember { mutableStateOf(false) }

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .background(MaterialTheme.colorScheme.surface)
            .statusBarsPadding()
            .padding(horizontal = 8.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        IconButton(onClick = onBack) {
            Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
        }

        Row(verticalAlignment = Alignment.CenterVertically) {
            if (hasChanges) {
                TextButton(
                    onClick = onSave,
                    enabled = !isSaving,
                ) {
                    Text(if (isSaving) "Saving…" else "Save", fontWeight = FontWeight.SemiBold)
                }
            }

            Box {
                IconButton(onClick = { menuExpanded = true }) {
                    Icon(Icons.Default.MoreVert, contentDescription = "More")
                }
                DropdownMenu(
                    expanded = menuExpanded,
                    onDismissRequest = { menuExpanded = false },
                ) {
                    DropdownMenuItem(
                        text = { Text("Share") },
                        onClick = { menuExpanded = false; onShareClick() },
                    )
                    DropdownMenuItem(
                        text = { Text("Print QR Code") },
                        onClick = { menuExpanded = false; onPrintClick() },
                    )
                    DropdownMenuItem(
                        text = { Text("History") },
                        onClick = { menuExpanded = false; onHistoryClick() },
                    )
                    DropdownMenuItem(
                        text = { Text("Duplicate") },
                        onClick = { menuExpanded = false; onDuplicateClick() },
                    )
                    DropdownMenuItem(
                        text = { Text("Delete", color = MaterialTheme.colorScheme.error) },
                        onClick = { menuExpanded = false; onDeleteClick() },
                    )
                }
            }
        }
    }
}

@Composable
private fun ToolDetailContent(
    state: ToolDetailUiState,
    viewModel: ToolDetailViewModel,
    secondaryBg: ComposeColor,
    groupedBg: ComposeColor,
    onStatusClick: (ItemStatus) -> Unit,
    onQRClick: () -> Unit,
    onHistoryClick: () -> Unit,
) {
    val tool = state.tool!!
    val statusColor = statusColorFor(tool.statusEnum)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        // Hero section
        DetailSection(secondaryBg = secondaryBg) {
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                ToolAvatar(
                    tool = tool,
                    statusColor = statusColor,
                    size = 96.dp,
                    cornerRadius = 22.dp,
                )
                Spacer(modifier = Modifier.height(14.dp))
                TextField(
                    value = state.editedName,
                    onValueChange = viewModel::setEditedName,
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("Tool Name") },
                    textStyle = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                    singleLine = true,
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = ComposeColor.Transparent,
                        unfocusedContainerColor = ComposeColor.Transparent,
                        disabledContainerColor = ComposeColor.Transparent,
                        focusedIndicatorColor = ComposeColor.Transparent,
                        unfocusedIndicatorColor = ComposeColor.Transparent,
                    ),
                )
                Spacer(modifier = Modifier.height(8.dp))
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    StatusDropdown(
                        currentStatus = tool.statusEnum,
                        onStatusSelect = onStatusClick,
                    )
                    if (tool.purchasePrice != null && tool.purchasePrice > 0) {
                        Text(
                            text = "$${tool.formattedPrice}",
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }
        }

        // Quick actions
        DetailSection(secondaryBg = secondaryBg) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceEvenly,
            ) {
                QuickActionButton(
                    modifier = Modifier.weight(1f),
                    icon = Icons.Default.QrCode2,
                    label = "QR Code",
                    onClick = onQRClick,
                )
                QuickActionButton(
                    modifier = Modifier.weight(1f),
                    icon = Icons.Default.Shield,
                    label = "Inspect",
                    onClick = { /* TODO: inspection */ },
                )
                QuickActionButton(
                    modifier = Modifier.weight(1f),
                    icon = Icons.Default.Print,
                    label = "Print",
                    onClick = { /* TODO: print */ },
                )
            }
        }

        // Report issues (if not maintenance/lost)
        if (tool.statusEnum != ItemStatus.MAINTENANCE && tool.statusEnum != ItemStatus.LOST) {
            DetailSection(secondaryBg = secondaryBg) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(16.dp),
                ) {
                    TextButton(
                        onClick = { onStatusClick(ItemStatus.MAINTENANCE) },
                    ) {
                        Text("Report damaged", color = ComposeColor(0xFFE68A00))
                    }
                    TextButton(
                        onClick = { onStatusClick(ItemStatus.LOST) },
                    ) {
                        Text("Report missing", color = MaterialTheme.colorScheme.error)
                    }
                }
            }
        }

        // Details section
        DetailSection(secondaryBg = secondaryBg) {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                LabeledRow("Project", tool.projectName ?: "None")
                TextField(
                    value = state.editedSerialNumber,
                    onValueChange = viewModel::setEditedSerialNumber,
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("Serial number") },
                    singleLine = true,
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = ComposeColor.Transparent,
                        unfocusedContainerColor = ComposeColor.Transparent,
                        focusedIndicatorColor = MaterialTheme.colorScheme.primary,
                        unfocusedIndicatorColor = MaterialTheme.colorScheme.outline,
                    ),
                )
                LabeledRow("Category", tool.category ?: "—")
                LabeledRow("Bundle", tool.toolBundles?.name ?: "None")
                TextField(
                    value = state.editedPriceText,
                    onValueChange = viewModel::setEditedPriceText,
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("Purchase price (0.00)") },
                    singleLine = true,
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = ComposeColor.Transparent,
                        unfocusedContainerColor = ComposeColor.Transparent,
                        focusedIndicatorColor = MaterialTheme.colorScheme.primary,
                        unfocusedIndicatorColor = MaterialTheme.colorScheme.outline,
                    ),
                )
            }
        }

        // Activity section
        DetailSection(secondaryBg = secondaryBg) {
            Column {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null,
                        ) { onHistoryClick() },
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        "Recent Activity",
                        style = MaterialTheme.typography.titleSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Icon(Icons.Default.History, contentDescription = null, modifier = Modifier.size(18.dp))
                }
                Spacer(modifier = Modifier.height(8.dp))
                if (state.logsLoading && state.logs.isEmpty()) {
                    CircularProgressIndicator(modifier = Modifier.size(24.dp))
                } else if (state.logs.isEmpty()) {
                    Text(
                        "No activity yet",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                } else {
                    state.logs.take(5).forEach { log ->
                        LogRow(log = log)
                    }
                }
            }
        }
    }
}

@Composable
private fun StatusDropdown(
    currentStatus: ItemStatus,
    onStatusSelect: (ItemStatus) -> Unit,
) {
    var expanded by remember { mutableStateOf(false) }
    val statusColor = statusColorFor(currentStatus)

    Box {
        Row(
            modifier = Modifier
                .clip(RoundedCornerShape(20.dp))
                .background(statusColor.copy(alpha = 0.12f))
                .clickable { expanded = true }
                .padding(horizontal = 12.dp, vertical = 7.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Box(
                modifier = Modifier
                    .size(7.dp)
                    .clip(CircleShape)
                    .background(statusColor),
            )
            Text(
                text = currentStatus.displayName,
                style = MaterialTheme.typography.labelLarge,
                fontWeight = FontWeight.SemiBold,
                color = statusColor,
            )
        }
        DropdownMenu(
            expanded = expanded,
            onDismissRequest = { expanded = false },
        ) {
            ItemStatus.entries.forEach { status ->
                DropdownMenuItem(
                    text = {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            if (status == currentStatus) {
                                Icon(Icons.Default.Check, contentDescription = null, modifier = Modifier.size(16.dp))
                            }
                            Text(status.displayName)
                        }
                    },
                    onClick = {
                        onStatusSelect(status)
                        expanded = false
                    },
                )
            }
        }
    }
}

@Composable
private fun QuickActionButton(
    modifier: Modifier = Modifier,
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    onClick: () -> Unit,
) {
    Column(
        modifier = modifier
            .clickable(onClick = onClick),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = label,
            modifier = Modifier.size(22.dp),
            tint = MaterialTheme.colorScheme.primary,
        )
        Spacer(modifier = Modifier.height(6.dp))
        Text(
            text = label,
            style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.primary,
        )
    }
}

@Composable
private fun LabeledRow(label: String, value: String) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Text(
            text = value,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurface,
        )
    }
}

@Composable
private fun LogRow(log: ToolLog) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = log.actionEnum.displayName,
            style = MaterialTheme.typography.bodyMedium,
            fontWeight = FontWeight.Medium,
        )
        Text(
            text = log.timestamp?.take(10) ?: "",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        log.notes?.let { n ->
            if (n.isNotBlank()) {
                Text(
                    text = "· $n",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

@Composable
private fun DetailSection(
    secondaryBg: ComposeColor,
    content: @Composable () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(secondaryBg)
            .padding(16.dp),
    ) {
        content()
    }
}

@Composable
private fun QRCodeSheet(
    tool: Tool,
    onDismiss: () -> Unit,
) {
    val code = tool.qrCode ?: tool.id
    val bitmap = remember(code) {
        val writer = QRCodeWriter()
        val bitMatrix = writer.encode(code, BarcodeFormat.QR_CODE, 256, 256)
        val width = bitMatrix.width
        val height = bitMatrix.height
        Bitmap.createBitmap(width, height, Bitmap.Config.RGB_565).apply {
            for (x in 0 until width) {
                for (y in 0 until height) {
                    setPixel(x, y, if (bitMatrix[x, y]) Color.BLACK else Color.WHITE)
                }
            }
        }
    }

    androidx.compose.material3.ModalBottomSheet(
        onDismissRequest = onDismiss,
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(
                text = tool.name,
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold,
            )
            Spacer(modifier = Modifier.height(16.dp))
            Image(
                bitmap = bitmap.asImageBitmap(),
                contentDescription = "QR Code",
                modifier = Modifier.size(200.dp),
            )
            Spacer(modifier = Modifier.height(24.dp))
        }
    }
}

private fun statusColorFor(status: ItemStatus): ComposeColor = when (status) {
    ItemStatus.AVAILABLE -> ComposeColor(0xFF34C759)
    ItemStatus.CHECKED_OUT -> ComposeColor(0xFFFF9500)
    ItemStatus.MAINTENANCE -> ComposeColor(0xFFFFCC00)
    ItemStatus.LOST -> ComposeColor(0xFFFF3B30)
}
