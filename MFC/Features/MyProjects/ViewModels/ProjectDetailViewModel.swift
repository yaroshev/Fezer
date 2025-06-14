import SwiftUI
import Foundation
import Combine

@MainActor
class ProjectDetailViewModel: ObservableObject {
    @Published var showingTaskDetail = false
    @Published var selectedTask: Int? = nil
    @Published var showingAttendanceSheet = false
    @Published var showingActiveTasksSheet = false
    @Published var showingCompletedTasksSheet = false
    @Published var showingLevelMenu = false
    @Published var showingAddLevelSheet = false
    @Published var showingAddTaskSheet = false
    @Published var showAllTasks = false
    @Published var taskDotPositions: [Int: CGPoint] = [:]
    @Published var showingAddBlueprintSheet = false
    
    // Blueprint state - published to ensure UI updates
    @Published var blueprintState: BlueprintState = .empty
    @Published var currentBlueprint: Blueprint?
    @Published var isLoadingBlueprints = false
    
    let project: Project
    private let blueprintService = BlueprintService()
    private var cancellables = Set<AnyCancellable>()
    
    // Task data - mock data for now
    let taskData: [Int: (title: String, assignee: String, status: String)] = [
        1: ("Electrical Installation", "John Smith", "In Progress"),
        2: ("Plumbing Work", "Mike Johnson", "Not Started"),
        3: ("Ceiling Installation", "Sarah Wilson", "Completed")
    ]
    
    init(project: Project) {
        self.project = project
        
        // Observe blueprint service changes using Combine
        blueprintService.$blueprintState
            .receive(on: DispatchQueue.main)
            .assign(to: \.blueprintState, on: self)
            .store(in: &cancellables)
            
        blueprintService.$currentBlueprint
            .receive(on: DispatchQueue.main)
            .sink { [weak self] blueprint in
                self?.currentBlueprint = blueprint
                // Preload new blueprint to prevent black screen transitions
                if blueprint != nil {
                    self?.preloadCurrentBlueprint()
                }
            }
            .store(in: &cancellables)
            
        blueprintService.$isLoading
            .receive(on: DispatchQueue.main)
            .assign(to: \.isLoadingBlueprints, on: self)
            .store(in: &cancellables)
        
        loadBlueprints()
    }
    
    // MARK: - Blueprint Management
    private func loadBlueprints() {
        Task {
            await blueprintService.loadBlueprints(for: project.id)
        }
    }
    
    // Preload current blueprint to prevent black screen
    private func preloadCurrentBlueprint() {
        guard let blueprint = currentBlueprint else { return }
        
        Task {
            // Preload optimized version in background
            if blueprint.isImage, let url = URL(string: blueprint.filePath) {
                let identifier = blueprint.id.uuidString
                _ = await ImageOptimizationService.shared.processImageData(
                    try Data(contentsOf: url),
                    identifier: identifier
                )
            }
        }
    }
    
    var hasBlueprints: Bool {
        switch blueprintState {
        case .loaded(let blueprints):
            return !blueprints.isEmpty
        default:
            return false
        }
    }
    
    func addBlueprintTapped() {
        showingAddBlueprintSheet = true
    }
    
    func refreshBlueprints() {
        Task {
            await blueprintService.loadBlueprints(for: project.id)
        }
    }
    
    // Access to blueprint service for sheets
    var blueprintServiceAccess: BlueprintService {
        blueprintService
    }
    
    func handleTaskTap(_ taskNumber: Int) {
        print("🎯 Task \(taskNumber) tapped!")
        print("📊 Current state - selectedTask: \(selectedTask?.description ?? "nil"), showAllTasks: \(showAllTasks)")
        
        withAnimation(.easeInOut(duration: 0.2)) {
            if selectedTask == taskNumber {
                print("✋ Deselecting task \(taskNumber)")
                selectedTask = nil
            } else {
                print("✅ Selecting task \(taskNumber)")
                selectedTask = taskNumber
                showAllTasks = false
            }
        }
        
        print("📊 New state - selectedTask: \(selectedTask?.description ?? "nil"), showAllTasks: \(showAllTasks)")
    }
    
    func toggleShowAllTasks() {
        withAnimation(.easeInOut(duration: 0.3)) {
            showAllTasks.toggle()
            if !showAllTasks {
                selectedTask = nil
            }
        }
    }
    
    func dismissTaskCard() {
        withAnimation(.easeInOut(duration: 0.2)) {
            if showAllTasks {
                showAllTasks = false
            } else {
                selectedTask = nil
            }
        }
    }
    
    func openTaskDetail(taskNumber: Int) {
        selectedTask = taskNumber
        showingTaskDetail = true
    }
} 