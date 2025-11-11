package com.example.fezer.presentation.ai

import android.view.LayoutInflater
import android.view.ViewGroup
import androidx.recyclerview.widget.DiffUtil
import androidx.recyclerview.widget.ListAdapter
import androidx.recyclerview.widget.RecyclerView
import com.example.fezer.databinding.ItemAiMessageAssistantBinding
import com.example.fezer.databinding.ItemAiMessageUserBinding
import java.time.ZoneId
import java.time.format.DateTimeFormatter

class AiChatAdapter : ListAdapter<AiMessage, RecyclerView.ViewHolder>(DiffCallback) {

    private val timeFormatter = DateTimeFormatter.ofPattern("h:mm a").withZone(ZoneId.systemDefault())

    override fun getItemViewType(position: Int): Int {
        return when (getItem(position).author) {
            AiMessage.Author.USER -> TYPE_USER
            AiMessage.Author.ASSISTANT -> TYPE_ASSISTANT
        }
    }

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): RecyclerView.ViewHolder {
        val inflater = LayoutInflater.from(parent.context)
        return when (viewType) {
            TYPE_USER -> UserMessageViewHolder(
                ItemAiMessageUserBinding.inflate(inflater, parent, false)
            )

            else -> AssistantMessageViewHolder(
                ItemAiMessageAssistantBinding.inflate(inflater, parent, false)
            )
        }
    }

    override fun onBindViewHolder(holder: RecyclerView.ViewHolder, position: Int) {
        val message = getItem(position)
        val timestamp = timeFormatter.format(message.timestamp)
        when (holder) {
            is UserMessageViewHolder -> holder.bind(message.content, timestamp)
            is AssistantMessageViewHolder -> holder.bind(message.content, timestamp)
        }
    }

    private class UserMessageViewHolder(
        private val binding: ItemAiMessageUserBinding
    ) : RecyclerView.ViewHolder(binding.root) {
        fun bind(content: String, timestamp: String) {
            binding.messageText.text = content
            binding.timestampView.text = timestamp
        }
    }

    private class AssistantMessageViewHolder(
        private val binding: ItemAiMessageAssistantBinding
    ) : RecyclerView.ViewHolder(binding.root) {
        fun bind(content: String, timestamp: String) {
            binding.messageText.text = content
            binding.timestampView.text = timestamp
        }
    }

    private object DiffCallback : DiffUtil.ItemCallback<AiMessage>() {
        override fun areItemsTheSame(oldItem: AiMessage, newItem: AiMessage): Boolean = oldItem.id == newItem.id

        override fun areContentsTheSame(oldItem: AiMessage, newItem: AiMessage): Boolean = oldItem == newItem
    }

    companion object {
        private const val TYPE_USER = 1
        private const val TYPE_ASSISTANT = 2
    }
}


