package me.fezer.ui.inventory

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import me.fezer.core.DataModule
import me.fezer.core.model.ItemStatus
import me.fezer.core.model.OrganizationMode
import me.fezer.core.model.Supply
import me.fezer.core.model.Tool

data class InventoryUiState(
    val tools: List<Tool> = emptyList(),
    val archivedTools: List<Tool> = emptyList(),
    val supplies: List<Supply> = emptyList(),
    val isLoadingTools: Boolean = false,
    val isLoadingArchivedTools: Boolean = false,
    val isLoadingSupplies: Boolean = false,
    val isLoadingMoreTools: Boolean = false,
    val isLoadingMoreSupplies: Boolean = false,
    val hasMoreTools: Boolean = true,
    val hasMoreSupplies: Boolean = true,
    val toolsError: String? = null,
    val suppliesError: String? = null,
    val toolSearchQuery: String = "",
    val supplySearchQuery: String = "",
    val toolOrganizationMode: OrganizationMode = OrganizationMode.OWNERSHIP,
    val supplyOrganizationMode: OrganizationMode = OrganizationMode.PROJECT,
    val selectedStatuses: Set<ItemStatus> = ItemStatus.entries.toSet(),
    val showArchived: Boolean = false,
    val isSelectionMode: Boolean = false,
    val selectedToolIds: Set<String> = emptySet(),
    val selectedSupplyIds: Set<String> = emptySet(),
) {
    val error: String? get() = toolsError ?: suppliesError
    val selectedCount: Int get() = selectedToolIds.size + selectedSupplyIds.size
}

class InventoryViewModel : ViewModel() {
    private val _state = MutableStateFlow(InventoryUiState())
    val state: StateFlow<InventoryUiState> = _state.asStateFlow()

    private var toolsOffset = 0
    private var suppliesOffset = 0
    private var didLoadTools = false
    private var didLoadSupplies = false

    init {
        loadTools()
    }

