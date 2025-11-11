package com.example.fezer.presentation.ai

import java.time.Instant
import java.util.UUID

data class AiMessage(
    val id: UUID = UUID.randomUUID(),
    val author: Author,
    val content: String,
    val timestamp: Instant = Instant.now(),
) {
    enum class Author {
        USER,
        ASSISTANT
    }
}


