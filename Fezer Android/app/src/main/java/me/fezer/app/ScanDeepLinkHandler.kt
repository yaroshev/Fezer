package me.fezer.app

import android.net.Uri
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import me.fezer.core.util.QRCodeService

/**
 * Handles me.fezer://scan?code=xxx deep links.
 * Emits the extracted code when the app is opened with a scan deep link.
 */
object ScanDeepLinkHandler {
    private val _pendingScanCode = MutableSharedFlow<String>(replay = 1, extraBufferCapacity = 1)
    val pendingScanCode: SharedFlow<String> = _pendingScanCode

    fun handleUri(uri: Uri?) {
        uri ?: return
        if (uri.scheme?.startsWith("me.fezer") == true && uri.host == "scan") {
            uri.getQueryParameter("code")?.trim()?.takeIf { it.isNotEmpty() }?.let { code ->
                _pendingScanCode.tryEmit(code)
            }
        }
    }
}
