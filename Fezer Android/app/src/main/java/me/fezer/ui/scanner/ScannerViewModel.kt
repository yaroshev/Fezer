package me.fezer.ui.scanner

import android.util.Log
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import me.fezer.auth.User
import me.fezer.core.DataModule
import me.fezer.core.model.ItemStatus
import me.fezer.core.model.ResolvedScannedTool
import me.fezer.core.model.Tool
import me.fezer.core.util.QRCodeService

data class ScannerUiState(
    val scannedTools: List<Tool> = emptyList(),
    val isLoading: Boolean = false,
    val errorMessage: String? = null,
    val successMessage: String? = null,
    val restrictedTool: ResolvedScannedTool? = null,
)

class ScannerViewModel(
    private val user: User,
) : ViewModel() {

    private val toolRepo = DataModule.toolRepository
    private val bundleRepo = DataModule.toolBundleRepository
    private val sharingRepo = DataModule.toolSharingRepository
    private val swapRepo = DataModule.swapRequestRepository
    private val joinRepo = DataModule.companyJoinRequestRepository

    private val _state = MutableStateFlow(ScannerUiState())
    val state: StateFlow<ScannerUiState> = _state.asStateFlow()

    var onSuccessfulOperation: (() -> Unit)? = null

    fun scan(qrCodeRaw: String) {
        if (_state.value.isLoading) return

        val code = try {
            QRCodeService.extractCodeFromRaw(qrCodeRaw)
        } catch (e: Exception) {
            _state.update { it.copy(errorMessage = "Invalid QR code") }
            return
        }
        if (code.isEmpty()) return

        val isBundle = code.startsWith("BUNDLE-")
        if (!isBundle && _state.value.scannedTools.any { it.qrCode == code }) {
            _state.update { it.copy(errorMessage = "Already scanned") }
            return
        }

        _state.update { it.copy(isLoading = true, errorMessage = null, restrictedTool = null) }

        viewModelScope.launch {
            try {
                when {
                    isBundle -> handleBundleScan(code)
                    else -> {
                        val toolResult = toolRepo.fetchByQRCode(code)
                        when {
                            toolResult.isFailure -> {
                                _state.update {
                                    it.copy(errorMessage = "Scan failed: ${toolResult.exceptionOrNull()?.message}")
                                }
                            }
                            toolResult.getOrNull() != null -> handleScannedTool(toolResult.getOrNull()!!)
                            else -> handleRestrictedScan(code)
                        }
                    }
                }
            } catch (e: Exception) {
                Log.e("Scanner", "Scan processing failed", e)
                _state.update { it.copy(errorMessage = "Scan failed: ${e.message}") }
            } finally {
                _state.update { it.copy(isLoading = false) }
            }
        }
    }

    private suspend fun handleRestrictedScan(code: String) {
        sharingRepo.resolveScannedTool(code).fold(
            onSuccess = { resolved ->
                if (!resolved.found) {
                    _state.update { it.copy(errorMessage = "Not found in inventory") }
                    return@fold
                }
                if (resolved.hasAccess == true && resolved.toolId != null) {
                    toolRepo.fetchById(resolved.toolId).fold(
                        onSuccess = { tool ->
                            if (tool != null) handleScannedTool(tool)
                            else _state.update { it.copy(restrictedTool = resolved) }
                        },
                        onFailure = {
                            _state.update { it.copy(restrictedTool = resolved) }
                        },
                    )
                } else {
                    _state.update { it.copy(restrictedTool = resolved) }
                }
            },
            onFailure = { e ->
                _state.update { it.copy(errorMessage = "Scan failed: ${e.message}") }
            },
        )
    }

    private suspend fun handleBundleScan(code: String) {
        bundleRepo.fetchByQRCode(code).fold(
            onSuccess = { bundle ->
                if (bundle == null) {
                    _state.update { it.copy(errorMessage = "Bundle not found") }
                    return@fold
                }
                bundleRepo.fetchToolsInBundle(bundle.id).fold(
                    onSuccess = { tools ->
                        if (tools.isEmpty()) {
                            _state.update { it.copy(errorMessage = "${bundle.name} is empty") }
                            return@fold
                        }
                        _state.update { current ->
                            val added = tools.filter { t -> current.scannedTools.none { it.id == t.id } }
                            current.copy(
                                scannedTools = current.scannedTools + added,
                                successMessage = "${bundle.name} — ${added.size} tool(s) added",
                            )
                        }
                    },
                    onFailure = {
                        _state.update { it.copy(errorMessage = "Bundle not found") }
                    },
                )
            },
            onFailure = {
                _state.update { it.copy(errorMessage = "Bundle not found") }
            },
        )
    }

    private fun handleScannedTool(tool: Tool) {
        _state.update { current ->
            if (current.scannedTools.any { it.id == tool.id }) {
                current.copy(errorMessage = "Already scanned")
            } else {
                current.copy(
                    scannedTools = current.scannedTools + tool,
                    errorMessage = null,
                )
            }
        }
    }

    val availableTools: List<Tool>
        get() = _state.value.scannedTools.filter { it.statusEnum == ItemStatus.AVAILABLE }
    val myTools: List<Tool>
        get() = _state.value.scannedTools.filter {
            it.statusEnum == ItemStatus.CHECKED_OUT && it.assignedTo == user.id
        }
    val othersTools: List<Tool>
        get() = _state.value.scannedTools.filter {
            it.statusEnum == ItemStatus.CHECKED_OUT && it.assignedTo != user.id
        }
    val brokenTools: List<Tool>
        get() = _state.value.scannedTools.filter { it.statusEnum == ItemStatus.MAINTENANCE }

    fun statusDisplay(tool: Tool): String {
        return when (tool.statusEnum) {
            ItemStatus.AVAILABLE -> "Available"
            ItemStatus.CHECKED_OUT ->
                if (tool.assignedTo == user.id) "Checked out by you"
                else "Used by another"
            ItemStatus.MAINTENANCE -> "Damaged"
            ItemStatus.LOST -> "Missing"
        }
    }

    fun takeAvailable() {
        val tools = availableTools
        if (tools.isEmpty()) return
        viewModelScope.launch {
            _state.update { it.copy(isLoading = true, errorMessage = null, successMessage = null) }
            toolRepo.batchCheckOut(tools.map { it.id }, user.id, "Checked out via scanner").fold(
                onSuccess = { msg ->
                    _state.update {
                        it.copy(
                            scannedTools = emptyList(),
                            successMessage = msg,
                            isLoading = false,
                        )
                    }
                    onSuccessfulOperation?.invoke()
                },
                onFailure = { e ->
                    _state.update {
                        it.copy(
                            isLoading = false,
                            errorMessage = "Failed to check out: ${e.message}",
                        )
                    }
                },
            )
        }
    }

    fun returnMine() {
        val tools = myTools
        if (tools.isEmpty()) return
        viewModelScope.launch {
            _state.update { it.copy(isLoading = true, errorMessage = null, successMessage = null) }
            toolRepo.batchCheckIn(tools.map { it.id }, user.id, "Returned via scanner").fold(
                onSuccess = { msg ->
                    _state.update {
                        it.copy(
                            scannedTools = emptyList(),
                            successMessage = msg,
                            isLoading = false,
                        )
                    }
                    onSuccessfulOperation?.invoke()
                },
                onFailure = { e ->
                    _state.update {
                        it.copy(
                            isLoading = false,
                            errorMessage = "Failed to return: ${e.message}",
                        )
                    }
                },
            )
        }
    }

    fun requestSwap() {
        val tools = othersTools
        if (tools.isEmpty()) return
        val byHolder = tools.groupBy { it.assignedTo!! }
        viewModelScope.launch {
            _state.update { it.copy(isLoading = true, errorMessage = null, successMessage = null) }
            var totalCount = 0
            var failed = false
            for ((holderId, holderTools) in byHolder) {
                swapRepo.createSwapRequest(
                    requesterId = user.id,
                    currentHolderId = holderId,
                    toolIds = holderTools.map { it.id },
                    message = "Requesting to swap ${holderTools.size} tool(s)",
                ).fold(
                    onSuccess = { totalCount += holderTools.size },
                    onFailure = { e ->
                        _state.update {
                            it.copy(
                                isLoading = false,
                                errorMessage = "Failed to create swap request: ${e.message}",
                            )
                        }
                        failed = true
                    },
                )
            }
            if (!failed) {
                _state.update {
                    it.copy(
                        scannedTools = emptyList(),
                        successMessage = "Swap request sent for $totalCount tool(s). You'll be notified when approved.",
                        isLoading = false,
                    )
                }
                onSuccessfulOperation?.invoke()
            }
        }
    }

    fun removeTool(tool: Tool) {
        _state.update {
            val newList = it.scannedTools.filter { t -> t.id != tool.id }
            it.copy(
                scannedTools = newList,
                errorMessage = if (newList.isEmpty()) null else it.errorMessage,
                successMessage = if (newList.isEmpty()) null else it.successMessage,
            )
        }
    }

    fun clearAll() {
        _state.update {
            it.copy(
                scannedTools = emptyList(),
                errorMessage = null,
                successMessage = null,
            )
        }
    }

    fun dismissRestricted() {
        _state.update { it.copy(restrictedTool = null) }
    }

    fun requestToJoinCompany(resolved: ResolvedScannedTool, message: String? = null) {
        val companyId = resolved.companyId ?: return
        viewModelScope.launch {
            _state.update { it.copy(isLoading = true) }
            joinRepo.createJoinRequest(
                companyId = companyId,
                userId = user.id,
                message = message ?: "I'd like access to your team's tools",
                source = "qr_scan",
                sourceToolId = resolved.toolId,
            ).fold(
                onSuccess = {
                    _state.update {
                        it.copy(
                            restrictedTool = null,
                            successMessage = "Request sent to ${resolved.companyName ?: "the company"}. You'll be notified when approved.",
                            isLoading = false,
                        )
                    }
                },
                onFailure = { e ->
                    _state.update {
                        it.copy(
                            isLoading = false,
                            errorMessage = "Could not send request: ${e.message}",
                        )
                    }
                },
            )
        }
    }

    fun clearMessages() {
        _state.update { it.copy(errorMessage = null, successMessage = null) }
    }
}
