package me.fezer.core.util

import android.net.Uri

/**
 * Central service for Fezer QR code URL handling.
 * Matches iOS QRCodeService: extracts tool/bundle code from Fezer scan URLs.
 * Supports: https://fezer.app/scan?code=TOOL-xxx, me.fezer://scan?code=TOOL-xxx
 */
object QRCodeService {
    const val BASE_URL = "https://fezer.app"
    const val SCAN_PATH = "/scan"

    /**
     * Extracts the tool/bundle code from a Fezer scan URL.
     */
    fun extractCode(urlString: String): String? {
        val trimmed = urlString.trim()
        if (trimmed.isEmpty()) return null
        return runCatching {
            val uri = Uri.parse(trimmed)
            val code = uri.getQueryParameter("code")?.trim()
            if (code.isNullOrEmpty()) return@runCatching null
            // Universal link: https://fezer.app/scan?code=TOOL-xxx
            if (uri.host?.contains("fezer.app") == true && uri.path?.endsWith("/scan") == true) {
                return@runCatching code
            }
            // Custom scheme: me.fezer://scan?code=TOOL-xxx
            if (uri.scheme?.startsWith("me.fezer") == true && uri.host == "scan") {
                return@runCatching code
            }
            null
        }.getOrNull()
    }

    /**
     * Extracts code from raw string (may be URL or plain code).
     */
    fun extractCodeFromRaw(raw: String): String {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return ""
        return extractCode(trimmed) ?: trimmed
    }
}
