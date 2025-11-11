package com.example.fezer.presentation.home

import android.view.LayoutInflater
import android.view.ViewGroup
import androidx.core.content.ContextCompat
import androidx.recyclerview.widget.DiffUtil
import androidx.recyclerview.widget.ListAdapter
import androidx.recyclerview.widget.RecyclerView
import com.example.fezer.R
import com.example.fezer.core.model.Assignment
import com.example.fezer.core.model.TaskPriority
import com.example.fezer.databinding.ViewHomeAssignmentRowBinding

class AssignmentAdapter(
    private val onAssignmentSelected: (Assignment) -> Unit
) : ListAdapter<Assignment, AssignmentAdapter.AssignmentViewHolder>(DiffCallback) {

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): AssignmentViewHolder {
        val binding = ViewHomeAssignmentRowBinding.inflate(
            LayoutInflater.from(parent.context), parent, false
        )
        return AssignmentViewHolder(binding, onAssignmentSelected)
    }

    override fun onBindViewHolder(holder: AssignmentViewHolder, position: Int) {
        holder.bind(getItem(position))
    }

    class AssignmentViewHolder(
        private val binding: ViewHomeAssignmentRowBinding,
        private val onAssignmentSelected: (Assignment) -> Unit
    ) : RecyclerView.ViewHolder(binding.root) {

        fun bind(assignment: Assignment) = with(binding) {
            titleView.text = assignment.taskSummary
            projectView.text = assignment.projectName
            whenView.text = assignment.whenText ?: root.context.getString(R.string.home_assignments_no_due_date)
            val priorityText = assignment.priority?.name?.lowercase()?.replaceFirstChar { it.uppercase() } ?: "Normal"
            priorityLabel.text = priorityText
            val badgeColor = when (assignment.priority) {
                TaskPriority.CRITICAL -> R.color.fezer_error
                TaskPriority.HIGH -> R.color.fezer_secondary
                TaskPriority.MEDIUM -> R.color.fezer_primary
                TaskPriority.LOW -> R.color.fezer_success
                else -> R.color.fezer_on_surface_variant
            }
            priorityBadge.setCardBackgroundColor(ContextCompat.getColor(root.context, badgeColor))
            moreView.setOnClickListener { onAssignmentSelected(assignment) }
            root.setOnClickListener { onAssignmentSelected(assignment) }
        }
    }

    private object DiffCallback : DiffUtil.ItemCallback<Assignment>() {
        override fun areItemsTheSame(oldItem: Assignment, newItem: Assignment): Boolean = oldItem.id == newItem.id

        override fun areContentsTheSame(oldItem: Assignment, newItem: Assignment): Boolean = oldItem == newItem
    }
}

