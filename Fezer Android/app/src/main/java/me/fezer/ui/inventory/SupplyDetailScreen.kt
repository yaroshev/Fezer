package me.fezer.ui.inventory

import android.graphics.Bitmap
import android.graphics.Color
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.Inventory
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.QrCode2
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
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
import androidx.compose.ui.graphics.Color as ComposeColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.Image
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import me.fezer.core.model.Supply
import me.fezer.core.model.SupplyLog

private val GroupedBgLight = ComposeColor(0xFFF2F2F7)
private val GroupedBgDark = ComposeColor(0xFF000000)
private val SecondaryLight = ComposeColor(0xFFFFFFFF)
private val SecondaryDark = ComposeColor(0xFF2C2C2E)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SupplyDetailScreen(
    supplyId: String,
    onBack: () -> Unit,
    onHistoryClick: () -> Unit,
    onDeleted: () -> Unit,
    viewModel: SupplyDetailViewModel = viewModel(
        factory = object : androidx.lifecycle.ViewModelProvider.Factory {
            override fun <T : androidx.lifecycle.ViewModel> create(modelClass: Class<T>): T {
                @Suppress("UNCHECKED_CAST")
                return SupplyDetailViewModel(SavedStateHandle(mapOf("supplyId" to supplyId))) as T
            }
        },
    ),
    modifier: Modifier = Modifier,
) {
    val state by viewModel.state.collectAsState()
    val isDark = androidx.compose.foundation.isSystemInDarkTheme()
    val groupedBg = if (isDark) GroupedBgDark else GroupedBgLight
    val secondaryBg = if (isDark) SecondaryDark else SecondaryLight

    var showMenu by remember { mutableStateOf(false) }
    var showDeleteConfirm by remember { mutableStateOf(false) }
    var showQRSheet by remember { mutableStateOf(false) }
    var showConsumeSheet by remember { mutableStateOf(false) }
    var showRestockSheet by remember { mutableStateOf(false) }

    Scaffold(
        modifier = modifier.fillMaxSize(),
        containerColor = groupedBg,
        topBar = {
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
                    if (state.hasChanges) {
                        TextButton(
                            onClick = { viewModel.save(onBack) },
                            enabled = !state.isSaving,
                        ) {
                            Text(if (state.isSaving) "Saving…" else "Save", fontWeight = FontWeight.SemiBold)
                        }
                    }
                    Box {
                        IconButton(onClick = { showMenu = true }) {
                            Icon(Icons.Default.MoreVert, contentDescription = "More")
                        }
                        DropdownMenu(expanded = showMenu, onDismissRequest = { showMenu = false }) {
                            DropdownMenuItem(
                                text = { Text("QR Code") },
                                onClick = { showMenu = false; showQRSheet = true },
                            )
                            DropdownMenuItem(
                                text = { Text("History") },
                                onClick = { showMenu = false; onHistoryClick() },
                            )
                            DropdownMenuItem(
                                text = { Text("Delete", color = MaterialTheme.colorScheme.error) },
                                onClick = { showMenu = false; showDeleteConfirm = true },
                            )
                        }
                    }
                }
            }
        },
    ) { paddingValues ->
        when {
            state.isLoading && state.supply == null -> {
                Box(
                    modifier = Modifier.fillMaxSize().padding(paddingValues),
                    contentAlignment = Alignment.Center,
                ) {
                    CircularProgressIndicator(color = MaterialTheme.colorScheme.primary)
                }
            }
            state.supply == null && state.error != null -> {
                Column(
                    modifier = Modifier.fillMaxSize().padding(paddingValues).padding(32.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                ) {
                    Text(
                        text = state.error ?: "Error",
                        color = MaterialTheme.colorScheme.error,
                        style = MaterialTheme.typography.bodyMedium,
                    )
                    Spacer(modifier = Modifier.height(16.dp))
                    TextButton(onClick = viewModel::loadSupply) { Text("Retry") }
                }
            }
            state.supply != null -> {
                val pullRefreshState = rememberPullToRefreshState()
                PullToRefreshBox(
                    isRefreshing = state.isLoading,
                    onRefresh = viewModel::loadSupply,
                    state = pullRefreshState,
                    modifier = Modifier.fillMaxSize().padding(paddingValues),
                ) {
                    SupplyDetailContent(
                        state = state,
                        viewModel = viewModel,
                        secondaryBg = secondaryBg,
                        onHistoryClick = onHistoryClick,
                        onConsumeClick = { showConsumeSheet = true },
                        onRestockClick = { showRestockSheet = true },
                        onQRClick = { showQRSheet = true },
                    )
                }
            }
        }
    }

    if (showDeleteConfirm) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirm = false },
            title = { Text("Delete this supply?") },
            text = { Text("This will permanently remove the supply and all its history.") },
            confirmButton = {
                TextButton(onClick = {
                    showDeleteConfirm = false
                    viewModel.delete(onDeleted)
                }) {
                    Text("Delete", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteConfirm = false }) { Text("Cancel") }
            },
        )
    }

    if (showQRSheet && state.supply != null) {
        SupplyQRCodeSheet(
            supply = state.supply!!,
            onDismiss = { showQRSheet = false },
        )
    }

    if (showConsumeSheet && state.supply != null) {
        ConsumeSupplySheet(
            supply = state.supply!!,
            onDismiss = { showConsumeSheet = false },
            onConsume = { amount, notes ->
                viewModel.consume(amount, notes) { showConsumeSheet = false }
            },
        )
    }

    if (showRestockSheet && state.supply != null) {
        RestockSupplySheet(
            supply = state.supply!!,
            onDismiss = { showRestockSheet = false },
            onRestock = { amount, notes ->
                viewModel.restock(amount, notes) { showRestockSheet = false }
            },
        )
    }

    state.error?.let { err ->
        AlertDialog(
            onDismissRequest = viewModel::clearError,
            title = { Text("Error") },
            text = { Text(err) },
            confirmButton = {
                TextButton(onClick = viewModel::clearError) { Text("OK") }
            },
        )
    }
}

