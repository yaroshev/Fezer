package me.fezer.core.service

import kotlin.jvm.JvmName
import me.fezer.core.model.InventoryGroup
import me.fezer.core.model.ItemStatus
import me.fezer.core.model.OrganizationMode
import me.fezer.core.model.Supply
import me.fezer.core.model.Tool

object InventoryManager {

    fun inventorySortTool(a: Tool, b: Tool): Boolean {
        if (a.statusEnum.sortRank != b.statusEnum.sortRank) {
            return a.statusEnum.sortRank < b.statusEnum.sortRank
        }
        val nameCmp = a.name.compareTo(b.name, ignoreCase = true)
        if (nameCmp != 0) return nameCmp < 0
        return a.id < b.id
    }

    fun inventorySortSupply(a: Supply, b: Supply): Boolean {
        if (a.statusEnum.sortRank != b.statusEnum.sortRank) {
            return a.statusEnum.sortRank < b.statusEnum.sortRank
        }
        val nameCmp = a.name.compareTo(b.name, ignoreCase = true)
        if (nameCmp != 0) return nameCmp < 0
        return a.id < b.id
    }

    fun organizeByProject(tools: List<Tool>): List<InventoryGroup<Tool>> =
        tools.groupBy { it.projectName ?: "Unassigned" }
            .map { (key, items) -> InventoryGroup(key, key, items = items.sortedWith(::compareTools)) }
            .sortedBy { it.displayName.lowercase() }

    @JvmName("organizeByProjectSupplies")
    fun organizeByProject(supplies: List<Supply>): List<InventoryGroup<Supply>> =
        supplies.groupBy { it.projectName ?: "Unassigned" }
            .map { (key, items) -> InventoryGroup(key, key, items = items.sortedWith(::compareSupplies)) }
            .sortedBy { it.displayName.lowercase() }

    fun organizeByCategory(tools: List<Tool>): List<InventoryGroup<Tool>> =
        tools.groupBy { it.category ?: "Uncategorized" }
            .map { (key, items) -> InventoryGroup(key, key, items = items.sortedWith(::compareTools)) }
            .sortedBy { it.displayName.lowercase() }

    @JvmName("organizeByCategorySupplies")
    fun organizeByCategory(supplies: List<Supply>): List<InventoryGroup<Supply>> =
        supplies.groupBy { it.category ?: "Uncategorized" }
            .map { (key, items) -> InventoryGroup(key, key, items = items.sortedWith(::compareSupplies)) }
            .sortedBy { it.displayName.lowercase() }

    fun organizeByStatus(tools: List<Tool>): List<InventoryGroup<Tool>> =
        ItemStatus.entries.mapNotNull { status ->
            val group = tools.filter { it.statusEnum == status }
            if (group.isEmpty()) null
            else InventoryGroup(
                status.raw,
                status.displayName,
                items = group.sortedWith(::compareTools)
            )
        }

    @JvmName("organizeByStatusSupplies")
    fun organizeByStatus(supplies: List<Supply>): List<InventoryGroup<Supply>> =
        ItemStatus.entries.mapNotNull { status ->
            val group = supplies.filter { it.statusEnum == status }
            if (group.isEmpty()) null
            else InventoryGroup(
                status.raw,
                status.displayName,
                items = group.sortedWith(::compareSupplies)
            )
        }

    fun organizeByOwnership(tools: List<Tool>): List<InventoryGroup<Tool>> {
        val personal = tools.filter { it.companyId == null }
        val byCompany = tools.filter { it.companyId != null }.groupBy { it.companyId!! }
        val result = mutableListOf<InventoryGroup<Tool>>()
        if (personal.isNotEmpty()) {
            result.add(InventoryGroup("personal", "My Tools", items = personal.sortedWith(::compareTools)))
        }
        byCompany.toList()
            .sortedBy { (_, companyTools) -> companyTools.firstOrNull()?.companies?.name ?: "" }
            .forEach { (companyId, companyTools) ->
                val name = companyTools.firstOrNull()?.companies?.name ?: "Company"
                result.add(InventoryGroup(companyId, name, companyId = companyId, items = companyTools.sortedWith(::compareTools)))
            }
        return result
    }

