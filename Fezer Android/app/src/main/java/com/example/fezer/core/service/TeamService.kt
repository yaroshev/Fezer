package com.example.fezer.core.service

import android.content.Context
import com.example.fezer.auth.SupabaseClientManager
import com.example.fezer.core.model.FezerUser
import com.example.fezer.core.model.Project
import com.example.fezer.core.model.Team
import com.example.fezer.core.model.TeamMember
import com.example.fezer.core.model.TeamRole
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.util.UUID

class TeamService(context: Context) {

    private val client = SupabaseClientManager.getInstance(context).client
    private val json = Json { ignoreUnknownKeys = true }

    suspend fun fetchTeams(includeInactive: Boolean = true): List<Team> = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("teams")
                .select(columns = Columns.raw(TEAM_COLUMNS)) {
                    order("created_at", Order.DESCENDING)
                }
        }.getOrElse { return@withContext emptyList() }

        val teams = decodeList<TeamDto>(response.data).mapNotNull { it.toDomain() }
        if (includeInactive) teams else teams.filter { !it.description.isNullOrBlank() || it.memberCount > 0 }
    }

    suspend fun searchTeams(query: String): List<Team> = withContext(Dispatchers.IO) {
        val sanitized = query.trim()
        val teams = fetchTeams()
        if (sanitized.isEmpty()) return@withContext teams

        val normalizedQuery = sanitized.lowercase()
        teams.filter { team ->
            team.name.lowercase().contains(normalizedQuery) ||
                (team.description?.lowercase()?.contains(normalizedQuery) ?: false) ||
                (team.companyName?.lowercase()?.contains(normalizedQuery) ?: false)
        }
    }

    suspend fun fetchTeamMembers(teamId: UUID): List<TeamMember> = withContext(Dispatchers.IO) {
        val response = runCatching {
            client.from("team_members")
                .select(columns = Columns.raw(TEAM_MEMBER_COLUMNS)) {
                    filter { eq("team_id", teamId.toString()) }
                    order("joined_at", Order.ASCENDING)
                }
        }.getOrElse { return@withContext emptyList() }

        decodeList<TeamMemberDto>(response.data).mapNotNull { it.toDomain() }
    }

    @Serializable
    private data class TeamDto(
        val id: String,
        val name: String,
        val description: String? = null,
        @SerialName("created_by") val createdBy: String,
        @SerialName("created_at") val createdAt: String,
        @SerialName("updated_at") val updatedAt: String? = null,
        @SerialName("company_id") val companyId: String? = null,
        val company: CompanyDto? = null,
        val creator: CreatorDto? = null,
        @SerialName("team_members") val teamMembers: List<CountWrapper>? = null
    ) {
        fun toDomain(): Team? {
            val teamId = runCatching { UUID.fromString(id) }.getOrNull() ?: return null
            val creatorId = runCatching { UUID.fromString(createdBy) }.getOrNull() ?: return null
            val createdInstant = Project.parseInstant(createdAt) ?: return null
            val updatedInstant = Project.parseInstant(updatedAt)
            val companyUuid = companyId?.let { runCatching { UUID.fromString(it) }.getOrNull() }
            val createdByName = creator?.let {
                listOfNotNull(it.firstName, it.lastName).joinToString(" ").trim().takeIf { name -> name.isNotBlank() }
            }
            val memberCount = teamMembers?.firstOrNull()?.count ?: 0

            return Team(
                id = teamId,
                name = name,
                description = description,
                createdAt = createdInstant,
                createdBy = creatorId,
                updatedAt = updatedInstant,
                companyId = companyUuid,
                companyName = company?.name,
                createdByName = createdByName,
                memberCount = memberCount,
                leaderId = null,
                leaderName = null
            )
        }
    }

    @Serializable
    private data class CompanyDto(val name: String?)

    @Serializable
    private data class CreatorDto(
        @SerialName("first_name") val firstName: String? = null,
        @SerialName("last_name") val lastName: String? = null
    )

    @Serializable
    private data class CountWrapper(val count: Int? = null)

    @Serializable
    private data class TeamMemberDto(
        val id: String,
        @SerialName("team_id") val teamId: String,
        @SerialName("user_id") val userId: String,
        val role: String,
        @SerialName("joined_at") val joinedAt: String,
        val user: MemberUserDto? = null
    ) {
        fun toDomain(): TeamMember? {
            val memberId = runCatching { UUID.fromString(id) }.getOrNull() ?: return null
            val teamUuid = runCatching { UUID.fromString(teamId) }.getOrNull() ?: return null
            val userUuid = runCatching { UUID.fromString(userId) }.getOrNull() ?: return null
            val joinedInstant = Project.parseInstant(joinedAt) ?: return null

            return TeamMember(
                id = memberId,
                teamId = teamUuid,
                userId = userUuid,
                role = TeamRole.from(role),
                joinedAt = joinedInstant,
                firstName = user?.firstName,
                lastName = user?.lastName,
                email = user?.email,
                userRole = user?.role?.let { FezerUser.UserRole.from(it) }
            )
        }
    }

    @Serializable
    private data class MemberUserDto(
        @SerialName("first_name") val firstName: String? = null,
        @SerialName("last_name") val lastName: String? = null,
        val email: String? = null,
        val role: String? = null
    )

    private inline fun <reified T> decodeList(data: String?): List<T> {
        if (data.isNullOrBlank()) return emptyList()
        return runCatching { json.decodeFromString<List<T>>(data) }.getOrElse { emptyList() }
    }

    private companion object {
        private val TEAM_COLUMNS = """
            id,
            name,
            description,
            created_by,
            created_at,
            updated_at,
            company_id,
            company:companies!teams_company_id_fkey(name),
            creator:users!teams_created_by_fkey(first_name,last_name),
            team_members(count)
        """.trimIndent()

        private val TEAM_MEMBER_COLUMNS = """
            id,
            team_id,
            user_id,
            role,
            joined_at,
            user:users!team_members_user_id_fkey(first_name,last_name,email,role)
        """.trimIndent()
    }
}