@Composable
private fun SupplyDetailContent(
    state: SupplyDetailUiState,
    viewModel: SupplyDetailViewModel,
    secondaryBg: ComposeColor,
    onHistoryClick: () -> Unit,
    onConsumeClick: () -> Unit,
    onRestockClick: () -> Unit,
    onQRClick: () -> Unit,
) {
    val supply = state.supply!!

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        DetailSection(secondaryBg = secondaryBg) {
            Column(modifier = Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                Box(
                    modifier = Modifier
                        .size(96.dp)
                        .clip(RoundedCornerShape(22.dp))
                        .background(ComposeColor(0xFF34C759).copy(alpha = 0.2f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = Icons.Default.Inventory,
                        contentDescription = null,
                        modifier = Modifier.size(40.dp),
                        tint = ComposeColor(0xFF34C759),
                    )
                }
                Spacer(modifier = Modifier.height(14.dp))
                TextField(
                    value = state.editedName,
                    onValueChange = viewModel::setEditedName,
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("Supply Name") },
                    textStyle = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                    singleLine = true,
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = ComposeColor.Transparent,
                        unfocusedContainerColor = ComposeColor.Transparent,
                        focusedIndicatorColor = ComposeColor.Transparent,
                        unfocusedIndicatorColor = ComposeColor.Transparent,
                    ),
                )
                Spacer(modifier = Modifier.height(8.dp))
                Text(
                    text = supply.quantityDisplay,
                    style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }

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
                    icon = Icons.Default.History,
                    label = "History",
                    onClick = onHistoryClick,
                )
            }
        }

        DetailSection(secondaryBg = secondaryBg) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                TextButton(onClick = onConsumeClick) {
                    Text("Consume", color = ComposeColor(0xFFFF9500))
                }
                TextButton(onClick = onRestockClick) {
                    Text("Restock", color = ComposeColor(0xFF34C759))
                }
            }
        }

        DetailSection(secondaryBg = secondaryBg) {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                TextField(
                    value = state.editedCategory,
                    onValueChange = viewModel::setEditedCategory,
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("Category") },
                    singleLine = true,
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = ComposeColor.Transparent,
                        unfocusedContainerColor = ComposeColor.Transparent,
                        focusedIndicatorColor = MaterialTheme.colorScheme.primary,
                        unfocusedIndicatorColor = MaterialTheme.colorScheme.outline,
                    ),
                )
                TextField(
                    value = state.editedQuantityText,
                    onValueChange = viewModel::setEditedQuantityText,
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("Quantity") },
                    singleLine = true,
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = ComposeColor.Transparent,
                        unfocusedContainerColor = ComposeColor.Transparent,
                        focusedIndicatorColor = MaterialTheme.colorScheme.primary,
                        unfocusedIndicatorColor = MaterialTheme.colorScheme.outline,
                    ),
                )
                TextField(
                    value = state.editedUnit,
                    onValueChange = viewModel::setEditedUnit,
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("Unit (pcs, boxes, etc.)") },
                    singleLine = true,
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = ComposeColor.Transparent,
                        unfocusedContainerColor = ComposeColor.Transparent,
                        focusedIndicatorColor = MaterialTheme.colorScheme.primary,
                        unfocusedIndicatorColor = MaterialTheme.colorScheme.outline,
                    ),
                )
                TextField(
                    value = state.editedMaxQuantityText,
                    onValueChange = viewModel::setEditedMaxQuantityText,
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("Max quantity (optional)") },
                    singleLine = true,
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = ComposeColor.Transparent,
                        unfocusedContainerColor = ComposeColor.Transparent,
                        focusedIndicatorColor = MaterialTheme.colorScheme.primary,
                        unfocusedIndicatorColor = MaterialTheme.colorScheme.outline,
                    ),
                )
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
                        SupplyLogRow(log = log)
                    }
                }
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
private fun QuickActionButton(
    modifier: Modifier = Modifier,
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    onClick: () -> Unit,
) {
    Column(
        modifier = modifier.clickable(onClick = onClick),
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
private fun SupplyLogRow(log: SupplyLog) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = log.actionDescription,
            style = MaterialTheme.typography.bodyMedium,
            fontWeight = FontWeight.Medium,
        )
        Text(
            text = log.timestamp?.take(10) ?: "",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        log.notes?.takeIf { it.isNotBlank() }?.let { n ->
            Text(
                text = "· $n",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
}

@Composable
private fun SupplyQRCodeSheet(
    supply: Supply,
    onDismiss: () -> Unit,
) {
    val code = supply.qrCode ?: supply.id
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

    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(
                text = supply.name,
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

@Composable
private fun ConsumeSupplySheet(
    supply: Supply,
    onDismiss: () -> Unit,
    onConsume: (Int, String?) -> Unit,
) {
    var amountText by remember { mutableStateOf("1") }
    var notes by remember { mutableStateOf("") }

    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(24.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text("Consume", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
            TextField(
                value = amountText,
                onValueChange = { amountText = it },
                modifier = Modifier.fillMaxWidth(),
                label = { Text("Amount") },
                singleLine = true,
            )
            TextField(
                value = notes,
                onValueChange = { notes = it },
                modifier = Modifier.fillMaxWidth(),
                label = { Text("Notes (optional)") },
                singleLine = true,
            )
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.End,
            ) {
                TextButton(onClick = onDismiss) { Text("Cancel") }
                TextButton(
                    onClick = {
                        val amt = amountText.toIntOrNull() ?: 1
                        if (amt > 0 && amt <= supply.quantity) {
                            onConsume(amt, notes.ifBlank { null })
                        }
                    },
                ) {
                    Text("Consume")
                }
            }
        }
    }
}

@Composable
private fun RestockSupplySheet(
    supply: Supply,
    onDismiss: () -> Unit,
    onRestock: (Int, String?) -> Unit,
) {
    var amountText by remember { mutableStateOf("") }
    var notes by remember { mutableStateOf("") }

    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(24.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text("Restock", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
            TextField(
                value = amountText,
                onValueChange = { amountText = it },
                modifier = Modifier.fillMaxWidth(),
                label = { Text("Amount") },
                placeholder = { Text("e.g. 10") },
                singleLine = true,
            )
            TextField(
                value = notes,
                onValueChange = { notes = it },
                modifier = Modifier.fillMaxWidth(),
                label = { Text("Notes (optional)") },
                singleLine = true,
            )
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.End,
            ) {
                TextButton(onClick = onDismiss) { Text("Cancel") }
                TextButton(
                    onClick = {
                        val amt = amountText.toIntOrNull() ?: 0
                        if (amt > 0) {
                            onRestock(amt, notes.ifBlank { null })
                        }
                    },
                ) {
                    Text("Restock")
                }
            }
        }
    }
}
