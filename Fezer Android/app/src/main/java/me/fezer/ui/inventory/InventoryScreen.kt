package me.fezer.ui.inventory

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Archive
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.Business
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.FilterList
import androidx.compose.material.icons.filled.Folder
import androidx.compose.material.icons.filled.Inventory
import androidx.compose.material.icons.filled.LibraryAdd
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.SelectAll
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import coil.compose.AsyncImage
import me.fezer.core.model.InventoryGroup
import me.fezer.core.model.ItemStatus
import me.fezer.core.model.OrganizationMode
import me.fezer.core.model.Supply
import me.fezer.core.model.Tool
import me.fezer.core.service.InventoryManager
import me.fezer.auth.AuthManager
import me.fezer.core.util.resolveToolImageUrl
import me.fezer.ui.util.ToolAvatar

private data class SectionCluster(
    val id: Int,
    val groupIndices: List<Int>,
)

private fun buildSectionClusters(keys: List<String>, collapsedKeys: Set<String>): List<SectionCluster> {
    val clusters = mutableListOf<SectionCluster>()
    var collapsedRun = mutableListOf<Int>()
    for (i in keys.indices) {
        if (collapsedKeys.contains(keys[i])) {
            collapsedRun.add(i)
        } else {
            if (collapsedRun.isNotEmpty()) {
                clusters.add(SectionCluster(id = collapsedRun[0], groupIndices = collapsedRun.toList()))
                collapsedRun = mutableListOf()
            }
            clusters.add(SectionCluster(id = i, groupIndices = listOf(i)))
        }
    }
    if (collapsedRun.isNotEmpty()) {
        clusters.add(SectionCluster(id = collapsedRun[0], groupIndices = collapsedRun))
    }
    return clusters
}

private fun statusTintForGroup(groupId: String): Color =
    when (ItemStatus.entries.find { it.raw == groupId }) {
        ItemStatus.AVAILABLE -> Color(0xFF34C759)
        ItemStatus.CHECKED_OUT -> Color(0xFFFF9500)
        ItemStatus.MAINTENANCE -> Color(0xFFFFCC00)
        ItemStatus.LOST -> Color(0xFFFF3B30)
        else -> Color(0xFF007AFF)
    }

private fun sectionIconForGroup(group: InventoryGroup<Tool>, organizationMode: OrganizationMode): ImageVector =
    when (organizationMode) {
        OrganizationMode.OWNERSHIP -> if (group.companyId == null) Icons.Default.Person else Icons.Default.Business
        OrganizationMode.PROJECT, OrganizationMode.CATEGORY -> Icons.Default.Business
        OrganizationMode.STATUS -> Icons.Default.Build
        OrganizationMode.BUNDLE -> Icons.Default.Inventory
    }

private fun sectionTintForGroup(group: InventoryGroup<Tool>, organizationMode: OrganizationMode): Color =
    when (organizationMode) {
        OrganizationMode.OWNERSHIP -> if (group.companyId == null) Color(0xFF34C759) else Color(0xFF007AFF)
        OrganizationMode.PROJECT, OrganizationMode.BUNDLE -> Color(0xFF007AFF)
        OrganizationMode.CATEGORY -> Color(0xFF5856D6)
        OrganizationMode.STATUS -> statusTintForGroup(group.id)
    }

private val GroupedBackgroundLight = Color(0xFFF2F2F7)
private val GroupedBackgroundDark = Color(0xFF000000)
private val SecondaryGroupedLight = Color(0xFFFFFFFF)
private val SecondaryGroupedDark = Color(0xFF2C2C2E)

