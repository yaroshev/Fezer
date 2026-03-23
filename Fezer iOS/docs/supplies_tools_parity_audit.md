# Supplies ↔ Tools Parity Audit

**Goal:** Supplies must feel as rich and powerful as tools. Brutally useful and scalable from solo contractor to multi-thousand corp.

---

## Current Gap (Tools have it, Supplies don't)

| Feature | Tools | Supplies |
|---------|-------|----------|
| **Selection mode** | ✅ Multi-select, Select All | ❌ None |
| **Batch action bar** | ✅ Print, Assign, Inspect, Bundle, Edit, Delete | ❌ None |
| **Bulk add** | ✅ BulkAddToolsSheet (queue, quantity, image, category) | ❌ Long-press FAB switches to Tools |
| **Bulk edit** | ✅ BulkEditToolsSheet (category, status, photo, company) | ❌ None |
| **Bulk assign** | ✅ BulkAssignToolsView | ✅ BulkAssignSupplysView exists |
| **Toolbar menu** | ✅ Select, Bulk Add, Bundles, Filter, Stats, Scanner | ❌ Filter only |
| **Organization modes** | ✅ 5: ownership, project, category, status, bundle | ❌ 2: project, category |
| **Collapsible sections** | ✅ Section headers, expand/collapse, swipe delete section | ❌ Flat sections |
| **Stats view** | ✅ InventoryStatsView (hero, status, category, project, value) | ❌ Tools-only |
| **Print QR** | ✅ Single + batch | ✅ SupplyQRCodesPrintPreviewView exists, not wired to selection |
| **Scanner** | ✅ ScannerView from toolbar | ❌ No entry point |
| **Context menu** | ✅ Inspect, Select, Print, Delete | ❌ Delete only (swipe) |
| **moveToProject** | ✅ InventoryManager | ❌ None for supplies |

---

## Implementation Plan

### Phase 1: Selection + Batch Bar (highest impact)
- Add `supplySelection: (selectedIds, supplies)?` binding to MySuppliesView
- WarehouseView: show selection bar when `selectedTab == .supplies && supplySelection != nil`
- Supply actions: Print, Assign, Edit, Delete (no Inspect/Bundle for consumables)
- MySuppliesView: selection mode, Select All, selection rows

### Phase 2: Bulk Add Supplies
- BulkAddSuppliesSheet: name, quantity per item, unit, category, default quantity, queue
- Wire FAB long-press on Supplies tab → BulkAddSuppliesSheet (not switch to Tools)
- SupplyService.batchCreate if needed

### Phase 3: Bulk Edit + Assign
- BulkEditSuppliesSheet: category, project, quantity delta, unit
- Wire BulkAssignSupplysView to selection bar
- InventoryManager.moveSuppliesToProject

### Phase 4: MySuppliesView Richness
- Toolbar: Select, Bulk Add, Filter, Statistics, Scanner, Print (single from context)
- Collapsible section headers (mirror tools)
- Organization: add ownership mode (companyId)
- SupplyFilterState (status filter if supplies use status)

### Phase 5: Stats + Polish
- SupplyStatsView or extend InventoryStatsView with supplies tab/section
- Low-stock highlights in list
- Progress bar always visible (done)

---

## Patterns to Mirror

1. **BulkAddToolsSheet** → BulkAddSuppliesSheet (batch queue, quantity presets, apply-to-all)
2. **MyToolsView toolRow** → supplyRow with same density (avatar, metadata, price)
3. **sectionHeaderRow** → collapsible supply sections with count, swipe delete
4. **ToolFilterState / ToolsOrganization** → SupplyFilterState, expand SupplyOrganizationMode
5. **InventoryManager** → moveSuppliesToProject, organizeSuppliesByOwnership
