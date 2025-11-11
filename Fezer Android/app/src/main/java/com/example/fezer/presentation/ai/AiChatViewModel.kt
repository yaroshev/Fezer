package com.example.fezer.presentation.ai

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

data class AiChatUiState(
    val messages: List<AiMessage> = emptyList(),
    val isSending: Boolean = false,
    val error: String? = null
)

class AiChatViewModel(app: Application) : AndroidViewModel(app) {

    private val assistant = AiAssistantStub()

    private val _state = MutableStateFlow(
        AiChatUiState(
            messages = listOf(
                AiMessage(
                    author = AiMessage.Author.ASSISTANT,
                    content = assistant.initialGreeting()
                )
            )
        )
    )
    val state: StateFlow<AiChatUiState> = _state.asStateFlow()

    fun sendMessage(text: String) {
        val trimmed = text.trim()
        if (trimmed.isEmpty() || _state.value.isSending) return

        val currentMessages = _state.value.messages.toMutableList()
        currentMessages.add(
            AiMessage(
                author = AiMessage.Author.USER,
                content = trimmed
            )
        )

        _state.value = _state.value.copy(messages = currentMessages, isSending = true, error = null)

        viewModelScope.launch {
            runCatching {
                assistant.respond(trimmed)
            }.onSuccess { reply ->
                val updated = _state.value.messages.toMutableList()
                updated.add(
                    AiMessage(
                        author = AiMessage.Author.ASSISTANT,
                        content = reply
                    )
                )
                _state.value = AiChatUiState(messages = updated, isSending = false, error = null)
            }.onFailure { throwable ->
                _state.value = _state.value.copy(isSending = false, error = throwable.message)
            }
        }
    }

    fun clearError() {
        _state.value = _state.value.copy(error = null)
    }
}

private class AiAssistantStub {
    private val cannedReplies = listOf(
        "Logged. Need anything else?",
        "Got it. Scheduling follow-up tasks now.",
        "Understood. I'll prep a warehouse pick list.",
        "Done. I'm syncing it with team leads.",
        "Acknowledged. I'll surface this in the next standup brief."
    )

    fun initialGreeting(): String =
        "Fezer Assistant online. Drop updates, ask for reports, or request assignments whenever you're ready."

    suspend fun respond(userMessage: String): String {
        delay(500) // simulate processing
        return cannedReplies.random()
    }
}


