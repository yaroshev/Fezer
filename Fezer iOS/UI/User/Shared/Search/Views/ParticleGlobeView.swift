import SwiftUI

struct ParticleGlobeView: View {
    @State private var particles: [Particle] = []
    @State private var animationTimer: Timer?
    @State private var searchQuery: String = ""
    @State private var isSearching: Bool = false
    @State private var searchResults: [SearchResult] = []
    @State private var randomOption: SearchResult?
    @State private var showingRandomOption: Bool = false
    @State private var viewCenter: CGPoint = .zero
    
    let onSearchResultSelected: (SearchResult) -> Void
    
    private let maxParticles = 360
    private let searchThreshold = 3 // Start transitioning after 3 characters
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background gradient
                LinearGradient(
                    colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.05)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                if isSearching && !searchResults.isEmpty {
                    // Search results view
                    searchResultsView
                        .transition(.asymmetric(
                            insertion: .scale.combined(with: .opacity),
                            removal: .scale.combined(with: .opacity)
                        ))
                } else {
                    // Particle globe
                    particleGlobeView
                        .transition(.asymmetric(
                            insertion: .scale.combined(with: .opacity),
                            removal: .scale.combined(with: .opacity)
                        ))
                }
                
                // Search input overlay
                searchInputOverlay
            }
            .onAppear {
                viewCenter = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
                generateParticles(center: viewCenter)
                startAnimation()
            }
            .onChange(of: geometry.size) { newSize in
                viewCenter = CGPoint(x: newSize.width / 2, y: newSize.height / 2)
            }
        }
        .onDisappear {
            stopAnimation()
        }
        .sheet(isPresented: $showingRandomOption) {
            if let option = randomOption {
                RandomOptionSheet(option: option) {
                    onSearchResultSelected(option)
                    showingRandomOption = false
                }
            }
        }
    }
    
    private var particleGlobeView: some View {
        ZStack {
            // Subtle center glow effect
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.blue.opacity(0.1), .clear],
                        center: .center,
                        startRadius: 50,
                        endRadius: 150
                    )
                )
                .frame(width: 300, height: 300)
                .scaleEffect(1.0 + sin(Date().timeIntervalSince1970 * 0.4) * 0.1)
            
            // Particles
            ForEach(particles) { particle in
                Circle()
                    .fill(particle.color)
                    .frame(width: particle.size, height: particle.size)
                    .position(particle.position)
                    .opacity(particle.opacity)
                    .scaleEffect(particle.scale)
                    .blur(radius: particle.size < 3 ? 0.5 : 0)
            }
            
            // Tap gesture for random option
            Circle()
                .fill(Color.clear)
                .frame(width: 300, height: 300)
                .contentShape(Circle())
                .onTapGesture {
                    // Add haptic feedback
                    let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
                    impactFeedback.impactOccurred()
                    showRandomOption()
                }
            
            // Hint text
            VStack {
                Spacer()
                Text("Tap the globe for random discovery")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.bottom, 50)
            }
        }
    }
    
    private var searchResultsView: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(searchResults) { result in
                    SearchResultCard(result: result) {
                        onSearchResultSelected(result)
                    }
                }
            }
            .padding()
        }
    }
    
    private var searchInputOverlay: some View {
        VStack {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                
                TextField("Search...", text: $searchQuery)
                    .textFieldStyle(PlainTextFieldStyle())
                    .onChange(of: searchQuery) { newValue in
                        handleSearchQueryChange(newValue)
                    }
                
                if !searchQuery.isEmpty {
                    Button(action: clearSearch) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(12)
            .background(.ultraThinMaterial)
            .cornerRadius(12)
            .padding(.horizontal)
            
            Spacer()
        }
        .padding(.top)
    }
    
    private func generateParticles(center: CGPoint) {
        particles = (0..<maxParticles).map { _ in
            Particle(
                id: UUID(),
                position: randomPositionOnGlobe(center: center),
                color: randomParticleColor(),
                size: Double.random(in: 2...6),
                opacity: Double.random(in: 0.3...0.8),
                scale: Double.random(in: 0.8...1.2),
                velocity: randomVelocity()
            )
        }
    }
    
    private func startAnimation() {
        animationTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { [self] _ in
            updateParticles()
        }
    }
    
    private func stopAnimation() {
        animationTimer?.invalidate()
        animationTimer = nil
    }
    
    private func updateParticles() {
        let center = viewCenter
        let searchInfluence = isSearching ? 0.3 : 1.0 // Reduce movement when searching
        
        for i in particles.indices {
            // Basic movement
            particles[i].position.x += particles[i].velocity.x * searchInfluence
            particles[i].position.y += particles[i].velocity.y * searchInfluence
            
            // Attract particles toward center when searching
            if isSearching {
                let dx = center.x - particles[i].position.x
                let dy = center.y - particles[i].position.y
                let distance = sqrt(dx * dx + dy * dy)
                
                if distance > 0 {
                    let attraction = 0.02
                    particles[i].position.x += (dx / distance) * attraction
                    particles[i].position.y += (dy / distance) * attraction
                }
            }
            
            // Keep particles within globe bounds
            let distanceFromCenter = sqrt(pow(particles[i].position.x - center.x, 2) + pow(particles[i].position.y - center.y, 2))
            if distanceFromCenter > 150 {
                let angle = atan2(particles[i].position.y - center.y, particles[i].position.x - center.x)
                particles[i].position.x = center.x + cos(angle) * 150
                particles[i].position.y = center.y + sin(angle) * 150
            }
            
            // Gentle pulsing with search influence
            let pulseIntensity = isSearching ? 0.05 : 0.1
            particles[i].scale = 1.0 + sin(Date().timeIntervalSince1970 * 2 + Double(i) * 0.1) * pulseIntensity
        }
    }
    
    private func handleSearchQueryChange(_ query: String) {
        if query.count >= searchThreshold {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                isSearching = true
            }
            performSearch(query: query)
        } else {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                isSearching = false
                searchResults = []
            }
        }
    }
    
    private func performSearch(query: String) {
        // Simulate search results based on query
        let mockResults = generateMockSearchResults(for: query)
        
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
            searchResults = mockResults
        }
    }
    
    private func generateMockSearchResults(for query: String) -> [SearchResult] {
        let allResults = [
            SearchResult(id: UUID(), title: "Project Alpha", subtitle: "Construction Site", type: .project, icon: "building.2.fill"),
            SearchResult(id: UUID(), title: "Task: Install Wiring", subtitle: "Due tomorrow", type: .task, icon: "checkmark.circle.fill"),
            SearchResult(id: UUID(), title: "Team: Electricians", subtitle: "5 members", type: .team, icon: "person.3.fill"),
            SearchResult(id: UUID(), title: "Tool: Drill", subtitle: "Available", type: .tool, icon: "wrench.and.screwdriver.fill"),
            SearchResult(id: UUID(), title: "Supply: Wire", subtitle: "In stock", type: .supply, icon: "cable.connector.fill"),
            SearchResult(id: UUID(), title: "Report: Daily", subtitle: "Last updated 2 hours ago", type: .report, icon: "doc.text.fill"),
            SearchResult(id: UUID(), title: "User: John Smith", subtitle: "Electrician", type: .user, icon: "person.circle.fill")
        ]
        
        return allResults.filter { result in
            result.title.localizedCaseInsensitiveContains(query) ||
            result.subtitle.localizedCaseInsensitiveContains(query)
        }
    }
    
    private func showRandomOption() {
        let allResults = [
            SearchResult(id: UUID(), title: "Random Project", subtitle: "Something interesting", type: .project, icon: "building.2.fill"),
            SearchResult(id: UUID(), title: "Random Task", subtitle: "Try this out", type: .task, icon: "checkmark.circle.fill"),
            SearchResult(id: UUID(), title: "Random Team", subtitle: "Meet new people", type: .team, icon: "person.3.fill"),
            SearchResult(id: UUID(), title: "Random Tool", subtitle: "Discover something", type: .tool, icon: "wrench.and.screwdriver.fill")
        ]
        
        randomOption = allResults.randomElement()
        showingRandomOption = true
    }
    
    private func clearSearch() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            searchQuery = ""
            isSearching = false
            searchResults = []
        }
    }
    
    private func randomPositionOnGlobe(center: CGPoint) -> CGPoint {
        let radius = 150.0
        let angle = Double.random(in: 0...(2 * .pi))
        let distance = Double.random(in: 0...radius)
        
        return CGPoint(
            x: center.x + cos(angle) * distance,
            y: center.y + sin(angle) * distance
        )
    }
    
    private func randomParticleColor() -> Color {
        let colors: [Color] = [.blue, .purple, .cyan, .mint, .indigo]
        return colors.randomElement() ?? .blue
    }
    
    private func randomVelocity() -> CGPoint {
        return CGPoint(
            x: Double.random(in: -0.5...0.5),
            y: Double.random(in: -0.5...0.5)
        )
    }
}

