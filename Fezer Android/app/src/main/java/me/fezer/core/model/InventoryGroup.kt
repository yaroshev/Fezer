package me.fezer.core.model

data class InventoryGroup<T>(
    val id: String,
    val displayName: String,
    val icon: String? = null,
    val tint: String? = null,
    val companyId: String? = null,
    val bundleId: String? = null,
    val items: List<T>,
)
