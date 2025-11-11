package com.example.fezer.core.model

import java.util.UUID

data class Assignment(
    val id: UUID,
    val projectName: String,
    val address: String,
    val taskSummary: String,
    val whenText: String? = null,
    val isNew: Boolean = false,
    val taskId: UUID? = null,
    val priority: TaskPriority? = null,
)


