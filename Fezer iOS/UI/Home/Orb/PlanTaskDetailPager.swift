import SwiftUI

struct PlanTaskDetailPager: View {
    let tasks: [Obj]
    @Binding var selectedIndex: Int
    /// When `false`, centered pages must not fetch (inactive home tab and/or sheet not meaningfully expanded).
    var planLoadsActive: Bool = true
    var onOpenTaskAssistant: (() -> Void)? = nil

    private let tint = Color(hex: "1D9E75")
    private let pageSpring: Animation = .interactiveSpring(response: 0.38, dampingFraction: 0.86)

    @State private var dragOffset: CGFloat = 0
    /// While the user is clearly paging horizontally, the plan card’s vertical `ScrollView` is disabled so the two axes don’t fight.
    @State private var suppressPlanCardVerticalScroll = false

    private var clampedIndex: Int {
        guard !tasks.isEmpty else { return 0 }
        return min(max(0, selectedIndex), tasks.count - 1)
    }

    var body: some View {
        if tasks.isEmpty {
            Color.clear
        } else {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack(alignment: .topLeading) {
                    ForEach(Array(tasks.enumerated()), id: \.element.id) { idx, task in
                        PlanTaskDetailPage(
                            task: task,
                            tint: tint,
                            isActivePage: idx == clampedIndex,
                            planLoadsActive: planLoadsActive,
                            suppressVerticalScroll: suppressPlanCardVerticalScroll,
                            onOpenTaskAssistant: onOpenTaskAssistant
                        )
                        .frame(width: w, height: h)
                        .offset(x: CGFloat(idx - clampedIndex) * w + dragOffset)
                    }
                }
                .clipped()
                .contentShape(Rectangle())
                .gesture(horizontalPageGesture(pageWidth: w))
                .animation(pageSpring, value: clampedIndex)
            }
            .onChange(of: tasks.map(\.id)) { _, ids in
                if selectedIndex >= ids.count {
                    selectedIndex = max(0, ids.count - 1)
                }
            }
        }
    }

    private func horizontalPageGesture(pageWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 15, coordinateSpace: .local)
            .onChanged { value in
                let adx = abs(value.translation.width)
                let ady = abs(value.translation.height)
                let horizontalDominant = adx >= ady
                suppressPlanCardVerticalScroll = horizontalDominant && adx > 2
                if horizontalDominant {
                    dragOffset = value.translation.width
                }
            }
            .onEnded { value in
                suppressPlanCardVerticalScroll = false
                let isHorizontal = abs(value.translation.width) > abs(value.translation.height)
                guard isHorizontal else {
                    withAnimation(pageSpring) { dragOffset = 0 }
                    return
                }

                let threshold = pageWidth * 0.25
                let dx = value.translation.width
                let predicted = value.predictedEndTranslation.width
                var newIndex = selectedIndex
                if dx < -threshold || predicted < -pageWidth * 0.4 {
                    newIndex = selectedIndex >= tasks.count - 1 ? 0 : selectedIndex + 1
                } else if dx > threshold || predicted > pageWidth * 0.4 {
                    newIndex = selectedIndex <= 0 ? tasks.count - 1 : selectedIndex - 1
                }

                withAnimation(pageSpring) {
                    selectedIndex = newIndex
                    dragOffset = 0
                }
            }
    }
}
