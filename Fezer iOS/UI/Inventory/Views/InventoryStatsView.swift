import SwiftUI

struct InventoryStatsView: View {
    let tools: [Tool]

    @Environment(\.colorScheme) private var colorScheme
    @State private var showCategoriesSheet = false
    @State private var showTagsSheet = false

    private var stats: DetailedInventoryStats {
        DetailedInventoryStats.compute(from: tools)
    }

    var body: some View {
        List {
            heroSection
            statusSection
            if !stats.categoryBreakdown.isEmpty {
                categorySection
            }
            if !stats.projectBreakdown.isEmpty {
                projectSection
            }
            valueInsightsSection
            quickActionsSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Inventory Insights")
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $showCategoriesSheet) {
            ManageToolCategoriesSheet()
        }
        .sheet(isPresented: $showTagsSheet) {
            ManageToolTagsSheet()
        }
    }

    // MARK: - Hero

    private var heroSection: some View {
        Section {
            VStack(spacing: 20) {
                HStack(spacing: 0) {
                    heroMetric(
                        value: "\(stats.basic.total)",
                        label: "Total Tools",
                        icon: "wrench.and.screwdriver",
                        tint: .accentColor
                    )

                    dividerBar

                    heroMetric(
                        value: stats.basic.formattedTotalValue,
                        label: "Total Value",
                        icon: "dollarsign.circle",
                        tint: .green
                    )
                }

                healthGauge
            }
            .padding(.vertical, 8)
        }
    }

