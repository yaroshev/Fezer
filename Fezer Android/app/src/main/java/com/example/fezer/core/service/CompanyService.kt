package com.example.fezer.core.service

import android.content.Context
import com.example.fezer.auth.SupabaseClientManager
import com.example.fezer.core.model.Company
import com.example.fezer.core.model.Project
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.util.UUID

class CompanyService(context: Context) {

    private val client = SupabaseClientManager.getInstance(context).client
    private val json = Json { ignoreUnknownKeys = true }

    suspend fun fetchCompanies(includeInactive: Boolean = true): List<Company> = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("company_with_counts")
                .select(columns = Columns.raw(COMPANY_COLUMNS)) {
                    order("created_at", Order.DESCENDING)
                }
        }.getOrElse { return@withContext emptyList() }

        decodeList<CompanyDto>(response.data)
            .mapNotNull { it.toDomain() }
            .filter { includeInactive || it.isActive }
    }

    suspend fun searchCompanies(query: String, includeInactive: Boolean = true): List<Company> =
        withContext(Dispatchers.IO) {
            val sanitized = query.trim()
            val companies = fetchCompanies(includeInactive)
            if (sanitized.isEmpty()) return@withContext companies

            val normalized = sanitized.lowercase()
            companies.filter { company ->
                company.name.lowercase().contains(normalized) ||
                    company.slug.lowercase().contains(normalized)
            }
        }

    @Serializable
    private data class CompanyDto(
        val id: String,
        val name: String,
        val slug: String,
        @SerialName("is_active") val isActive: Boolean = true,
        @SerialName("created_by") val createdBy: String,
        @SerialName("created_at") val createdAt: String,
        @SerialName("updated_at") val updatedAt: String? = null,
        @SerialName("member_count") val memberCount: Int? = null
    ) {
        fun toDomain(): Company? {
            val companyId = runCatching { UUID.fromString(id) }.getOrNull() ?: return null
            val creatorId = runCatching { UUID.fromString(createdBy) }.getOrNull() ?: return null
            val createdInstant = Project.parseInstant(createdAt) ?: return null
            val updatedInstant = Project.parseInstant(updatedAt)

            return Company(
                id = companyId,
                name = name,
                slug = slug,
                isActive = isActive,
                createdBy = creatorId,
                createdAt = createdInstant,
                updatedAt = updatedInstant,
                memberCount = memberCount ?: 0
            )
        }
    }

    private inline fun <reified T> decodeList(data: String?): List<T> {
        if (data.isNullOrBlank()) return emptyList()
        return runCatching { json.decodeFromString<List<T>>(data) }.getOrElse { emptyList() }
    }

    private companion object {
        private val COMPANY_COLUMNS = """
            id,
            name,
            slug,
            is_active,
            created_by,
            created_at,
            updated_at,
            member_count
        """.trimIndent()
    }
}