// MARK: - Supporting Models

struct Particle: Identifiable {
    let id: UUID
    var position: CGPoint
    let color: Color
    let size: Double
    let opacity: Double
    var scale: Double
    let velocity: CGPoint
}

struct SearchResult: Identifiable {
    let id: UUID
    let title: String
    let subtitle: String
    let type: SearchResultType
    let icon: String
}

enum SearchResultType {
    case project, task, team, tool, supply, report, user
}

// MARK: - Search Result Card

struct SearchResultCard: View {
    let result: SearchResult
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Image(systemName: result.icon)
                    .font(.title2)
                    .foregroundColor(.blue)
                    .frame(width: 30, height: 30)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(result.title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(result.subtitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding()
            .background(.ultraThinMaterial)
            .cornerRadius(12)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Random Option Sheet

struct RandomOptionSheet: View {
    let option: SearchResult
    let onSelect: () -> Void
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Image(systemName: option.icon)
                    .font(.system(size: 60))
                    .foregroundColor(.blue)
                
                Text("Random Discovery")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text(option.title)
                    .font(.title)
                    .fontWeight(.semibold)
                
                Text(option.subtitle)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                
                Spacer()
                
                Button(action: onSelect) {
                    Text("Explore This")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .cornerRadius(12)
                }
            }
            .padding()
            .navigationTitle("Random Option")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

#Preview {
    ParticleGlobeView { result in
        #if DEBUG
        print("Selected: \(result.title)")
        #endif
    }
}