    private func heroMetric(value: String, label: String, icon: String, tint: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(
                    Circle().fill(tint.opacity(0.12))
                )

            Text(value)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var dividerBar: some View {
        Rectangle()
            .fill(.quaternary)
            .frame(width: 1, height: 60)
    }

    private var healthGauge: some View {
        let score = stats.healthScore
        let color: Color = score >= 0.8 ? .green : score >= 0.5 ? .orange : .red
        let label = score >= 0.8 ? "Healthy" : score >= 0.5 ? "Fair" : "Needs Attention"

        return VStack(spacing: 8) {
            HStack {
                Text("Inventory Health")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(Int(score * 100))% — \(label)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(color)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(color.opacity(0.15))
                        .frame(height: 8)

                    Capsule()
                        .fill(color.gradient)
                        .frame(width: max(geo.size.width * score, 4), height: 8)
                }
            }
            .frame(height: 8)
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Status Breakdown

    private var statusSection: some View {
        Section {
            statusBar
                .padding(.vertical, 4)

            ForEach(stats.statusBreakdown) { stat in
                if stat.count > 0 {
                    NavigationLink {
                        statusToolsList(stat)
                    } label: {
                        statusRow(stat)
                    }
                } else {
                    statusRow(stat)
                        .foregroundStyle(.tertiary)
                }
            }
        } header: {
            Text("Status Breakdown")
        }
    }

    private var statusBar: some View {
        GeometryReader { geo in
            let total = max(stats.basic.total, 1)
            HStack(spacing: 2) {
                ForEach(stats.statusBreakdown) { stat in
                    if stat.count > 0 {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(stat.status.color.gradient)
                            .frame(width: max(geo.size.width * (Double(stat.count) / Double(total)) - 2, 4))
                    }
                }
            }
        }
        .frame(height: 12)
        .clipShape(Capsule())
    }

    private func statusRow(_ stat: DetailedInventoryStats.StatusStat) -> some View {
        HStack(spacing: 12) {
            Image(systemName: stat.status.icon)
                .font(.body.weight(.medium))
                .foregroundStyle(stat.status.color)
                .frame(width: 28)

            Text(stat.status.displayName)
                .font(.body)

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(stat.count)")
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                if stats.basic.total > 0 {
                    Text("\(Int(stat.percentage * 100))%")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func statusToolsList(_ stat: DetailedInventoryStats.StatusStat) -> some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: stat.status.icon)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(stat.status.color)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(stat.status.color.opacity(0.12)))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(stat.count) tool\(stat.count == 1 ? "" : "s")")
                            .font(.headline)
                        Text(stat.formattedValue)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                ForEach(stat.tools.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) { tool in
                    toolMiniRow(tool)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(stat.status.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Categories

    private var topCategories: [DetailedInventoryStats.CategoryStat] {
        Array(stats.categoryBreakdown.prefix(6))
    }

    private var categorySection: some View {
        Section {
            ForEach(topCategories) { cat in
                categoryRow(cat)
            }
            if stats.categoryBreakdown.count > 6 {
                NavigationLink {
                    allCategoriesList
                } label: {
                    Label("View All \(stats.categoryBreakdown.count) Categories", systemImage: "folder")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.accentColor)
                }
            }
        } header: {
            Text("By Category")
        }
    }

    private func categoryRow(_ cat: DetailedInventoryStats.CategoryStat) -> some View {
        HStack(spacing: 12) {
            Text(cat.name)
                .font(.body)
                .lineLimit(1)

            Spacer()

            Text(cat.formattedValue)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("\(cat.count)")
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color.accentColor)
                .frame(minWidth: 28, alignment: .trailing)
        }
        .padding(.vertical, 2)
    }

    private var allCategoriesList: some View {
        List {
            ForEach(stats.categoryBreakdown) { cat in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(cat.name)
                            .font(.body)
                        Text("\(Int(cat.percentage * 100))% of inventory")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(cat.count) tools")
                            .font(.subheadline.weight(.medium))
                        Text(cat.formattedValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("All Categories")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Projects

    private var topProjects: [DetailedInventoryStats.ProjectStat] {
        Array(stats.projectBreakdown.prefix(5))
    }

    private var projectSection: some View {
        Section {
            ForEach(topProjects) { proj in
                NavigationLink {
                    projectToolsList(proj)
                } label: {
                    projectRow(proj)
                }
            }
            if stats.projectBreakdown.count > 5 {
                NavigationLink {
                    allProjectsList
                } label: {
                    Label("View All \(stats.projectBreakdown.count) Projects", systemImage: "building.2")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.accentColor)
                }
            }
        } header: {
            Text("By Project")
        }
    }

    private func projectRow(_ proj: DetailedInventoryStats.ProjectStat) -> some View {
        HStack(spacing: 12) {
            Text(proj.name)
                .font(.body)
                .lineLimit(1)

            Spacer()

            Text(proj.formattedValue)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("\(proj.count)")
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.indigo)
                .frame(minWidth: 28, alignment: .trailing)
        }
        .padding(.vertical, 2)
    }

    private func projectToolsList(_ proj: DetailedInventoryStats.ProjectStat) -> some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "building.2.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.indigo)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.indigo.opacity(0.12)))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(proj.count) tool\(proj.count == 1 ? "" : "s")")
                            .font(.headline)
                        Text(proj.formattedValue)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                ForEach(proj.tools.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) { tool in
                    toolMiniRow(tool)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(proj.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var allProjectsList: some View {
        List {
            ForEach(stats.projectBreakdown) { proj in
                NavigationLink {
                    projectToolsList(proj)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(proj.name)
                                .font(.body)
                            Text("\(Int(proj.percentage * 100))% of inventory")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(proj.count) tools")
                                .font(.subheadline.weight(.medium))
                            Text(proj.formattedValue)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("All Projects")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Value Insights

    private var valueInsightsSection: some View {
        Section {
            insightRow(
                icon: "chart.line.uptrend.xyaxis",
                title: "Average Value",
                value: stats.formattedAverageValue,
                tint: .blue
            )

            insightRow(
                icon: "chart.bar",
                title: "Median Value",
                value: stats.formattedMedianValue,
                tint: .cyan
            )

            if let top = stats.highestValueTool, (top.purchasePrice ?? 0) > 0 {
                HStack(spacing: 12) {
                    Image(systemName: "trophy.fill")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.yellow)
                        .frame(width: 28)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Most Valuable")
                            .font(.body)
                        Text(top.name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Text(top.formattedPrice)
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }

            if stats.basic.needingAttention > 0 {
                insightRow(
                    icon: "exclamationmark.triangle.fill",
                    title: "Value at Risk",
                    value: stats.formattedValueAtRisk,
                    tint: .red
                )
            }

            priceDataRow
        } header: {
            Text("Value Insights")
        }
    }

    private func insightRow(icon: String, title: String, value: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
                .foregroundStyle(tint)
                .frame(width: 28)

            Text(title)
                .font(.body)

            Spacer()

            Text(value)
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    private var priceDataRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "tag.fill")
                .font(.body.weight(.medium))
                .foregroundStyle(.teal)
                .frame(width: 28)

            Text("Priced")
                .font(.body)

            Spacer()

            Text("\(stats.toolsWithPrice) of \(stats.basic.total)")
                .font(.body.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    // MARK: - Quick Actions

    private var quickActionsSection: some View {
        Section {
            Button { showCategoriesSheet = true } label: {
                Label("Manage Categories", systemImage: "folder.badge.gearshape")
                    .font(.body)
            }

            Button { showTagsSheet = true } label: {
                Label("Manage Tags", systemImage: "tag")
                    .font(.body)
            }

            if !tools.isEmpty {
                NavigationLink {
                    QRCodesPrintPreviewView(tools: tools)
                } label: {
                    Label("Print QR Codes", systemImage: "qrcode")
                        .font(.body)
                }
            }
        } header: {
            Text("Manage")
        }
    }

    // MARK: - Shared Rows

    private func toolMiniRow(_ tool: Tool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: tool.iconSystemName)
                .font(.body.weight(.medium))
                .foregroundStyle(tool.itemStatus.color)
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tool.itemStatus.color.opacity(0.12))
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(tool.name)
                    .font(.body)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Circle().fill(tool.itemStatus.color).frame(width: 6, height: 6)
                    Text(tool.itemStatus.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let cat = tool.category {
                        Text("·").foregroundStyle(.quaternary)
                        Text(cat)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            Spacer()

            if let price = tool.purchasePrice, price > 0 {
                Text(tool.formattedPrice)
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}
