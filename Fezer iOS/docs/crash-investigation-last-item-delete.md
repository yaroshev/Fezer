# Crash Investigation: NSInternalInconsistencyException on Last Item Delete

## Crash Summary

- **Exception:** `NSInternalInconsistencyException`
- **Message:** Invalid update: invalid number of items in section 0. The number of items after the update (3) must equal the number before (2) plus/minus inserted/deleted/moved (0 inserted, 0 deleted, 0 moved).
- **Context:** `SwiftUI.UpdateCoalescingCollectionView` (List's backing UICollectionView)
- **Trigger:** Deleting the **last remaining** tool or supply

## Root Cause

**The view was swapped.** When empty, we showed `emptyState` instead of the List. When deleting the last item, we removed the List from the hierarchy. SwiftUI's List (UICollectionView) cannot reliably diff "remove entire list" + "data went to empty" in the same update cycle—the batch update becomes inconsistent.

## Fix

**Don't swap views. Keep the List always.** When empty, show the empty state as List content. The List stays in the hierarchy; only its content changes. SwiftUI's List is built to diff content changes.

```swift
List {
    if inventory.supplies.isEmpty {
        Section {
            OrgEmptyState(...)
        }
    } else {
        if isSelecting { ... }
        organizedSections
        if hasMore { LoadMoreSection }
    }
}
```

No conditional `if isEmpty { emptyState } else { suppliesList }`. One List, two content branches.
