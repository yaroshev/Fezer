import SwiftUI

/// Row avatar for a V2 inventory object — matches `ToolAvatarView` / `SupplyAvatarView` on My Tools / Supplies.
struct InventoryObjectAvatarView: View {
    let object: Obj
    var size: CGFloat = 44

    var body: some View {
        Group {
            if object.isTool {
                ToolAvatarView(tool: object, size: size)
            } else if object.isSupply {
                SupplyAvatarView(supply: object, size: size)
            } else {
                RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                    .fill(Color.secondary.opacity(0.18))
                    .frame(width: size, height: size)
                    .overlay {
                        Image(systemName: object.iconSystemName)
                            .font(.system(size: size * 0.38, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
            }
        }
    }
}
