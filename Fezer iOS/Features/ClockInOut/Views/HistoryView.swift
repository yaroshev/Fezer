import SwiftUI

struct HistoryView: View {
    let user: User
    @StateObject private var clockInOutManager = ClockInOutManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var sessions: [ClockInSession] = []
    @State private var isLoading = true
    @State private var selectedPeriod: TimePeriod = .thisWeek
    @State private var selectedSession: ClockInSession?
    @State private var showSessionDetail = false
    
    enum TimePeriod: String, CaseIterable {
        case thisWeek = "This Week"
        case thisMonth = "This Month"
        case lastMonth = "Last Month"
        case all = "All Time"
    }
    
    var body: some View {
        NavigationView {
            VStack {
                // Period Selector
                Picker("Time Period", selection: $selectedPeriod) {
                    ForEach(TimePeriod.allCases, id: \.self) { period in
                        Text(period.rawValue).tag(period)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding()
                
                // Content
                if isLoading {
                    Spacer()
                    ProgressView()
                        .scaleEffect(1.2)
                    Text("Loading history...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.top)
                    Spacer()
                } else if filteredSessions.isEmpty {
                    Spacer()
                    VStack(spacing: 16) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 60))
                            .foregroundColor(.gray)
                        
                        Text("No History Found")
                            .font(.title2)
                            .fontWeight(.semibold)
                        
                        Text("Your work sessions will appear here once you start clocking in and out")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    Spacer()
                } else {
                    // Sessions List
                    List {
                        ForEach(filteredSessions) { session in
                            SessionRow(session: session)
                                .onTapGesture {
                                    selectedSession = session
                                    showSessionDetail = true
                                }
                        }
                    }
                    .listStyle(PlainListStyle())
                    
                    // Summary Stats
                    SummaryStatsView(sessions: filteredSessions)
                        .padding()
                        .background(Color(.secondarySystemBackground))
                }
            }
            .navigationTitle("Work History")
            .navigationBarTitleDisplayMode(.large)
            .navigationBarItems(trailing: Button("Done") {
                dismiss()
            })
            .onAppear {
                loadHistory()
            }
            .onChange(of: selectedPeriod) { oldValue, newValue in
                // Filter sessions based on selected period
                // The filtering is already handled by the computed property filteredSessions
            }
            .sheet(isPresented: $showSessionDetail) {
                if let session = selectedSession {
                    SessionDetailView(session: session, user: user)
                }
            }
        }
    }
    
    private var filteredSessions: [ClockInSession] {
        let calendar = Calendar.current
        let now = Date()
        
        return sessions.filter { session in
            switch selectedPeriod {
            case .thisWeek:
                return calendar.isDate(session.clockInTime, equalTo: now, toGranularity: .weekOfYear)
            case .thisMonth:
                return calendar.isDate(session.clockInTime, equalTo: now, toGranularity: .month)
            case .lastMonth:
                let lastMonth = calendar.date(byAdding: .month, value: -1, to: now) ?? now
                return calendar.isDate(session.clockInTime, equalTo: lastMonth, toGranularity: .month)
            case .all:
                return true
            }
        }
    }
    
    private func loadHistory() {
        Task {
            sessions = await clockInOutManager.fetchUserSessions(for: user.id)
            isLoading = false
        }
    }
}

struct SessionRow: View {
    let session: ClockInSession
    
    var body: some View {
        VStack(spacing: 12) {
            // Header Row
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(formatDate(session.clockInTime))
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    HStack {
                        Image(systemName: "building.2")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("Project Name") // This would come from joined project data
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text(session.formattedDuration)
                        .font(.headline)
                        .foregroundColor(session.isActive ? .orange : .primary)
                    
                    Text(session.isActive ? "Active" : "Completed")
                        .font(.caption)
                        .foregroundColor(session.isActive ? .orange : .secondary)
                }
            }
            
            // Time Details
            HStack {
                TimeDetailView(
                    title: "Clock In",
                    time: formatTime(session.clockInTime),
                    color: .green
                )
                
                Spacer()
                
                if let clockOutTime = session.clockOutTime {
                    TimeDetailView(
                        title: "Clock Out",
                        time: formatTime(clockOutTime),
                        color: .red
                    )
                } else {
                    TimeDetailView(
                        title: "Clock Out",
                        time: "Active",
                        color: .orange
                    )
                }
            }
            
            // Notes Preview
            if let notes = session.notes, !notes.isEmpty {
                HStack {
                    Text("Notes:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(notes)
                        .font(.caption)
                        .foregroundColor(.primary)
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.top, 4)
            }
            
            // Photos and Notes Indicators
            HStack {
                if let notes = session.notes, !notes.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "note.text")
                            .font(.caption)
                            .foregroundColor(.blue)
                        Text("Notes")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
                
                if session.hasPhotos {
                    HStack(spacing: 4) {
                        Image(systemName: "photo")
                            .font(.caption)
                            .foregroundColor(.green)
                        Text("\(totalPhotoCount(for: session)) Photos")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                }
                
                Spacer()
            }
            .padding(.top, 4)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }
    
    private func totalPhotoCount(for session: ClockInSession) -> Int {
        var count = 0
        
        // Count selfie photos
        if session.selfiePhotoUrl != nil {
            count += 1
        }
        if session.clockOutPhotoUrl != nil {
            count += 1
        }
        
        // Count work photos
        count += session.workPhotoUrls?.count ?? 0
        
        return count
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct TimeDetailView: View {
    let title: String
    let time: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
            
            Text(time)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(color)
        }
    }
}

struct SummaryStatsView: View {
    let sessions: [ClockInSession]
    
