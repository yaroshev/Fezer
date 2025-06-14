import SwiftUI
import UIKit

struct ProjectDetailView: View {
    @StateObject private var viewModel: ProjectDetailViewModel
    @Environment(\.dismiss) private var dismiss
    
    init(project: Project) {
        self._viewModel = StateObject(wrappedValue: ProjectDetailViewModel(project: project))
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Interactive Floor Plan
            InteractiveFloorPlanView(viewModel: viewModel)
            
            // Stats Bar at Bottom
            ProjectStatsBar(viewModel: viewModel)
        }
        .navigationTitle(viewModel.project.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $viewModel.showingTaskDetail) {
            TaskDetailSheet(taskNumber: viewModel.selectedTask ?? 1)
        }
        .sheet(isPresented: $viewModel.showingAttendanceSheet) {
            AttendanceSheet()
        }
        .sheet(isPresented: $viewModel.showingActiveTasksSheet) {
            ActiveTasksSheet()
        }
        .sheet(isPresented: $viewModel.showingCompletedTasksSheet) {
            CompletedTasksSheet()
        }
        .sheet(isPresented: $viewModel.showingAddLevelSheet) {
            AddLevelSheet()
        }
        .sheet(isPresented: $viewModel.showingAddTaskSheet) {
            AddTaskSheet()
        }
        .sheet(isPresented: $viewModel.showingAddBlueprintSheet) {
            AddBlueprintSheet(project: viewModel.project, blueprintService: viewModel.blueprintServiceAccess)
        }
    }
}

#Preview {
    ProjectDetailView(
        project: Project(
            name: "3200 Tillicum",
            description: "Main office building renovation project with multiple phases",
            location: "Victoria, BC",
            isActive: true
        )
    )
} 
