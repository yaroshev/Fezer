package me.fezer.core.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class Credential(
    val id: String,
    @SerialName("user_id") val userId: String,
    val title: String,
    val description: String? = null,
    @SerialName("file_path") val filePath: String,
    @SerialName("file_name") val fileName: String,
    @SerialName("file_type") val fileType: String,
    @SerialName("file_size") val fileSize: Int? = null,
    @SerialName("issue_date") val issueDate: String? = null,
    @SerialName("expiry_date") val expiryDate: String? = null,
    @SerialName("issuing_organization") val issuingOrganization: String? = null,
    @SerialName("created_at") val createdAt: String? = null,
    @SerialName("updated_at") val updatedAt: String? = null,
) {
    val isExpired: Boolean
        get() = expiryDate?.let { parseDate(it) }?.let { it < java.util.Date() } == true

    val isExpiringSoon: Boolean
        get() {
            val exp = expiryDate?.let { parseDate(it) } ?: return false
            val now = java.util.Date()
            val thirtyDaysFromNow = java.util.Calendar.getInstance().apply { add(java.util.Calendar.DAY_OF_YEAR, 30) }.time
            return exp <= thirtyDaysFromNow && exp >= now
        }

    val statusColor: Long
        get() = when {
            isExpired -> 0xFFFF0000.toLong() // red
            isExpiringSoon -> 0xFFFF9800.toLong() // orange
            else -> 0xFF4CAF50.toLong() // green
        }

    val statusText: String
        get() = when {
            isExpired -> "Expired"
            isExpiringSoon -> "Expiring Soon"
            else -> "Valid"
        }

    val formattedFileSize: String
        get() = fileSize?.let { formatBytes(it) } ?: "Unknown size"

    val fullFileUrl: String
        get() = "https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/credentials/$filePath"

    val isImageFile: Boolean
        get() = fileType.lowercase() in listOf("jpg", "jpeg", "png", "gif", "tiff", "bmp")

    val isPdfFile: Boolean
        get() = fileType.lowercase() == "pdf"

    private fun parseDate(s: String): java.util.Date? {
        return try {
            java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).parse(s)
        } catch (_: Exception) {
            null
        }
    }

    private fun formatBytes(bytes: Int): String {
        return when {
            bytes < 1024 -> "$bytes B"
            bytes < 1024 * 1024 -> "${bytes / 1024} KB"
            else -> "%.1f MB".format(bytes / (1024.0 * 1024.0))
        }
    }
}
