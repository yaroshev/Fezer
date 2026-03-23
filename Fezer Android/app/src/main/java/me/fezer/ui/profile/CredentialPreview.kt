package me.fezer.ui.profile

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import androidx.core.content.FileProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import me.fezer.core.DataModule
import me.fezer.core.model.Credential
import java.io.File

/**
 * Opens a credential file in the system default viewer (images, PDFs, etc.).
 */
suspend fun openCredentialInExternalApp(
    credential: Credential,
    context: android.content.Context,
): Boolean = withContext(Dispatchers.IO) {
    val result = DataModule.credentialsRepository.downloadCredentialFile(credential.filePath)
    result.fold(
        onSuccess = { bytes ->
            val cacheDir = context.cacheDir
            val file = File(cacheDir, "credential_${credential.id}.${credential.fileType.lowercase()}")
            file.writeBytes(bytes)
            val uri = FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                file,
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, getMimeType(credential.fileType))
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            try {
                context.startActivity(Intent.createChooser(intent, "Open"))
                true
            } catch (e: Exception) {
                false
            }
        },
        onFailure = { false },
    )
}

private fun getMimeType(fileType: String): String = when (fileType.lowercase()) {
    "pdf" -> "application/pdf"
    "jpg", "jpeg" -> "image/jpeg"
    "png" -> "image/png"
    "gif" -> "image/gif"
    else -> "application/octet-stream"
}

/**
 * Generates a thumbnail bitmap for a credential.
 * For images: decodes the image bytes.
 * For PDFs: renders the first page.
 */
suspend fun loadCredentialThumbnail(credential: Credential): Bitmap? = withContext(Dispatchers.IO) {
    val result = DataModule.credentialsRepository.downloadCredentialFile(credential.filePath)
    result.fold(
        onSuccess = { bytes ->
            when {
                credential.isImageFile -> {
                    android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.let { bitmap ->
                        val maxSize = 360
                        if (bitmap.width > maxSize || bitmap.height > maxSize) {
                            val scale = maxSize.toFloat() / maxOf(bitmap.width, bitmap.height)
                            val scaled = android.graphics.Bitmap.createScaledBitmap(
                                bitmap,
                                (bitmap.width * scale).toInt(),
                                (bitmap.height * scale).toInt(),
                                true,
                            )
                            if (scaled != bitmap) bitmap.recycle()
                            scaled
                        } else bitmap
                    }
                }
                credential.isPdfFile -> {
                    val file = File.createTempFile("pdf_thumb_", ".pdf")
                    try {
                        file.writeBytes(bytes)
                        val pfd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
                        val renderer = PdfRenderer(pfd)
                        val page = renderer.openPage(0)
                        val scale = 360f / maxOf(page.width, page.height).coerceAtLeast(1)
                        val bitmap = Bitmap.createBitmap(
                            (page.width * scale).toInt().coerceAtLeast(1),
                            (page.height * scale).toInt().coerceAtLeast(1),
                            Bitmap.Config.ARGB_8888,
                        )
                        page.render(bitmap, null, null, 1) // RENDER_MODE_FOR_DISPLAY
                        page.close()
                        renderer.close()
                        pfd.close()
                        bitmap
                    } finally {
                        file.delete()
                    }
                }
                else -> null
            }
        },
        onFailure = { null },
    )
}