    var body: some View {
        VStack(spacing: 16) {
            Text("Summary")
                .font(.headline)
                .foregroundColor(.primary)
            
            HStack(spacing: 20) {
                StatCard(
                    title: "Total Sessions",
                    value: "\(sessions.count)",
                    icon: "clock",
                    color: .blue
                )
                
                StatCard(
                    title: "Total Hours",
                    value: totalHours,
                    icon: "timer",
                    color: .green
                )
                
                StatCard(
                    title: "Avg per Day",
                    value: averageHours,
                    icon: "chart.bar",
                    color: .orange
                )
            }
        }
    }
    
    private var totalHours: String {
        let total = sessions.compactMap { $0.duration }.reduce(0, +)
        let hours = Int(total) / 3600
        let minutes = Int(total) % 3600 / 60
        return String(format: "%d:%02d", hours, minutes)
    }
    
    private var averageHours: String {
        guard !sessions.isEmpty else { return "0:00" }
        let total = sessions.compactMap { $0.duration }.reduce(0, +)
        let average = total / Double(sessions.count)
        let hours = Int(average) / 3600
        let minutes = Int(average) % 3600 / 60
        return String(format: "%d:%02d", hours, minutes)
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }
}

struct HistoryView_Previews: PreviewProvider {
    static var previews: some View {
        HistoryView(user: User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .employee
        ))
    }
}

struct SessionDetailView: View {
    let session: ClockInSession
    let user: User
    @Environment(\.dismiss) private var dismiss
    @State private var showEditRequest = false
    @State private var workPhotos: [UIImage] = []
    @State private var clockInSelfie: UIImage?
    @State private var clockOutSelfie: UIImage?
    @State private var isLoadingPhotos = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text(formatDate(session.clockInTime))
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        HStack {
                            Image(systemName: "building.2")
                                .foregroundColor(.secondary)
                            Text("Project Name") // TODO: Fetch actual project name
                                .foregroundColor(.secondary)
                        }
                        .font(.subheadline)
                    }
                    .padding(.horizontal)
                    
                    // Time Details
                    VStack(spacing: 16) {
                        TimeDetailCard(
                            title: "Clock In",
                            time: formatTime(session.clockInTime),
                            icon: "clock.arrow.circlepath",
                            color: .green
                        )
                        
                        if let clockOutTime = session.clockOutTime {
                            TimeDetailCard(
                                title: "Clock Out",
                                time: formatTime(clockOutTime),
                                icon: "clock.arrow.circlepath",
                                color: .red
                            )
                            
                            TimeDetailCard(
                                title: "Total Duration",
                                time: session.formattedDuration,
                                icon: "timer",
                                color: .blue
                            )
                        } else {
                            TimeDetailCard(
                                title: "Status",
                                time: "Still Active",
                                icon: "clock",
                                color: .orange
                            )
                        }
                    }
                    .padding(.horizontal)
                    
                    // Equipment Status
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Equipment Status")
                            .font(.headline)
                        
                        HStack {
                            Image(systemName: session.isEquipped ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(session.isEquipped ? .green : .red)
                            Text(session.isEquipped ? "Properly Equipped" : "Not Equipped")
                                .foregroundColor(session.isEquipped ? .green : .red)
                        }
                    }
                    .padding(.horizontal)
                    
                    // Notes
                    if let notes = session.notes, !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Notes")
                                .font(.headline)
                            
