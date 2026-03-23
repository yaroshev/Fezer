package me.fezer.ui.scanner

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.Row
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import me.fezer.auth.User

private val hiddenSheetHeightDp = 140.dp
private const val minSheetFraction = 0.33f
private const val maxSheetFraction = 0.85f

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ScannerScreen(
    user: User,
    initialScanCode: String? = null,
    onBack: () -> Unit,
    onToolDetail: (String) -> Unit = {},
    modifier: Modifier = Modifier,
) {
    val viewModel: ScannerViewModel = viewModel(
        factory = ScannerViewModelFactory(user),
    )
    val state by viewModel.state.collectAsState()

    val config = LocalConfiguration.current
    val density = LocalDensity.current
    val screenHeightDp = config.screenHeightDp.dp
    val minSheetHeightDp = with(density) { (screenHeightDp.toPx() * minSheetFraction).toDp() }
    val maxSheetHeightDp = with(density) { (screenHeightDp.toPx() * maxSheetFraction).toDp() }

    var sheetHeightDp by remember { mutableStateOf(minSheetHeightDp) }
    val animatedSheetHeight by animateDpAsState(
        targetValue = sheetHeightDp,
        animationSpec = tween(300),
        label = "sheet_height",
    )

    viewModel.onSuccessfulOperation = {
        sheetHeightDp = minSheetHeightDp
    }

    LaunchedEffect(initialScanCode) {
        if (!initialScanCode.isNullOrBlank()) {
            viewModel.scan(initialScanCode)
        }
    }

    Box(modifier = modifier.fillMaxSize()) {
        // Full-screen camera (matches iOS: camera fills entire background)
        QRCameraView(
            onQRCodeScanned = { viewModel.scan(it) },
            modifier = Modifier.fillMaxSize(),
        )

        // Overlay: top bar (matches iOS - no camera strip above)
        Column(modifier = Modifier.fillMaxSize()) {
            // Top bar: solid background extends under status bar (no camera strip above)
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(MaterialTheme.colorScheme.surface),
            ) {
                Column {
                    Spacer(modifier = Modifier.height(24.dp))
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(56.dp)
                            .padding(horizontal = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        IconButton(onClick = onBack) {
                            Icon(
                                imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                                contentDescription = "Back",
                            )
                        }
                        Text(
                            text = "Scanner",
                            style = MaterialTheme.typography.titleLarge,
                            color = MaterialTheme.colorScheme.onSurface,
                        )
                    }
                }
            }
            Spacer(modifier = Modifier.weight(1f))
        }

        // Bottom sheet: extends to screen bottom (no camera strip below)
        ScannerSheet(
            scannedTools = state.scannedTools,
            isLoading = state.isLoading,
            errorMessage = state.errorMessage,
            successMessage = state.successMessage,
            restrictedTool = state.restrictedTool,
            availableTools = viewModel.availableTools,
            myTools = viewModel.myTools,
            othersTools = viewModel.othersTools,
            brokenTools = viewModel.brokenTools,
            statusDisplay = { viewModel.statusDisplay(it) },
            onTakeAvailable = { viewModel.takeAvailable() },
            onReturnMine = { viewModel.returnMine() },
            onRequestSwap = { viewModel.requestSwap() },
            onRemoveTool = { viewModel.removeTool(it) },
            onToolTap = { onToolDetail(it.id) },
            onRequestJoin = { viewModel.requestToJoinCompany(it) },
            onDismissRestricted = { viewModel.dismissRestricted() },
            onInspectDamaged = { /* TODO: inspection gallery */ },
            sheetHeightDp = animatedSheetHeight,
            hiddenHeightDp = hiddenSheetHeightDp,
            minHeightDp = minSheetHeightDp,
            maxHeightDp = maxSheetHeightDp,
            onSheetHeightChange = { sheetHeightDp = it },
            modifier = Modifier
                .fillMaxWidth()
                .align(Alignment.BottomCenter),
        )
    }
}