private enum class InventoryTab(val label: String) {
    TOOLS("Tools"),
    SUPPLIES("Supplies"),
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun InventoryScreen(
    onBack: () -> Unit,
    onToolClick: (String) -> Unit = {},
    onToolDuplicate: (String) -> Unit = {},
    onSupplyClick: (String) -> Unit = {},
    onScannerClick: (() -> Unit)? = null,
    onBundlesClick: (() -> Unit)? = null,
    onStatsClick: (() -> Unit)? = null,
    viewModel: InventoryViewModel = viewModel(),
    modifier: Modifier = Modifier,
) {
    val state by viewModel.state.collectAsState()
    val isDark = isSystemInDarkTheme()
    val groupedBg = if (isDark) GroupedBackgroundDark else GroupedBackgroundLight
    val secondaryBg = if (isDark) SecondaryGroupedDark else SecondaryGroupedLight

    var selectedTab by remember { mutableStateOf(InventoryTab.TOOLS) }
    var showAddTool by remember { mutableStateOf(false) }
    var showAddSupply by remember { mutableStateOf(false) }
    var showBulkAddTools by remember { mutableStateOf(false) }
    var showBulkAddSupplies by remember { mutableStateOf(false) }
    var showFilter by remember { mutableStateOf(false) }
    var showBundles by remember { mutableStateOf(false) }
    var showStats by remember { mutableStateOf(false) }

    LaunchedEffect(selectedTab) {
        when (selectedTab) {
            InventoryTab.TOOLS -> if (state.tools.isEmpty() && !state.isLoadingTools) viewModel.loadTools()
            InventoryTab.SUPPLIES -> viewModel.loadSupplies()
        }
    }

    var showArchiveConfirm by remember { mutableStateOf(false) }
    var showDeleteConfirm by remember { mutableStateOf(false) }

    Scaffold(
        modifier = modifier.fillMaxSize(),
        containerColor = groupedBg,
        topBar = {
            if (state.isSelectionMode) {
                SelectionTopBar(
                    selectedCount = state.selectedCount,
                    onClose = { viewModel.exitSelectionMode() },
                    onSelectAll = {
                        when (selectedTab) {
                            InventoryTab.TOOLS -> viewModel.selectAllTools()
                            InventoryTab.SUPPLIES -> viewModel.selectAllSupplies()
                        }
                    },
                    groupedBg = groupedBg,
                )
            } else {
                InventoryTopBar(
                    onBack = onBack,
                    groupedBg = groupedBg,
                    selectedTab = selectedTab,
                    onTabSelected = { selectedTab = it },
                    onFilterClick = { showFilter = true },
                    onBulkAddClick = {
                        when (selectedTab) {
                            InventoryTab.TOOLS -> showBulkAddTools = true
                            InventoryTab.SUPPLIES -> showBulkAddSupplies = true
                        }
                    },
                    onSelectClick = { viewModel.enterSelectionMode() },
                    onBundlesClick = { showBundles = true },
                    onStatsClick = { showStats = true },
                    onScannerClick = onScannerClick,
                    isToolsTab = selectedTab == InventoryTab.TOOLS,
                )
            }
        },
        floatingActionButton = { null },
    ) { paddingValues ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(paddingValues),
        ) {
            Box(modifier = Modifier.weight(1f)) {
                when (selectedTab) {
                    InventoryTab.TOOLS -> MyToolsContent(
                        state = state,
                        viewModel = viewModel,
                        secondaryBg = secondaryBg,
                        groupedBg = groupedBg,
                        onToolClick = { id ->
                            if (state.isSelectionMode) viewModel.toggleToolSelection(id)
                            else onToolClick(id)
                        },
                        onToolDuplicate = onToolDuplicate,
                        onRefresh = { viewModel.loadTools(force = true) },
                    )
                    InventoryTab.SUPPLIES -> MySuppliesContent(
                        state = state,
                        viewModel = viewModel,
                        secondaryBg = secondaryBg,
                        groupedBg = groupedBg,
                        onSupplyClick = { id ->
                            if (state.isSelectionMode) viewModel.toggleSupplySelection(id)
                            else onSupplyClick(id)
                        },
                        onRefresh = { viewModel.loadSupplies(force = true) },
                    )
                }
            }

            if (state.isSelectionMode) {
                SelectionBottomBar(
                    selectedCount = state.selectedCount,
                    isToolsTab = selectedTab == InventoryTab.TOOLS,
                    onArchive = { showArchiveConfirm = true },
                    onDelete = { showDeleteConfirm = true },
                    groupedBg = groupedBg,
                )
            } else {
                InventoryBottomBar(
                    searchQuery = when (selectedTab) {
                        InventoryTab.TOOLS -> state.toolSearchQuery
                        InventoryTab.SUPPLIES -> state.supplySearchQuery
                    },
                    onSearchChange = when (selectedTab) {
                        InventoryTab.TOOLS -> viewModel::setToolSearchQuery
                        InventoryTab.SUPPLIES -> viewModel::setSupplySearchQuery
                    },
                    searchPlaceholder = when (selectedTab) {
                        InventoryTab.TOOLS -> "Search tools…"
                        InventoryTab.SUPPLIES -> "Search supplies…"
                    },
                    onAddClick = {
                        when (selectedTab) {
                            InventoryTab.TOOLS -> showAddTool = true
                            InventoryTab.SUPPLIES -> showAddSupply = true
                        }
                    },
                    onBulkAddClick = {
                        when (selectedTab) {
                            InventoryTab.TOOLS -> showBulkAddTools = true
                            InventoryTab.SUPPLIES -> showBulkAddSupplies = true
                        }
                    },
                    groupedBg = groupedBg,
                )
            }
        }
    }

    if (showArchiveConfirm && state.selectedToolIds.isNotEmpty()) {
        AlertDialog(
            onDismissRequest = { showArchiveConfirm = false },
            title = { Text("Archive ${state.selectedToolIds.size} tool(s)?") },
            text = { Text("These tools will be moved to the archive.") },
            confirmButton = {
                TextButton(onClick = {
                    showArchiveConfirm = false
                    viewModel.archiveSelectedTools(AuthManager.state.value.currentUser?.id ?: "")
                }) { Text("Archive") }
            },
            dismissButton = {
                TextButton(onClick = { showArchiveConfirm = false }) { Text("Cancel") }
            },
        )
    }

