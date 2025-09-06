package com.example.fezer.clockin

import android.content.Context
import com.example.fezer.auth.SupabaseClientManager
import io.github.jan.supabase.postgrest.from
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

class ClockInRepository(private val context: Context) {
    private val client by lazy { SupabaseClientManager.getInstance(context).client }

    @Serializable
    data class AttendanceInsert(
        val id: String,
        @SerialName("user_id") val userId: String,
        @SerialName("project_id") val projectId: String,
        @SerialName("clock_in") val clockIn: String,
        @SerialName("photo_url") val photoUrl: String? = null,
        @SerialName("is_equipped") val isEquipped: Boolean,
        @SerialName("created_at") val createdAt: String,
    )

    @Serializable
    data class AttendanceUpdate(
        @SerialName("clock_out") val clockOut: String? = null,
        @SerialName("clock_out_photo_url") val clockOutPhotoUrl: String? = null,
        val notes: String? = null,
        @SerialName("work_photos") val workPhotos: List<String>? = null,
        @SerialName("project_id") val projectId: String? = null,
    )

    suspend fun createAttendance(insert: AttendanceInsert) {
        client.from("attendance").insert(insert)
    }

    suspend fun updateAttendance(id: String, update: AttendanceUpdate) {
        client.from("attendance").update(update) {
            filter { eq("id", id) }
        }
    }
}


