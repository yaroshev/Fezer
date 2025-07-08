import SwiftUI

// MARK: - Task Pin View
/// Document-integrated task pin that moves with zoom/pan
struct TaskPinView: View {
    let pin: TaskPin
    let onTap: (UUID) -> Void
    let onLongPress: (UUID) -> Void
    
    @State private var isPressed = false
    @State private var scale: CGFloat = 1.0
    
    var body: some View {
        ZStack {
            // Pin background
            Circle()
                .fill(priorityColor.opacity(0.9))
                .frame(width: 32, height: 32)
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 3)
                )
                .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 2)
            
            // Pin icon
            Image(systemName: pinIcon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)
                .scaleEffect(scale)
            
            // Selection indicator
            if pin.isSelected {
                Circle()
                    .stroke(Color.blue, lineWidth: 4)
                    .frame(width: 40, height: 40)
                    .scaleEffect(1.2)
                    .opacity(0.8)
            }
            
            // Overdue indicator
            if pin.task.isOverdue {
                Circle()
                    .fill(Color.red)
                    .frame(width: 12, height: 12)
                    .offset(x: 12, y: -12)
                    .overlay(
                        Image(systemName: "exclamationmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.white)
                    )
            }
        }
        .scaleEffect(isPressed ? 0.9 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: isPressed)
        .animation(.easeInOut(duration: 0.15), value: scale)
        .onAppear {
            // Smooth scale-in animation
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                scale = 1.0
            }
        }
        .onTapGesture {
            onTap(pin.taskId)
        }
        .onLongPressGesture(minimumDuration: 0.3) {
            onLongPress(pin.taskId)
        }
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
            withAnimation(.easeInOut(duration: 0.1)) {
                isPressed = pressing
            }
        }, perform: {})
        .allowsHitTesting(true)
    }
    
    private var priorityColor: Color {
        switch pin.task.priority {
        case .low:
            return .green
        case .medium:
            return .blue
        case .high:
            return .orange
        case .urgent:
            return .red
        }
    }
    
    private var pinIcon: String {
        switch pin.task.status {
        case .upcoming:
            return "clock"
        case .active:
            return "play.fill"
        case .completed:
            return "checkmark"
        case .onHold:
            return "pause.fill"
        }
    }
}

// MARK: - Pin Cluster View
/// Represents a cluster of multiple pins
struct PinClusterView: View {
    let cluster: PinCluster
    let onTap: (PinCluster) -> Void
    
    @State private var isPressed = false
    @State private var scale: CGFloat = 1.0
    
    var body: some View {
        ZStack {
            // Cluster background
            Circle()
                .fill(clusterColor.opacity(0.9))
                .frame(width: 44, height: 44)
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 3)
                )
                .shadow(color: .black.opacity(0.3), radius: 6, x: 0, y: 3)
            
            // Count text
            Text("\(cluster.count)")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .scaleEffect(scale)
            
            // Overdue indicator
            if cluster.hasOverdueTasks {
                Circle()
                    .fill(Color.red)
                    .frame(width: 14, height: 14)
                    .offset(x: 16, y: -16)
                    .overlay(
                        Image(systemName: "exclamationmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.white)
                    )
            }
        }
        .scaleEffect(isPressed ? 0.9 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: isPressed)
        .animation(.easeInOut(duration: 0.15), value: scale)
        .onAppear {
            // Smooth scale-in animation
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                scale = 1.0
            }
        }
        .onTapGesture {
            onTap(cluster)
        }
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
            withAnimation(.easeInOut(duration: 0.1)) {
                isPressed = pressing
            }
        }, perform: {})
    }
    
    private var clusterColor: Color {
        switch cluster.priority {
        case .low:
            return .green
        case .medium:
            return .blue
        case .high:
            return .orange
        case .urgent:
            return .red
        }
    }
}

// MARK: - Pin Creation Indicator
/// Shows where a new pin will be created and lets the user drag it to adjust position
struct PinCreationIndicator: View {
    // Binding so we can update the pin position while dragging
    @Binding var location: CGPoint
    // Callback when the user lifts their finger to confirm placement
    var onDragEnd: () -> Void

    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseOpacity: Double = 1.0
    
    var body: some View {
        ZStack {
            // Pulse rings
            ForEach(0..<3) { index in
                Circle()
                    .stroke(Color.blue.opacity(0.3), lineWidth: 2)
                    .frame(width: 60, height: 60)
                    .scaleEffect(pulseScale + CGFloat(index) * 0.3)
                    .opacity(pulseOpacity - Double(index) * 0.3)
            }
            
            // Center dot
            Circle()
                .fill(Color.blue)
                .frame(width: 16, height: 16)
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 2)
        }
        .contentShape(Rectangle()) // Expand hit area
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("canvas"))
                .onChanged { value in
                    // Update the pin location as the user drags (already in the global "canvas" space)
                    location = value.location
                }
                .onEnded { value in
                    // Final update and trigger completion callback
                    location = value.location
                    onDragEnd()
                }
        )
        .onAppear {
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                pulseScale = 1.5
                pulseOpacity = 0.3
            }
        }
        .onDisappear {
            // Reset pulse values to avoid animation stacking when the view is removed
            pulseScale = 1.0
            pulseOpacity = 1.0
        }
    }
}