    fun loadTools(force: Boolean = false) {
        if (!force && didLoadTools) return
        viewModelScope.launch {
            _state.update { it.copy(isLoadingTools = true, toolsError = null) }
            if (force) {
                toolsOffset = 0
                _state.update { it.copy(hasMoreTools = true) }
            }
            DataModule.toolRepository.fetchTools()
                .onSuccess { tools ->
                    _state.update {
                        it.copy(
                            tools = tools,
                            isLoadingTools = false,
                            toolsError = null,
                        )
                    }
                    toolsOffset = tools.size
                    didLoadTools = true
                    _state.update { it.copy(hasMoreTools = tools.size >= 50) }
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isLoadingTools = false,
                            toolsError = e.message ?: "Failed to load tools",
                        )
                    }
                }
        }
    }

    fun loadMoreTools() {
        viewModelScope.launch {
            val current = _state.value
            if (!current.hasMoreTools || current.isLoadingMoreTools || current.isLoadingTools) return@launch
            _state.update { it.copy(isLoadingMoreTools = true) }
            DataModule.toolRepository.fetchTools(limit = 50, offset = toolsOffset)
                .onSuccess { tools ->
                    _state.update {
                        it.copy(
                            tools = it.tools + tools,
                            isLoadingMoreTools = false,
                        )
                    }
                    toolsOffset += tools.size
                    _state.update { it.copy(hasMoreTools = tools.size >= 50) }
                }
                .onFailure {
                    _state.update { it.copy(isLoadingMoreTools = false) }
                }
        }
    }

    fun loadArchivedTools(force: Boolean = false) {
        viewModelScope.launch {
            _state.update { it.copy(isLoadingArchivedTools = true, toolsError = null) }
            DataModule.toolRepository.fetchTools(limit = 500, offset = 0, archivedOnly = true)
                .onSuccess { tools ->
                    _state.update {
                        it.copy(
                            archivedTools = tools,
                            isLoadingArchivedTools = false,
                            toolsError = null,
                        )
                    }
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isLoadingArchivedTools = false,
                            toolsError = e.message ?: "Failed to load archive",
                        )
                    }
                }
        }
    }

    fun loadSupplies(force: Boolean = false) {
        if (!force && didLoadSupplies) return
        viewModelScope.launch {
            _state.update { it.copy(isLoadingSupplies = true, suppliesError = null) }
            if (force) {
                suppliesOffset = 0
                _state.update { it.copy(hasMoreSupplies = true) }
            }
            DataModule.supplyRepository.fetchPage()
                .onSuccess { supplies ->
                    _state.update {
                        it.copy(
                            supplies = supplies,
                            isLoadingSupplies = false,
                            suppliesError = null,
                        )
                    }
                    suppliesOffset = supplies.size
                    didLoadSupplies = true
                    _state.update { it.copy(hasMoreSupplies = supplies.size >= 50) }
                }
                .onFailure { e ->
                    _state.update {
                        it.copy(
                            isLoadingSupplies = false,
                            suppliesError = e.message ?: "Failed to load supplies",
                        )
                    }
                }
        }
    }

    fun loadMoreSupplies() {
        viewModelScope.launch {
            val current = _state.value
            if (!current.hasMoreSupplies || current.isLoadingMoreSupplies || current.isLoadingSupplies) return@launch
            _state.update { it.copy(isLoadingMoreSupplies = true) }
            DataModule.supplyRepository.fetchPage(limit = 50, offset = suppliesOffset)
                .onSuccess { supplies ->
                    _state.update {
                        it.copy(
                            supplies = it.supplies + supplies,
                            isLoadingMoreSupplies = false,
                        )
                    }
                    suppliesOffset += supplies.size
                    _state.update { it.copy(hasMoreSupplies = supplies.size >= 50) }
                }
                .onFailure {
                    _state.update { it.copy(isLoadingMoreSupplies = false) }
                }
        }
    }

    fun setToolSearchQuery(query: String) {
        _state.update { it.copy(toolSearchQuery = query) }
    }

    fun setSupplySearchQuery(query: String) {
        _state.update { it.copy(supplySearchQuery = query) }
    }

    fun setToolOrganizationMode(mode: OrganizationMode) {
        _state.update { it.copy(toolOrganizationMode = mode) }
    }

    fun setSupplyOrganizationMode(mode: OrganizationMode) {
        _state.update { it.copy(supplyOrganizationMode = mode) }
    }

    fun setSelectedStatuses(statuses: Set<ItemStatus>) {
        _state.update { it.copy(selectedStatuses = statuses) }
    }

    fun setShowArchived(show: Boolean) {
        _state.update { it.copy(showArchived = show) }
    }

    fun setTools(tools: List<Tool>) {
        _state.update { it.copy(tools = tools) }
        toolsOffset = tools.size
        didLoadTools = true
    }

    fun duplicateTool(toolId: String, onSuccess: (String) -> Unit) {
        viewModelScope.launch {
            DataModule.toolRepository.fetchById(toolId)
                .onSuccess { tool ->
                    val t = tool ?: return@onSuccess
                    DataModule.toolRepository.duplicate(t)
                        .onSuccess { newTool ->
                            loadTools(force = true)
                            onSuccess(newTool.id)
                        }
                }
        }
    }

    fun setSupplies(supplies: List<Supply>) {
        _state.update { it.copy(supplies = supplies) }
        suppliesOffset = supplies.size
        didLoadSupplies = true
    }

    fun enterSelectionMode() {
        _state.update { it.copy(isSelectionMode = true, selectedToolIds = emptySet(), selectedSupplyIds = emptySet()) }
    }

    fun exitSelectionMode() {
        _state.update { it.copy(isSelectionMode = false, selectedToolIds = emptySet(), selectedSupplyIds = emptySet()) }
    }

    fun toggleToolSelection(toolId: String) {
        _state.update {
            val updated = if (it.selectedToolIds.contains(toolId)) it.selectedToolIds - toolId else it.selectedToolIds + toolId
            it.copy(selectedToolIds = updated)
        }
    }

    fun toggleSupplySelection(supplyId: String) {
        _state.update {
            val updated = if (it.selectedSupplyIds.contains(supplyId)) it.selectedSupplyIds - supplyId else it.selectedSupplyIds + supplyId
            it.copy(selectedSupplyIds = updated)
        }
    }

    fun selectAllTools() {
        val current = _state.value
        val filtered = me.fezer.core.service.InventoryManager.filterTools(
            if (current.showArchived) current.archivedTools else current.tools,
            current.toolSearchQuery.trim(),
            current.selectedStatuses,
        )
        _state.update { it.copy(selectedToolIds = filtered.map { t -> t.id }.toSet()) }
    }

    fun selectAllSupplies() {
        val current = _state.value
        val filtered = me.fezer.core.service.InventoryManager.filterSupplies(
            current.supplies,
            current.supplySearchQuery.trim(),
            current.selectedStatuses,
        )
        _state.update { it.copy(selectedSupplyIds = filtered.map { s -> s.id }.toSet()) }
    }

    fun archiveSelectedTools(userId: String, onDone: () -> Unit = {}) {
        viewModelScope.launch {
            val ids = _state.value.selectedToolIds.toList()
            for (id in ids) {
                DataModule.toolRepository.archive(id, me.fezer.core.model.ToolArchiveReason.OTHER, userId)
            }
            exitSelectionMode()
            loadTools(force = true)
            onDone()
        }
    }

    fun deleteSelectedSupplies(onDone: () -> Unit = {}) {
        viewModelScope.launch {
            val ids = _state.value.selectedSupplyIds.toList()
            for (id in ids) {
                DataModule.supplyRepository.delete(id)
            }
            exitSelectionMode()
            loadSupplies(force = true)
            onDone()
        }
    }

    fun archiveTool(toolId: String, userId: String, onDone: () -> Unit = {}) {
        viewModelScope.launch {
            DataModule.toolRepository.archive(toolId, me.fezer.core.model.ToolArchiveReason.OTHER, userId)
            loadTools(force = true)
            onDone()
        }
    }

    fun deleteSupply(supplyId: String, onDone: () -> Unit = {}) {
        viewModelScope.launch {
            DataModule.supplyRepository.delete(supplyId)
            loadSupplies(force = true)
            onDone()
        }
    }
}
