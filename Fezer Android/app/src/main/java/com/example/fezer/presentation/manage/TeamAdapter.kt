package com.example.fezer.presentation.manage

import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.recyclerview.widget.DiffUtil
import androidx.recyclerview.widget.ListAdapter
import androidx.recyclerview.widget.RecyclerView
import com.example.fezer.R
import com.example.fezer.core.model.Team

class TeamAdapter(private val onTeamClick: (Team) -> Unit) :
    ListAdapter<Team, TeamAdapter.TeamViewHolder>(DiffCallback) {

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): TeamViewHolder {
        val view = LayoutInflater.from(parent.context)
            .inflate(R.layout.view_manage_team_row, parent, false)
        return TeamViewHolder(view)
    }

    override fun onBindViewHolder(holder: TeamViewHolder, position: Int) {
        holder.bind(getItem(position), position == itemCount - 1, onTeamClick)
    }

    class TeamViewHolder(itemView: View) : RecyclerView.ViewHolder(itemView) {
        private val teamName: TextView = itemView.findViewById(R.id.teamName)
        private val teamMeta: TextView = itemView.findViewById(R.id.teamMeta)
        private val divider: View = itemView.findViewById(R.id.teamDivider)

        fun bind(team: Team, isLast: Boolean, onTeamClick: (Team) -> Unit) {
            teamName.text = team.name
            val context = itemView.context
            val membersText = context.resources.getQuantityString(
                R.plurals.manage_people_member_count,
                team.memberCount,
                team.memberCount
            )
            val companyText = team.companyName?.takeIf { it.isNotBlank() }
            teamMeta.text = when {
                companyText != null -> context.getString(
                    R.string.manage_people_team_meta_with_company,
                    membersText,
                    companyText
                )
                else -> membersText
            }
            divider.visibility = if (isLast) View.GONE else View.VISIBLE
            itemView.setOnClickListener { onTeamClick(team) }
        }
    }

    private object DiffCallback : DiffUtil.ItemCallback<Team>() {
        override fun areItemsTheSame(oldItem: Team, newItem: Team): Boolean = oldItem.id == newItem.id
        override fun areContentsTheSame(oldItem: Team, newItem: Team): Boolean = oldItem == newItem
    }
}

