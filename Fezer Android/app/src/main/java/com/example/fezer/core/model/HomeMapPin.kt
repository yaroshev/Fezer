package com.example.fezer.core.model

import java.util.UUID

data class HomeMapPin(
    val id: UUID,
    val latitude: Double,
    val longitude: Double,
    val kind: Kind,
    val project: Project? = null,
    val customIcon: String? = null,
    val customColorHex: String? = null,
    val isPersisted: Boolean = false,
) {
    enum class Kind {
        PROJECT,
        TASK,
        TEAM,
        INVENTORY,
        STORE,
        DRAFT,
        CUSTOM
    }
}