    fun organizeByBundle(tools: List<Tool>): List<InventoryGroup<Tool>> =
        tools.groupBy { it.bundleId ?: "loose-tools" }
            .map { (key, grouped) ->
                val bundleId = grouped.firstOrNull()?.bundleId
                val displayName = if (bundleId == null) "Loose Tools"
                else (grouped.firstOrNull()?.toolBundles?.name?.trim()?.takeIf { it.isNotEmpty() } ?: "Unnamed Bundle")
                InventoryGroup(key, displayName, bundleId = bundleId, items = grouped.sortedWith(::compareTools))
            }
            .sortedWith { a, b ->
                when {
                    a.displayName == "Loose Tools" -> 1
                    b.displayName == "Loose Tools" -> -1
                    else -> a.displayName.compareTo(b.displayName, ignoreCase = true)
                }
            }

    fun filterTools(tools: List<Tool>, searchText: String, selectedStatuses: Set<ItemStatus>): List<Tool> =
        tools.filter { tool ->
            val matchesSearch = searchText.isEmpty() ||
                tool.name.contains(searchText, ignoreCase = true) ||
                (tool.category?.contains(searchText, ignoreCase = true) == true) ||
                (tool.tagNames?.any { it.contains(searchText, ignoreCase = true) } == true) ||
                (tool.serialNumber?.contains(searchText, ignoreCase = true) == true) ||
                (tool.projectName?.contains(searchText, ignoreCase = true) == true) ||
                (tool.toolBundles?.name?.contains(searchText, ignoreCase = true) == true)
            val matchesStatus = selectedStatuses.isEmpty() || selectedStatuses.contains(tool.statusEnum)
            matchesSearch && matchesStatus
        }

    fun filterSupplies(supplies: List<Supply>, searchText: String, selectedStatuses: Set<ItemStatus>): List<Supply> =
        supplies.filter { supply ->
            val matchesSearch = searchText.isEmpty() ||
                supply.name.contains(searchText, ignoreCase = true) ||
                (supply.category?.contains(searchText, ignoreCase = true) == true) ||
                (supply.serialNumber?.contains(searchText, ignoreCase = true) == true) ||
                (supply.projectName?.contains(searchText, ignoreCase = true) == true)
            val matchesStatus = selectedStatuses.isEmpty() || selectedStatuses.contains(supply.statusEnum)
            matchesSearch && matchesStatus
        }

    fun stats(tools: List<Tool>): InventoryStats {
        val statusCounts = tools.groupingBy { it.statusEnum }.eachCount()
        val attention = tools.count { it.statusEnum == ItemStatus.MAINTENANCE || it.statusEnum == ItemStatus.LOST }
        return InventoryStats(
            total = tools.size,
            totalValue = tools.mapNotNull { it.purchasePrice }.sum(),
            needingAttention = attention,
            available = statusCounts[ItemStatus.AVAILABLE] ?: 0,
            checkedOut = statusCounts[ItemStatus.CHECKED_OUT] ?: 0,
            maintenance = statusCounts[ItemStatus.MAINTENANCE] ?: 0,
            lost = statusCounts[ItemStatus.LOST] ?: 0,
        )
    }

    private fun compareTools(a: Tool, b: Tool): Int {
        if (a.statusEnum.sortRank != b.statusEnum.sortRank) return a.statusEnum.sortRank - b.statusEnum.sortRank
        val nameCmp = a.name.compareTo(b.name, ignoreCase = true)
        if (nameCmp != 0) return nameCmp
        return a.id.compareTo(b.id)
    }

    private fun compareSupplies(a: Supply, b: Supply): Int {
        if (a.statusEnum.sortRank != b.statusEnum.sortRank) return a.statusEnum.sortRank - b.statusEnum.sortRank
        val nameCmp = a.name.compareTo(b.name, ignoreCase = true)
        if (nameCmp != 0) return nameCmp
        return a.id.compareTo(b.id)
    }
}

data class InventoryStats(
    val total: Int,
    val totalValue: Double,
    val needingAttention: Int,
    val available: Int,
    val checkedOut: Int,
    val maintenance: Int,
    val lost: Int,
) {
    val formattedTotalValue: String get() = "%.2f".format(totalValue).let { "$$it" }
}
