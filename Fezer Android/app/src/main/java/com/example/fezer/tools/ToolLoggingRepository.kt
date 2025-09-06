package com.example.fezer.tools

import android.content.Context
import com.example.fezer.auth.SupabaseClientManager
import io.github.jan.supabase.postgrest.from
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

class ToolLoggingRepository(private val context: Context) {
    private val client by lazy { SupabaseClientManager.getInstance(context).client }

    @Serializable
    data class ToolLogInsert(
        @SerialName("tool_id") val toolId: String,
        @SerialName("user_id") val userId: String,
        val action: String,
        val notes: String? = null,
        val location: String? = null,
        @SerialName("project_id") val projectId: String? = null,
        @SerialName("project_name") val projectName: String? = null,
    )

    suspend fun addToolLog(insert: ToolLogInsert) {
        client.from("tool_logs").insert(insert)
    }
}