    if (showDeleteConfirm && state.selectedSupplyIds.isNotEmpty()) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirm = false },
            title = { Text("Delete ${state.selectedSupplyIds.size} supply(s)?") },
            text = { Text("This action cannot be undone.") },
            confirmButton = {
                TextButton(onClick = {
                    showDeleteConfirm = false
                    viewModel.deleteSelectedSupplies()
                }) { Text("Delete", color = MaterialTheme.colorScheme.error) }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteConfirm = false }) { Text("Cancel") }
            },
        )
    }

    if (showAddTool) {
        ModalBottomSheet(
            onDismissRequest = { showAddTool = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        ) {
            AddToolSheet(
                onDismiss = { showAddTool = false },
                onSaved = { viewModel.loadTools(force = true) },
            )
        }
    }

    if (showFilter) {
        ModalBottomSheet(
            onDismissRequest = { showFilter = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        ) {
            InventoryFilterSheet(
                isToolsTab = selectedTab == InventoryTab.TOOLS,
                organizationMode = state.toolOrganizationMode,
                supplyOrganizationMode = state.supplyOrganizationMode,
                selectedStatuses = state.selectedStatuses,
                showArchived = state.showArchived,
                onOrganizationModeChange = viewModel::setToolOrganizationMode,
                onSupplyOrganizationModeChange = viewModel::setSupplyOrganizationMode,
                onSelectedStatusesChange = viewModel::setSelectedStatuses,
                onShowArchivedChange = { show ->
                    viewModel.setShowArchived(show)
                    if (show) viewModel.loadArchivedTools()
                    else viewModel.loadTools(force = true)
                },
                onDismiss = { showFilter = false },
            )
        }
    }

    if (showAddSupply) {
        ModalBottomSheet(
            onDismissRequest = { showAddSupply = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        ) {
            AddSupplySheet(
                onDismiss = { showAddSupply = false },
                onSaved = { viewModel.loadSupplies(force = true) },
            )
        }
    }

    if (showBulkAddTools) {
        ModalBottomSheet(
            onDismissRequest = { showBulkAddTools = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        ) {
            BulkAddToolsSheet(
                onDismiss = { showBulkAddTools = false },
                onSaved = { viewModel.loadTools(force = true) },
            )
        }
    }

    if (showBulkAddSupplies) {
        ModalBottomSheet(
            onDismissRequest = { showBulkAddSupplies = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        ) {
            BulkAddSuppliesSheet(
                onDismiss = { showBulkAddSupplies = false },
                onSaved = { viewModel.loadSupplies(force = true) },
            )
        }
    }

    if (showBundles) {
        ModalBottomSheet(
            onDismissRequest = { showBundles = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(24.dp),
            ) {
                Text("Bundles (coming soon)", style = MaterialTheme.typography.titleMedium)
            }
        }
    }

    if (showStats) {
        ModalBottomSheet(
            onDismissRequest = { showStats = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        ) {
            InventoryStatsContent(
                tools = if (state.showArchived) state.archivedTools else state.tools,
                onDismiss = { showStats = false },
            )
        }
    }
}

@Composable
private fun InventoryTopBar(
    onBack: () -> Unit,
    groupedBg: Color,
    selectedTab: InventoryTab,
    onTabSelected: (InventoryTab) -> Unit,
    onFilterClick: () -> Unit = {},
    onBulkAddClick: () -> Unit = {},
    onSelectClick: () -> Unit = {},
    onBundlesClick: (() -> Unit)? = null,
    onStatsClick: (() -> Unit)? = null,
    onScannerClick: (() -> Unit)? = null,
    isToolsTab: Boolean = true,
) {
    var showMenu by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(groupedBg)
            .statusBarsPadding(),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 12.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            IconButton(
                onClick = onBack,
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .background(MaterialTheme.colorScheme.surfaceVariant),
            ) {
                Icon(
                    imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                    contentDescription = "Back",
                    modifier = Modifier.size(16.dp),
                )
            }

            Box(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(22.dp))
                    .background(MaterialTheme.colorScheme.surfaceVariant)
                    .padding(4.dp),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    InventoryTab.entries.forEach { tab ->
                        val isSelected = tab == selectedTab
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(34.dp)
                                .clip(RoundedCornerShape(17.dp))
                                .background(
                                    if (isSelected) MaterialTheme.colorScheme.primary
                                    else Color.Transparent,
                                )
                                .clickable(
                                    interactionSource = remember { MutableInteractionSource() },
                                    indication = null,
                                ) { onTabSelected(tab) },
                            contentAlignment = Alignment.Center,
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(5.dp),
                            ) {
                                Icon(
                                    imageVector = when (tab) {
                                        InventoryTab.TOOLS -> Icons.Default.Build
                                        InventoryTab.SUPPLIES -> Icons.Default.Inventory
                                    },
                                    contentDescription = null,
                                    modifier = Modifier.size(14.dp),
                                    tint = if (isSelected) MaterialTheme.colorScheme.onPrimary
                                    else MaterialTheme.colorScheme.onSurfaceVariant,
                                )
                                Text(
                                    text = tab.label,
                                    style = MaterialTheme.typography.labelLarge,
                                    fontWeight = FontWeight.SemiBold,
                                    color = if (isSelected) MaterialTheme.colorScheme.onPrimary
                                    else MaterialTheme.colorScheme.onSurfaceVariant,
                                )
                            }
                        }
                    }
                }
            }
            Box {
                IconButton(
                    onClick = { showMenu = true },
                    modifier = Modifier.size(38.dp),
                ) {
                    Icon(
                        imageVector = Icons.Default.MoreVert,
                        contentDescription = "More options",
                        modifier = Modifier.size(22.dp),
                        tint = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
                DropdownMenu(
                    expanded = showMenu,
                    onDismissRequest = { showMenu = false },
                ) {
                    DropdownMenuItem(
                        text = { Text("Select") },
                        onClick = { showMenu = false; onSelectClick() },
                        leadingIcon = {
                            Icon(Icons.Default.SelectAll, contentDescription = null, modifier = Modifier.size(20.dp))
                        },
                    )
                    DropdownMenuItem(
                        text = { Text("Bulk Add") },
                        onClick = { showMenu = false; onBulkAddClick() },
                        leadingIcon = {
                            Icon(Icons.Default.LibraryAdd, contentDescription = null, modifier = Modifier.size(20.dp))
                        },
                    )
                    if (isToolsTab) {
                        onBundlesClick?.let { onClick ->
                            DropdownMenuItem(
                                text = { Text("Bundles") },
                                onClick = { showMenu = false; onClick() },
                                leadingIcon = {
                                    Icon(Icons.Default.Inventory, contentDescription = null, modifier = Modifier.size(20.dp))
                                },
                            )
                        }
                    }
                    HorizontalDivider()
                    DropdownMenuItem(
                        text = { Text("Filter & Group") },
                        onClick = { showMenu = false; onFilterClick() },
                        leadingIcon = {
                            Icon(Icons.Default.FilterList, contentDescription = null, modifier = Modifier.size(20.dp))
                        },
                    )
                    if (isToolsTab) {
                        onStatsClick?.let { onClick ->
                            DropdownMenuItem(
                                text = { Text("Statistics") },
                                onClick = { showMenu = false; onClick() },
                                leadingIcon = {
                                    Icon(Icons.Default.BarChart, contentDescription = null, modifier = Modifier.size(20.dp))
                                },
                            )
                        }
                        HorizontalDivider()
                        onScannerClick?.let { onClick ->
                            DropdownMenuItem(
                                text = { Text("Scanner") },
                                onClick = { showMenu = false; onClick() },
                                leadingIcon = {
                                    Icon(Icons.Default.QrCodeScanner, contentDescription = null, modifier = Modifier.size(20.dp))
                                },
                            )
                        }
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun InventoryBottomBar(
    searchQuery: String,
    onSearchChange: (String) -> Unit,
    searchPlaceholder: String,
    onAddClick: () -> Unit,
    onBulkAddClick: () -> Unit = {},
    groupedBg: Color,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .background(groupedBg)
            .padding(horizontal = 16.dp, vertical = 4.dp)
            .navigationBarsPadding(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Box(
            modifier = Modifier
                .weight(1f)
                .clip(RoundedCornerShape(28.dp))
                .background(MaterialTheme.colorScheme.surfaceVariant)
                .padding(horizontal = 16.dp, vertical = 4.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(
                    imageVector = Icons.Default.Search,
                    contentDescription = null,
                    modifier = Modifier.size(20.dp),
                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                TextField(
                    value = searchQuery,
                    onValueChange = onSearchChange,
                    modifier = Modifier.weight(1f),
                    placeholder = {
                        Text(
                            searchPlaceholder,
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    },
                    singleLine = true,
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = Color.Transparent,
                        unfocusedContainerColor = Color.Transparent,
                        disabledContainerColor = Color.Transparent,
                        focusedIndicatorColor = Color.Transparent,
                        unfocusedIndicatorColor = Color.Transparent,
                        focusedTextColor = MaterialTheme.colorScheme.onSurface,
                        unfocusedTextColor = MaterialTheme.colorScheme.onSurface,
                        cursorColor = MaterialTheme.colorScheme.primary,
                    ),
                    textStyle = MaterialTheme.typography.bodyMedium,
                )
            }
        }

        Box(
            modifier = Modifier
                .size(56.dp)
                .clip(CircleShape)
                .background(MaterialTheme.colorScheme.primary)
                .combinedClickable(
                    onClick = onAddClick,
                    onLongClick = onBulkAddClick,
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null,
                ),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = Icons.Default.Add,
                contentDescription = "Add",
                modifier = Modifier.size(22.dp),
                tint = MaterialTheme.colorScheme.onPrimary,
            )
        }
    }
}

@Composable
private fun CollapsibleSectionHeader(
    title: String,
    count: Int,
    isCollapsed: Boolean,
    onToggle: () -> Unit,
    sectionIcon: ImageVector,
    tint: Color,
    cardBg: Color,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .then(
                if (cardBg != Color.Transparent) Modifier
                    .clip(RoundedCornerShape(12.dp))
                    .background(cardBg)
                else Modifier
            )
            .clickable(onClick = onToggle)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(
            modifier = Modifier
                .size(38.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(tint.copy(alpha = 0.12f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = sectionIcon,
                contentDescription = null,
                tint = tint,
                modifier = Modifier.size(18.dp),
            )
        }
        Box(
            modifier = Modifier
                .clip(RoundedCornerShape(10.dp))
                .background(tint.copy(alpha = 0.12f))
                .padding(horizontal = 10.dp, vertical = 4.dp),
        ) {
            Text(
                text = count.toString(),
                style = MaterialTheme.typography.labelMedium,
                fontWeight = FontWeight.Bold,
                color = tint,
            )
        }
        Text(
            text = title,
            style = MaterialTheme.typography.bodyLarge,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onSurface,
            modifier = Modifier.weight(1f),
        )
        Icon(
            imageVector = Icons.Default.ChevronRight,
            contentDescription = if (isCollapsed) "Expand" else "Collapse",
            modifier = Modifier
                .size(18.dp)
                .graphicsLayer { rotationZ = if (isCollapsed) 0f else 90f },
            tint = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

@Composable
private fun CollapsibleCategorySubheader(
    title: String,
    count: Int,
    isCollapsed: Boolean,
    onToggle: () -> Unit,
    cardBg: Color,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier
            .fillMaxWidth()
            .then(
                if (cardBg != Color.Transparent) Modifier
                    .clip(RoundedCornerShape(10.dp))
                    .background(cardBg)
                else Modifier
            )
            .clickable(onClick = onToggle)
            .padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Icon(
            imageVector = Icons.Default.Folder,
            contentDescription = null,
            modifier = Modifier.size(16.dp),
            tint = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Box(
            modifier = Modifier
                .clip(RoundedCornerShape(8.dp))
                .background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f))
                .padding(horizontal = 8.dp, vertical = 2.dp),
        ) {
            Text(
                text = count.toString(),
                style = MaterialTheme.typography.labelSmall,
                fontWeight = FontWeight.Bold,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        Text(
            text = title,
            style = MaterialTheme.typography.bodyMedium,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.weight(1f),
        )
        Icon(
            imageVector = Icons.Default.ChevronRight,
            contentDescription = if (isCollapsed) "Expand" else "Collapse",
            modifier = Modifier
                .size(16.dp)
                .graphicsLayer { rotationZ = if (isCollapsed) 0f else 90f },
            tint = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

@Composable
private fun MyToolsContent(
    state: InventoryUiState,
    viewModel: InventoryViewModel,
    secondaryBg: Color,
    groupedBg: Color,
    onToolClick: (String) -> Unit,
    onToolDuplicate: (String) -> Unit = {},
    onRefresh: () -> Unit,
) {
    val filteredTools = InventoryManager.filterTools(
        if (state.showArchived) state.archivedTools else state.tools,
        state.toolSearchQuery.trim(),
        state.selectedStatuses,
    )
    val groups = when (state.toolOrganizationMode) {
        OrganizationMode.OWNERSHIP -> InventoryManager.organizeByOwnership(filteredTools)
        OrganizationMode.PROJECT -> InventoryManager.organizeByProject(filteredTools)
        OrganizationMode.CATEGORY -> InventoryManager.organizeByCategory(filteredTools)
        OrganizationMode.STATUS -> InventoryManager.organizeByStatus(filteredTools)
        OrganizationMode.BUNDLE -> InventoryManager.organizeByBundle(filteredTools)
    }

    when {
        (state.isLoadingTools && state.tools.isEmpty() && !state.showArchived) ||
        (state.isLoadingArchivedTools && state.archivedTools.isEmpty() && state.showArchived) -> {
            Box(
                modifier = Modifier.fillMaxSize(),
                contentAlignment = Alignment.Center,
            ) {
                CircularProgressIndicator(color = MaterialTheme.colorScheme.primary)
            }
        }
        state.toolsError != null && state.tools.isEmpty() && !state.showArchived -> {
            ErrorState(
                message = state.toolsError ?: "Error",
                onRetry = { viewModel.loadTools(force = true) },
                modifier = Modifier.fillMaxSize(),
            )
        }
        filteredTools.isEmpty() -> {
            EmptyState(
                icon = Icons.Default.Build,
                title = "No tools yet",
                message = "Tap + to add tools and start tracking",
                modifier = Modifier.fillMaxSize(),
            )
        }
        else -> {
            var collapsedKeys by remember { mutableStateOf(setOf<String>()) }
            var collapsedCategoryKeys by remember { mutableStateOf(setOf<String>()) }
            val showCategorySubgroups = state.toolOrganizationMode != OrganizationMode.CATEGORY
            val keys = groups.map { "tools_${it.id}" }
            val clusters = buildSectionClusters(keys, collapsedKeys)
            val dividerColor = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f)
            val pullRefreshState = rememberPullToRefreshState()
            PullToRefreshBox(
                isRefreshing = state.isLoadingTools || state.isLoadingArchivedTools,
                onRefresh = onRefresh,
                state = pullRefreshState,
                modifier = Modifier.fillMaxSize(),
            ) {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(
                        start = 16.dp,
                        end = 16.dp,
                        top = 20.dp,
                        bottom = 100.dp,
                    ),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    clusters.forEach { cluster ->
                        item(key = "cluster_${cluster.id}") {
                            Card(
                                modifier = Modifier.fillMaxWidth(),
                                shape = RoundedCornerShape(12.dp),
                                colors = CardDefaults.cardColors(containerColor = secondaryBg),
                                elevation = CardDefaults.cardElevation(defaultElevation = 0.dp),
                            ) {
                                Column(modifier = Modifier.fillMaxWidth()) {
                                    cluster.groupIndices.forEachIndexed { idx, gi ->
                                        val group = groups[gi]
                                        val sectionKey = keys[gi]
                                        val isCollapsed = collapsedKeys.contains(sectionKey)
                                        if (idx > 0) HorizontalDivider(color = dividerColor, thickness = 1.dp)
                                        CollapsibleSectionHeader(
                                            title = group.displayName,
                                            count = group.items.size,
                                            isCollapsed = isCollapsed,
                                            onToggle = {
                                                collapsedKeys = if (isCollapsed) collapsedKeys - sectionKey else collapsedKeys + sectionKey
                                            },
                                            sectionIcon = sectionIconForGroup(group, state.toolOrganizationMode),
                                            tint = sectionTintForGroup(group, state.toolOrganizationMode),
                                            cardBg = Color.Transparent,
                                        )
                                        if (!isCollapsed) {
                                            if (showCategorySubgroups) {
                                                val categoryGroups = group.items.groupBy { it.category?.trim()?.takeIf { c -> c.isNotEmpty() } ?: "Uncategorized" }
                                                val categoryNames = categoryGroups.keys.sortedWith { a, b ->
                                                    when {
                                                        a == "Uncategorized" -> 1
                                                        b == "Uncategorized" -> -1
                                                        else -> a.compareTo(b, ignoreCase = true)
                                                    }
                                                }
                                                categoryNames.forEach { categoryName ->
                                                    val catItems = categoryGroups[categoryName] ?: emptyList()
                                                    val catKey = "cat::${sectionKey}::$categoryName"
                                                    val catCollapsed = collapsedCategoryKeys.contains(catKey)
                                                    HorizontalDivider(color = dividerColor, thickness = 1.dp)
                                                    CollapsibleCategorySubheader(
                                                        title = categoryName,
                                                        count = catItems.size,
                                                        isCollapsed = catCollapsed,
                                                        onToggle = {
                                                            collapsedCategoryKeys = if (catCollapsed) collapsedCategoryKeys - catKey else collapsedCategoryKeys + catKey
                                                        },
                                                        cardBg = Color.Transparent,
                                                        modifier = Modifier.padding(start = 12.dp),
                                                    )
                                                    if (!catCollapsed) {
                                                        catItems.sortedWith(Comparator { a, b ->
                                                            when {
                                                                InventoryManager.inventorySortTool(a, b) -> -1
                                                                InventoryManager.inventorySortTool(b, a) -> 1
                                                                else -> 0
                                                            }
                                                        }).forEachIndexed { ti, tool ->
                                                            HorizontalDivider(color = dividerColor, thickness = 1.dp)
                                                            ToolRow(
                                                                tool = tool,
                                                                cardBg = Color.Transparent,
                                                                onClick = { onToolClick(tool.id) },
                                                                onDuplicate = { viewModel.duplicateTool(tool.id, onToolDuplicate) },
                                                                onArchive = { viewModel.archiveTool(tool.id, AuthManager.state.value.currentUser?.id ?: "") },
                                                                onSelect = { viewModel.enterSelectionMode(); viewModel.toggleToolSelection(tool.id) },
                                                                isSelected = state.selectedToolIds.contains(tool.id),
                                                                isSelectionMode = state.isSelectionMode,
                                                                modifier = Modifier.padding(start = 24.dp),
                                                            )
                                                        }
                                                    }
                                                }
                                            } else {
                                                group.items.sortedWith(Comparator { a, b ->
                                                    when {
                                                        InventoryManager.inventorySortTool(a, b) -> -1
                                                        InventoryManager.inventorySortTool(b, a) -> 1
                                                        else -> 0
                                                    }
                                                }).forEachIndexed { ti, tool ->
                                                    HorizontalDivider(color = dividerColor, thickness = 1.dp)
                                                    ToolRow(
                                                        tool = tool,
                                                        cardBg = Color.Transparent,
                                                        onClick = { onToolClick(tool.id) },
                                                        onDuplicate = { viewModel.duplicateTool(tool.id, onToolDuplicate) },
                                                        onArchive = { viewModel.archiveTool(tool.id, AuthManager.state.value.currentUser?.id ?: "") },
                                                        onSelect = { viewModel.enterSelectionMode(); viewModel.toggleToolSelection(tool.id) },
                                                        isSelected = state.selectedToolIds.contains(tool.id),
                                                        isSelectionMode = state.isSelectionMode,
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    if (state.hasMoreTools && !state.showArchived) {
                        item(key = "load_more") {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(16.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                if (state.isLoadingMoreTools) {
                                    CircularProgressIndicator(modifier = Modifier.size(24.dp))
                                } else {
                                    Text(
                                        text = "Load more",
                                        style = MaterialTheme.typography.bodyMedium,
                                        color = MaterialTheme.colorScheme.primary,
                                        modifier = Modifier.clickable { viewModel.loadMoreTools() },
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun MySuppliesContent(
    state: InventoryUiState,
    viewModel: InventoryViewModel,
    secondaryBg: Color,
    groupedBg: Color,
    onSupplyClick: (String) -> Unit,
    onRefresh: () -> Unit,
) {
    val filteredSupplies = InventoryManager.filterSupplies(
        state.supplies,
        state.supplySearchQuery.trim(),
        state.selectedStatuses,
    )
    val groups = when (state.supplyOrganizationMode) {
        OrganizationMode.PROJECT -> InventoryManager.organizeByProject(filteredSupplies)
        OrganizationMode.CATEGORY -> InventoryManager.organizeByCategory(filteredSupplies)
        OrganizationMode.STATUS -> InventoryManager.organizeByStatus(filteredSupplies)
        else -> InventoryManager.organizeByProject(filteredSupplies)
    }

    when {
        state.isLoadingSupplies && state.supplies.isEmpty() -> {
            Box(
                modifier = Modifier.fillMaxSize(),
                contentAlignment = Alignment.Center,
            ) {
                CircularProgressIndicator(color = MaterialTheme.colorScheme.primary)
            }
        }
        state.suppliesError != null && state.supplies.isEmpty() -> {
            ErrorState(
                message = state.suppliesError ?: "Error",
                onRetry = { viewModel.loadSupplies(force = true) },
                modifier = Modifier.fillMaxSize(),
            )
        }
        filteredSupplies.isEmpty() -> {
            EmptyState(
                icon = Icons.Default.Inventory,
                title = "No supplies yet",
                message = "Tap + to add consumables and track stock levels",
                modifier = Modifier.fillMaxSize(),
            )
        }
        else -> {
            var collapsedKeys by remember { mutableStateOf(setOf<String>()) }
            var collapsedCategoryKeys by remember { mutableStateOf(setOf<String>()) }
            val showCategorySubgroups = state.supplyOrganizationMode != OrganizationMode.CATEGORY
            val keys = groups.map { "supplies_${it.id}" }
            val clusters = buildSectionClusters(keys, collapsedKeys)
            val dividerColor = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f)
            val pullRefreshState = rememberPullToRefreshState()
            PullToRefreshBox(
                isRefreshing = state.isLoadingSupplies,
                onRefresh = onRefresh,
                state = pullRefreshState,
                modifier = Modifier.fillMaxSize(),
            ) {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(
                        start = 16.dp,
                        end = 16.dp,
                        top = 20.dp,
                        bottom = 100.dp,
                    ),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    clusters.forEach { cluster ->
                        item(key = "cluster_${cluster.id}") {
                            Card(
                                modifier = Modifier.fillMaxWidth(),
                                shape = RoundedCornerShape(12.dp),
                                colors = CardDefaults.cardColors(containerColor = secondaryBg),
                                elevation = CardDefaults.cardElevation(defaultElevation = 0.dp),
                            ) {
                                Column(modifier = Modifier.fillMaxWidth()) {
                                    cluster.groupIndices.forEachIndexed { idx, gi ->
                                        val group = groups[gi]
                                        val sectionKey = keys[gi]
                                        val isCollapsed = collapsedKeys.contains(sectionKey)
                                        if (idx > 0) HorizontalDivider(color = dividerColor, thickness = 1.dp)
                                        CollapsibleSectionHeader(
                                            title = group.displayName,
                                            count = group.items.size,
                                            isCollapsed = isCollapsed,
                                            onToggle = {
                                                collapsedKeys = if (isCollapsed) collapsedKeys - sectionKey else collapsedKeys + sectionKey
                                            },
                                            sectionIcon = Icons.Default.Inventory,
                                            tint = statusTintForGroup(group.id),
                                            cardBg = Color.Transparent,
                                        )
                                        if (!isCollapsed) {
                                            if (showCategorySubgroups) {
                                                val categoryGroups = group.items.groupBy { it.category?.trim()?.takeIf { c -> c.isNotEmpty() } ?: "Uncategorized" }
                                                val categoryNames = categoryGroups.keys.sortedWith { a, b ->
                                                    when {
                                                        a == "Uncategorized" -> 1
                                                        b == "Uncategorized" -> -1
                                                        else -> a.compareTo(b, ignoreCase = true)
                                                    }
                                                }
                                                categoryNames.forEach { categoryName ->
                                                    val catItems = categoryGroups[categoryName] ?: emptyList()
                                                    val catKey = "cat::${sectionKey}::$categoryName"
                                                    val catCollapsed = collapsedCategoryKeys.contains(catKey)
                                                    HorizontalDivider(color = dividerColor, thickness = 1.dp)
                                                    CollapsibleCategorySubheader(
                                                        title = categoryName,
                                                        count = catItems.size,
                                                        isCollapsed = catCollapsed,
                                                        onToggle = {
                                                            collapsedCategoryKeys = if (catCollapsed) collapsedCategoryKeys - catKey else collapsedCategoryKeys + catKey
                                                        },
                                                        cardBg = Color.Transparent,
                                                        modifier = Modifier.padding(start = 12.dp),
                                                    )
                                                    if (!catCollapsed) {
                                                        catItems.sortedWith(Comparator { a, b ->
                                                            when {
                                                                InventoryManager.inventorySortSupply(a, b) -> -1
                                                                InventoryManager.inventorySortSupply(b, a) -> 1
                                                                else -> 0
                                                            }
                                                        }).forEach { supply ->
                                                            HorizontalDivider(color = dividerColor, thickness = 1.dp)
                                                            SupplyRow(
                                                                supply = supply,
                                                                cardBg = Color.Transparent,
                                                                onClick = { onSupplyClick(supply.id) },
                                                                onDelete = { viewModel.deleteSupply(supply.id) },
                                                                onSelect = { viewModel.enterSelectionMode(); viewModel.toggleSupplySelection(supply.id) },
                                                                isSelected = state.selectedSupplyIds.contains(supply.id),
                                                                isSelectionMode = state.isSelectionMode,
                                                                modifier = Modifier.padding(start = 24.dp),
                                                            )
                                                        }
                                                    }
                                                }
                                            } else {
                                                group.items.sortedWith(Comparator { a, b ->
                                                    when {
                                                        InventoryManager.inventorySortSupply(a, b) -> -1
                                                        InventoryManager.inventorySortSupply(b, a) -> 1
                                                        else -> 0
                                                    }
                                                }).forEach { supply ->
                                                    HorizontalDivider(color = dividerColor, thickness = 1.dp)
                                                    SupplyRow(
                                                        supply = supply,
                                                        cardBg = Color.Transparent,
                                                        onClick = { onSupplyClick(supply.id) },
                                                        onDelete = { viewModel.deleteSupply(supply.id) },
                                                        onSelect = { viewModel.enterSelectionMode(); viewModel.toggleSupplySelection(supply.id) },
                                                        isSelected = state.selectedSupplyIds.contains(supply.id),
                                                        isSelectionMode = state.isSelectionMode,
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    if (state.hasMoreSupplies) {
                        item(key = "load_more") {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(16.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                if (state.isLoadingMoreSupplies) {
                                    CircularProgressIndicator(modifier = Modifier.size(24.dp))
                                } else {
                                    Text(
                                        text = "Load more supplies",
                                        style = MaterialTheme.typography.bodyMedium,
                                        color = MaterialTheme.colorScheme.primary,
                                        modifier = Modifier.clickable { viewModel.loadMoreSupplies() },
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun ToolRow(
    tool: Tool,
    cardBg: Color,
    onClick: () -> Unit,
    onDuplicate: () -> Unit = {},
    onArchive: () -> Unit = {},
    onSelect: () -> Unit = {},
    isSelected: Boolean = false,
    isSelectionMode: Boolean = false,
    modifier: Modifier = Modifier,
) {
    var showContextMenu by remember { mutableStateOf(false) }
    val statusColor = when (tool.statusEnum) {
        ItemStatus.AVAILABLE -> Color(0xFF34C759)
        ItemStatus.CHECKED_OUT -> Color(0xFFFF9500)
        ItemStatus.MAINTENANCE -> Color(0xFFFFCC00)
        ItemStatus.LOST -> Color(0xFFFF3B30)
    }

    Box(modifier = modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(12.dp))
                .background(cardBg)
                .combinedClickable(
                    onClick = onClick,
                    onLongClick = { if (!isSelectionMode) showContextMenu = true },
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null,
                )
                .padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (isSelectionMode) {
                Icon(
                    imageVector = if (isSelected) Icons.Default.CheckCircle else Icons.Default.RadioButtonUnchecked,
                    contentDescription = null,
                    tint = if (isSelected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.size(24.dp),
                )
            }
            ToolAvatar(
                tool = tool,
                size = 44.dp,
                statusColor = statusColor,
                cornerRadius = 10.dp,
            )
            Column(
                modifier = Modifier
                    .weight(1f)
                    .padding(horizontal = 2.dp),
            ) {
                Text(
                    text = tool.name,
                    style = MaterialTheme.typography.bodyLarge,
                    fontWeight = FontWeight.Medium,
                    color = MaterialTheme.colorScheme.onSurface,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                Row(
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
                        text = tool.statusEnum.displayName,
                        style = MaterialTheme.typography.bodySmall,
                        color = statusColor,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    tool.category?.let { cat ->
                        Text(
                            text = " · $cat",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
            }
            if (!isSelectionMode) {
                if (tool.purchasePrice != null && tool.purchasePrice > 0) {
                    Text(
                        text = "$${tool.formattedPrice}",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        maxLines = 1,
                    )
                }
                Icon(
                    imageVector = Icons.Default.ChevronRight,
                    contentDescription = null,
                    modifier = Modifier.size(18.dp),
                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
        DropdownMenu(
            expanded = showContextMenu,
            onDismissRequest = { showContextMenu = false },
        ) {
            DropdownMenuItem(
                text = { Text("Duplicate") },
                onClick = { showContextMenu = false; onDuplicate() },
            )
            DropdownMenuItem(
                text = { Text("Select") },
                onClick = { showContextMenu = false; onSelect() },
            )
            DropdownMenuItem(
                text = { Text("Archive") },
                onClick = { showContextMenu = false; onArchive() },
            )
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun SupplyRow(
    supply: Supply,
    cardBg: Color,
    onClick: () -> Unit,
    onDelete: () -> Unit = {},
    onSelect: () -> Unit = {},
    isSelected: Boolean = false,
    isSelectionMode: Boolean = false,
    modifier: Modifier = Modifier,
) {
    var showContextMenu by remember { mutableStateOf(false) }
    var showDeleteConfirm by remember { mutableStateOf(false) }
    val statusColor = when (supply.statusEnum) {
        ItemStatus.AVAILABLE -> Color(0xFF34C759)
        ItemStatus.CHECKED_OUT -> Color(0xFFFF9500)
        ItemStatus.MAINTENANCE -> Color(0xFFFFCC00)
        ItemStatus.LOST -> Color(0xFFFF3B30)
    }

    Box(modifier = modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(12.dp))
                .background(cardBg)
                .combinedClickable(
                    onClick = onClick,
                    onLongClick = { if (!isSelectionMode) showContextMenu = true },
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null,
                )
                .padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (isSelectionMode) {
                Icon(
                    imageVector = if (isSelected) Icons.Default.CheckCircle else Icons.Default.RadioButtonUnchecked,
                    contentDescription = null,
                    tint = if (isSelected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.size(24.dp),
                )
            }
            Box(
                modifier = Modifier
                    .size(44.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(statusColor.copy(alpha = 0.2f)),
                contentAlignment = Alignment.Center,
            ) {
                val imageUrl = resolveToolImageUrl(supply.imageUrl)
                if (imageUrl != null) {
                    AsyncImage(
                        model = imageUrl,
                        contentDescription = null,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .fillMaxSize()
                            .clip(RoundedCornerShape(10.dp)),
                    )
                } else {
                    Icon(
                        imageVector = Icons.Default.Inventory,
                        contentDescription = null,
                        tint = statusColor,
                        modifier = Modifier.size(20.dp),
                    )
                }
            }
            Column(
                modifier = Modifier
                    .weight(1f)
                    .padding(horizontal = 2.dp),
            ) {
                Text(
                    text = supply.name,
                    style = MaterialTheme.typography.bodyLarge,
                    fontWeight = FontWeight.Medium,
                    color = MaterialTheme.colorScheme.onSurface,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                Row(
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
                        text = supply.quantityDisplay,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    supply.category?.let { cat ->
                        Text(
                            text = " · $cat",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
            }
            if (!isSelectionMode) {
                if (supply.purchasePrice != null && supply.purchasePrice > 0) {
                    Text(
                        text = "$${supply.formattedPrice}",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        maxLines = 1,
                    )
                }
                Icon(
                    imageVector = Icons.Default.ChevronRight,
                    contentDescription = null,
                    modifier = Modifier.size(18.dp),
                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
        DropdownMenu(
            expanded = showContextMenu,
            onDismissRequest = { showContextMenu = false },
        ) {
            DropdownMenuItem(
                text = { Text("Select") },
                onClick = { showContextMenu = false; onSelect() },
            )
            DropdownMenuItem(
                text = { Text("Delete", color = MaterialTheme.colorScheme.error) },
                onClick = { showContextMenu = false; showDeleteConfirm = true },
            )
        }
    }
    if (showDeleteConfirm) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirm = false },
            title = { Text("Delete ${supply.name}?") },
            text = { Text("This will permanently remove this supply and its history.") },
            confirmButton = {
                TextButton(onClick = { showDeleteConfirm = false; onDelete() }) {
                    Text("Delete", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteConfirm = false }) { Text("Cancel") }
            },
        )
    }
}

@Composable
private fun SelectionTopBar(
    selectedCount: Int,
    onClose: () -> Unit,
    onSelectAll: () -> Unit,
    groupedBg: Color,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(groupedBg)
            .statusBarsPadding(),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 12.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            IconButton(
                onClick = onClose,
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .background(MaterialTheme.colorScheme.surfaceVariant),
            ) {
                Icon(Icons.Default.Close, contentDescription = "Cancel", modifier = Modifier.size(16.dp))
            }
            Text(
                text = "$selectedCount selected",
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold,
                color = MaterialTheme.colorScheme.onSurface,
                modifier = Modifier.weight(1f).padding(start = 16.dp),
            )
            IconButton(onClick = onSelectAll) {
                Icon(Icons.Default.SelectAll, contentDescription = "Select All", modifier = Modifier.size(22.dp))
            }
        }
    }
}

@Composable
private fun SelectionBottomBar(
    selectedCount: Int,
    isToolsTab: Boolean,
    onArchive: () -> Unit,
    onDelete: () -> Unit,
    groupedBg: Color,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .background(groupedBg)
            .padding(horizontal = 16.dp, vertical = 12.dp)
            .navigationBarsPadding(),
        horizontalArrangement = Arrangement.SpaceEvenly,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (isToolsTab) {
            Column(
                modifier = Modifier.clickable(enabled = selectedCount > 0, onClick = onArchive),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Icon(
                    Icons.Default.Archive,
                    contentDescription = "Archive",
                    tint = if (selectedCount > 0) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f),
                    modifier = Modifier.size(24.dp),
                )
                Text(
                    "Archive",
                    style = MaterialTheme.typography.labelSmall,
                    color = if (selectedCount > 0) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f),
                )
            }
        } else {
            Column(
                modifier = Modifier.clickable(enabled = selectedCount > 0, onClick = onDelete),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Icon(
                    Icons.Default.Delete,
                    contentDescription = "Delete",
                    tint = if (selectedCount > 0) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f),
                    modifier = Modifier.size(24.dp),
                )
                Text(
                    "Delete",
                    style = MaterialTheme.typography.labelSmall,
                    color = if (selectedCount > 0) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f),
                )
            }
        }
    }
}

@Composable
private fun InventoryStatsContent(
    tools: List<Tool>,
    onDismiss: () -> Unit,
) {
    val stats = remember(tools) { InventoryManager.stats(tools) }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp)
            .padding(bottom = 32.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Text(
            "Inventory Statistics",
            style = MaterialTheme.typography.titleLarge,
            fontWeight = FontWeight.Bold,
            modifier = Modifier.padding(bottom = 4.dp),
        )

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            StatCard("Total", stats.total.toString(), Color(0xFF007AFF), Modifier.weight(1f))
            StatCard("Value", stats.formattedTotalValue, Color(0xFF34C759), Modifier.weight(1f))
            StatCard("Attention", stats.needingAttention.toString(), Color(0xFFFF3B30), Modifier.weight(1f))
        }

        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(
                "By Status",
                style = MaterialTheme.typography.titleSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            StatusBar("Available", stats.available, stats.total, Color(0xFF34C759))
            StatusBar("Checked Out", stats.checkedOut, stats.total, Color(0xFFFF9500))
            StatusBar("Maintenance", stats.maintenance, stats.total, Color(0xFFFFCC00))
            StatusBar("Lost", stats.lost, stats.total, Color(0xFFFF3B30))
        }
    }
}

@Composable
private fun StatCard(
    label: String,
    value: String,
    color: Color,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(12.dp))
            .background(color.copy(alpha = 0.1f))
            .padding(16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            text = value,
            style = MaterialTheme.typography.headlineSmall,
            fontWeight = FontWeight.Bold,
            color = color,
        )
        Text(
            text = label,
            style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

@Composable
private fun StatusBar(
    label: String,
    count: Int,
    total: Int,
    color: Color,
) {
    val fraction = if (total > 0) count.toFloat() / total else 0f
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(
            modifier = Modifier
                .size(8.dp)
                .clip(CircleShape)
                .background(color),
        )
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.width(100.dp),
        )
        LinearProgressIndicator(
            progress = { fraction },
            modifier = Modifier
                .weight(1f)
                .height(8.dp)
                .clip(RoundedCornerShape(4.dp)),
            color = color,
            trackColor = MaterialTheme.colorScheme.surfaceVariant,
        )
        Text(
            text = count.toString(),
            style = MaterialTheme.typography.labelMedium,
            fontWeight = FontWeight.SemiBold,
            modifier = Modifier.width(32.dp),
        )
    }
}

@Composable
private fun EmptyState(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    message: String,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier.padding(32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            modifier = Modifier.size(64.dp),
            tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f),
        )
        Spacer(modifier = Modifier.height(16.dp))
        Text(
            text = title,
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onSurface,
        )
        Text(
            text = message,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(top = 4.dp),
        )
    }
}

@Composable
private fun ErrorState(
    message: String,
    onRetry: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier.padding(32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Text(
            text = message,
            color = MaterialTheme.colorScheme.error,
            style = MaterialTheme.typography.bodyMedium,
        )
        Spacer(modifier = Modifier.height(16.dp))
        Text(
            text = "Pull down to retry",
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            style = MaterialTheme.typography.bodySmall,
        )
    }
}
