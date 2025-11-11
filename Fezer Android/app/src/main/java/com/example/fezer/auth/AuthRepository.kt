package com.example.fezer.auth

import android.content.Context
import com.example.fezer.core.model.FezerUser
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.gotrue.auth
import io.github.jan.supabase.gotrue.providers.builtin.Email
import io.github.jan.supabase.postgrest.query.Columns
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import java.util.UUID

class AuthRepository(private val context: Context) {
    private val client by lazy { SupabaseClientManager.getInstance(context).client }

    suspend fun signIn(email: String, password: String): FezerUser = withContext(Dispatchers.IO) {
        client.auth.signInWith(Email) {
            this.email = email
            this.password = password
        }

        val userId = client.auth.currentUserOrNull()?.id ?: throw IllegalStateException("No user after sign-in")

        val dbUser = client.from("api", "users").select(
            columns = Columns.raw(ColumnsStr)
        ) {
            filter {
                eq("id", userId)
            }
            single()
        }.decodeAs<ApiUser>()

        return@withContext dbUser.toModel()
    }

    suspend fun currentSessionUser(): FezerUser? = withContext(Dispatchers.IO) {
        val user = client.auth.currentUserOrNull() ?: return@withContext null
        val dbUser = client.from("api", "users").select(
            columns = Columns.raw(ColumnsStr)
        ) {
            filter { eq("id", user.id) }
            single()
        }.decodeAs<ApiUser>()
        return@withContext dbUser.toModel()
    }

    suspend fun fetchUserById(userId: UUID): FezerUser? = withContext(Dispatchers.IO) {
        runCatching {
            client.from("api", "users").select(
                columns = Columns.raw(ColumnsStr)
            ) {
                filter { eq("id", userId.toString()) }
                limit(1)
                single()
            }.decodeAs<ApiUser>().toModel()
        }.getOrNull()
    }

    suspend fun fetchUserByEmail(email: String): FezerUser? = withContext(Dispatchers.IO) {
        runCatching {
            client.from("api", "users").select(
                columns = Columns.raw(ColumnsStr)
            ) {
                filter { eq("email", email) }
                limit(1)
                single()
            }.decodeAs<ApiUser>().toModel()
        }.getOrNull()
    }

    suspend fun signOut() = withContext(Dispatchers.IO) {
        client.auth.signOut()
    }

    @Serializable
    private data class ApiUser(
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
        @SerialName("start_date") val startDate: String? = null,
    ) {
        fun toModel(): FezerUser {
            val uuid = runCatching { UUID.fromString(id) }.getOrElse { UUID.nameUUIDFromBytes(id.toByteArray()) }
            return FezerUser(
                id = uuid,
                email = email,
                firstName = firstName,
                lastName = lastName,
                role = FezerUser.UserRole.from(role),
                phoneNumber = phoneNumber,
                avatarUrl = avatarUrl,
                dateOfBirth = FezerUser.parseDate(dateOfBirth),
                bio = bio,
                department = department,
                position = position,
                companyName = companyName,
                startDate = FezerUser.parseDate(startDate),
            )
        }
    }

    private companion object {
        const val ColumnsStr = "id, email, first_name, last_name, role, phone_number, avatar_url, date_of_birth, bio, department, position, company_name, start_date"
    }
}


