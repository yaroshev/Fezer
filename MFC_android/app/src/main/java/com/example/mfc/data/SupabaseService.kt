package com.example.mfc.data

import com.example.mfc.models.User
import com.example.mfc.models.UserRole
import io.github.jan.supabase.auth.Email
import io.github.jan.supabase.postgrest.Postgrest
import io.github.jan.supabase.postgrest.decodeSingle
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

class SupabaseService(private val postgrest: Postgrest = SupabaseClientProvider.client.postgrest) {

    private val auth = SupabaseClientProvider.client.auth

    suspend fun signIn(email: String, password: String): User = withContext(Dispatchers.IO) {
        val session = auth.signInWith(Email) {
            this.email = email
            this.password = password
        }
        val userId = session.user?.id ?: throw Exception("Authentication failed")
        fetchUserById(userId)
    }

    suspend fun signOut() = withContext(Dispatchers.IO) {
        auth.logout()
    }

    suspend fun fetchUserById(userId: String): User = withContext(Dispatchers.IO) {
        val response = postgrest.from("api.users")
            .select()
            .eq("id", userId)
            .single()
            .decodeSingle<UserResponse>()

        response.toDomain()
    }

    @Serializable
    private data class UserResponse(
        val id: String,
        val email: String,
        @SerialName("first_name") val firstName: String? = null,
        @SerialName("last_name") val lastName: String? = null,
        val role: String,
        @SerialName("phone_number") val phoneNumber: String? = null,
        @SerialName("avatar_url") val avatarUrl: String? = null,
        @SerialName("date_of_birth") val dateOfBirth: String? = null,
        val bio: String? = null,
        val department: String? = null,
        val position: String? = null,
        @SerialName("company_name") val companyName: String? = null,
        @SerialName("start_date") val startDate: String? = null
    ) {
        fun toDomain(): User {
            return User(
                id = id,
                email = email,
                firstName = firstName,
                lastName = lastName,
                role = UserRole.fromString(role),
                phoneNumber = phoneNumber,
                avatarUrl = avatarUrl,
                bio = bio,
                department = department,
                position = position
            )
        }
    }
} 