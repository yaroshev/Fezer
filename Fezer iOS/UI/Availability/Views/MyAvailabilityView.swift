import SwiftUI

struct MyAvailabilityView: View {
    let user: User
    @StateObject private var viewModel: MyAvailabilityViewModel
    
    @State private var selectedDay: Availability?
    @State private var dragActive = false
    @State private var toggledIndices: Set<Int> = []
    @State private var selectedDate: Date = Date()
    @State private var selectedIndex: Int = 0
    @State private var dirty: Bool = false
    @State private var notes: String = ""
    
    init(user: User) {
        self.user = user
        _viewModel = StateObject(wrappedValue: MyAvailabilityViewModel(user: user))
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    topHeader
                    availabilityGrid
                        .overlay {
                            if viewModel.loading {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle())
                            }
                        }
                        .padding(.vertical, 4)
                    Divider()
                        .padding(.top, 4)
                    detailCarousel
                        .padding(.vertical, 8)
                    // Notes field
                    if dirty {
                        ZStack(alignment: .topLeading) {
                            // Placeholder
                            if notes.isEmpty {
                                Text("Reason for changes")
                                    .foregroundColor(.secondary)
                                    .padding(EdgeInsets(top: 9, leading: 16, bottom: 0, trailing: 0))
                            }
                            TextEditor(text: $notes)
                                .frame(minHeight: 110)
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color(.secondarySystemGroupedBackground))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color.primary.opacity(0.05), lineWidth: 1)
                                )
                        }
                        .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .padding(.bottom, 100) // space for submit button
                .scrollDismissesKeyboard(.interactively)
            }
            // Submit pinned to bottom
            .safeAreaInset(edge: .bottom) {
                submitButton
                    .padding(.bottom, 8)
            }
            .navigationTitle("My Availability")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Clear") {
                        viewModel.clearAll()
                        dirty = true
                    }
                }
            }
            .onAppear {
                UIPageControl.appearance().currentPageIndicatorTintColor = UIColor(Color.accentColor)
                UIPageControl.appearance().pageIndicatorTintColor = UIColor.lightGray
            }
            .alert(isPresented: .constant(viewModel.errorMessage != nil)) {
                Alert(title: Text("Error"), message: Text(viewModel.errorMessage ?? "Unknown"), dismissButton: .default(Text("OK")))
            }
        }
    }
    
    private var topHeader: some View {
        let title = viewModel.days.first.map { Self.monthFormatter.string(from: $0.date) } ?? ""
        return HStack {
            Text(title)
                .font(.title3).bold()
            Spacer()
            HStack(spacing: 16) {
                Button(action: {
                    viewModel.shiftRange(byWeeks: -2)
                    selectedIndex = 0
                }) {
                    Image(systemName: "chevron.left")
                }
                Text(rangeIndicator)
                    .font(.subheadline).fontWeight(.medium)
                Button(action: {
                    viewModel.shiftRange(byWeeks: 2)
                    selectedIndex = 0
                }) {
                    Image(systemName: "chevron.right")
                }
            }
            .font(.title3.weight(.medium))
            .buttonStyle(.plain)
        }
    }
    
    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        return f
    }()
    
    private var availabilityGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)
        // Reorder weekday symbols so the header starts with Monday instead of Sunday
        var weekdaySymbols = Calendar.current.shortWeekdaySymbols
        if let first = weekdaySymbols.first {
            weekdaySymbols.removeFirst()
            weekdaySymbols.append(first)
        }
        let rowCount = Int(ceil(Double(viewModel.days.count) / 7.0))
        let gridHeight = CGFloat(rowCount) * 72 + CGFloat(max(rowCount - 1, 0)) * 8
        return VStack(spacing: 6) {
            // Weekday header
            HStack {
                ForEach(weekdaySymbols, id: \.self) { sym in
                    Text(sym.uppercased())
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            // Day grid
            GeometryReader { geo in
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(Array(viewModel.days.enumerated()), id: \.offset) { idx, day in
                        DayCellView(availability: day, isSelected: selectedIndex == idx) {
                            handleTap(on: day, index: idx)
                        }
                    }
                }
                .padding(.horizontal, 2)
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if let idx = indexFor(location: value.location, in: geo.size) {
                            if !toggledIndices.contains(idx) {
                                toggledIndices.insert(idx)
                                let day = viewModel.days[idx]
                                viewModel.toggle(day: day)
                                selectedIndex = idx
                                dirty = true
                            }
                        }
                    }
                    .onEnded { _ in toggledIndices.removeAll() }
                )
            }
            .frame(height: gridHeight)
        }
    }
    
    private func indexFor(location: CGPoint, in size: CGSize) -> Int? {
        let columns = 7
        let spacing: CGFloat = 8
        let cellWidth = (size.width - CGFloat(columns - 1) * spacing) / CGFloat(columns)
        let cellHeight: CGFloat = 72 // matches minHeight in DayCellView
        let row = Int(location.y / (cellHeight + 8))
        let column = Int(location.x / (cellWidth + spacing))
        let index = row * columns + column
        if index >= 0 && index < viewModel.days.count { return index }
        return nil
    }
    
    private func handleTap(on day: Availability, index: Int) {
        selectedIndex = index
        viewModel.toggle(day: day)
        dirty = true
    }
    
    private var detailCarousel: some View {
        GeometryReader { proxy in
            let cardWidth = proxy.size.width * 0.88
            TabView(selection: $selectedIndex) {
                ForEach(viewModel.days.indices, id: \.self) { idx in
                    DayDetailCardView(availability: $viewModel.days[idx]) { updated in
                        viewModel.update(day: updated)
                        dirty = true
                    }
                    .frame(width: cardWidth)
                    .padding(.horizontal, 4)
                    .tag(idx)
                }
            }
            .frame(height: 320)
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .automatic))
            .onChange(of: selectedIndex) { _, newIdx in
                if newIdx < viewModel.days.count {
                    selectedDate = viewModel.days[newIdx].date
                }
            }
            .onChange(of: selectedDate) { _, newDate in
                if let idx = viewModel.days.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: newDate) }) {
                    selectedIndex = idx
                }
            }
        }
        .frame(height: 330)
        .padding(.vertical, 8)
    }
    
    private var submitButton: some View {
        Button(action: {
            // mark submitted and clear dirty flag
            viewModel.markSubmitted()
            dirty = false
            notes = ""
        }) {
            Text("Submit Availability")
                .font(.headline)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity)
                .frame(height: 40) // 20% less than 50
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(!submitEnabled)
        .opacity(submitEnabled ? 1 : 0.4)
        .padding(.horizontal, 8)
    }
    
    private var submitEnabled: Bool {
        dirty && !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var alwaysToggle: some View {
        Toggle(isOn: $viewModel.alwaysAvailable) {
            Text("Always Available")
                .font(.subheadline)
        }
        .toggleStyle(SwitchToggleStyle(tint: .green))
    }
    
    private func dateOnly(_ d: Date) -> Date {
        Calendar.current.startOfDay(for: d)
    }
    
    // Computed date range indicator for current 2-week window
    private var rangeIndicator: String {
        let cal = Calendar.current
        let start = viewModel.rangeStart
        guard let end = cal.date(byAdding: .day, value: 13, to: start) else { return "" }
        let f = DateFormatter(); f.dateFormat = "MMM d"
        return "\(f.string(from: start)) – \(f.string(from: end))"
    }
} 