                            Text(notes)
                                .padding()
                                .background(Color(.secondarySystemBackground))
                                .cornerRadius(8)
                        }
                        .padding(.horizontal)
                    }
                    
                    // Selfie Photos Section
                    if clockInSelfie != nil || clockOutSelfie != nil {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Verification Photos")
                                .font(.headline)
                            
                            HStack(spacing: 12) {
                                if let clockInSelfie = clockInSelfie {
                                    VStack(spacing: 4) {
                                        Image(uiImage: clockInSelfie)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(width: 100, height: 120)
                                            .clipped()
                                            .cornerRadius(8)
                                        
                                        Text("Clock In")
                                            .font(.caption)
                                            .foregroundColor(.green)
                                    }
                                }
                                
                                if let clockOutSelfie = clockOutSelfie {
                                    VStack(spacing: 4) {
                                        Image(uiImage: clockOutSelfie)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(width: 100, height: 120)
                                            .clipped()
                                            .cornerRadius(8)
                                        
                                        Text("Clock Out")
                                            .font(.caption)
                                            .foregroundColor(.red)
                                    }
                                }
                                
                                Spacer()
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    // Work Photos Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Work Photos")
                            .font(.headline)
                        
                        if isLoadingPhotos {
                            HStack {
                                ProgressView()
                                    .scaleEffect(0.8)
                                Text("Loading photos...")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding()
                        } else if workPhotos.isEmpty {
                            Text("No work photos available")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .italic()
                                .padding()
                        } else {
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 12) {
                                ForEach(workPhotos.indices, id: \.self) { index in
                                    Image(uiImage: workPhotos[index])
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(height: 120)
                                        .clipped()
                                        .cornerRadius(8)
                                        .onTapGesture {
                                            // TODO: Show full-screen photo viewer
                                        }
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                    
                    // Request Edit Button
                    Button(action: {
                        showEditRequest = true
                    }) {
                        HStack {
                            Image(systemName: "pencil")
                            Text("Request Edit")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.orange)
                        .cornerRadius(12)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
            }
            .navigationTitle("Session Details")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Done") {
                dismiss()
            })
            .alert("Request Edit", isPresented: $showEditRequest) {
                Button("Cancel", role: .cancel) { }
                Button("Send Request") {
                    // TODO: Implement edit request functionality
                }
            } message: {
                Text("This will send a request to your supervisor to edit this session. Edit requests will be implemented in a future update.")
            }
            .task {
                await loadAllPhotos()
            }
        }
    }
    
    private func loadAllPhotos() async {
        isLoadingPhotos = true
        
        // Load work photos
        if let workPhotoUrls = session.workPhotoUrls, !workPhotoUrls.isEmpty {
            print("🔍 Loading \(workPhotoUrls.count) work photos from URLs: \(workPhotoUrls)")
            let loadedWorkPhotos = await ClockInOutSupabaseService.shared.loadImages(from: workPhotoUrls)
            await MainActor.run {
                workPhotos = loadedWorkPhotos
                print("✅ Loaded \(loadedWorkPhotos.count) work photos")
            }
        } else {
            print("ℹ️ No work photo URLs found")
        }
        
        // Load clock-in selfie
        if let selfieUrl = session.selfiePhotoUrl {
            print("🔍 Loading clock-in selfie from: \(selfieUrl)")
            let loadedSelfie = await ClockInOutSupabaseService.shared.loadImage(from: selfieUrl)
            await MainActor.run {
                clockInSelfie = loadedSelfie
                if loadedSelfie != nil {
                    print("✅ Loaded clock-in selfie")
                } else {
                    print("❌ Failed to load clock-in selfie")
                }
            }
        } else {
            print("ℹ️ No clock-in selfie URL found")
        }
        
        // Load clock-out selfie
        if let clockOutUrl = session.clockOutPhotoUrl {
            print("🔍 Loading clock-out selfie from: \(clockOutUrl)")
            let loadedClockOutSelfie = await ClockInOutSupabaseService.shared.loadImage(from: clockOutUrl)
            await MainActor.run {
                clockOutSelfie = loadedClockOutSelfie
                if loadedClockOutSelfie != nil {
                    print("✅ Loaded clock-out selfie")
                } else {
                    print("❌ Failed to load clock-out selfie")
                }
            }
        } else {
            print("ℹ️ No clock-out selfie URL found")
        }
        
        await MainActor.run {
            isLoadingPhotos = false
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        return formatter.string(from: date)
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct TimeDetailCard: View {
    let title: String
    let time: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
                .frame(width: 30)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(time)
                    .font(.headline)
                    .fontWeight(.semibold)
            }
            
            Spacer()
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }
} 