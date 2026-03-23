package me.fezer.core.model

enum class OrganizationMode(val displayName: String) {
    OWNERSHIP("By Owner"),
    PROJECT("By Project"),
    CATEGORY("By Category"),
    STATUS("By Status"),
    BUNDLE("By Bundle"),
    ;

    companion object {
        val supplyModes: List<OrganizationMode> = listOf(PROJECT, CATEGORY, STATUS)
    }
}
